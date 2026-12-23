#define _POSIX_C_SOURCE 200809L
#define _DEFAULT_SOURCE

#include "prime/net.h"

#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <netdb.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

static int last_offline = 0;

int prime_net_last_error_offline(void)
{
    return last_offline;
}

static int bad_host_char(char c)
{
    return c == '\r' || c == '\n' || c == ' ' || c == '\t' || (unsigned char)c < 0x20;
}

int prime_url_parse(const char *url, char *host, size_t host_cap, int *port,
                    char *path, size_t path_cap, int *tls)
{
    const char *p = url;
    const char *host_start;
    const char *host_end;
    const char *colon;
    int is_tls = 0;
    int port_no = 80;
    size_t host_len;
    size_t i;

    if (url == NULL || host == NULL || host_cap == 0 || path == NULL || path_cap == 0) {
        errno = EINVAL;
        return -1;
    }
    while (*p == ' ') p++;
    if (strncasecmp(p, "https://", 8) == 0) {
        is_tls = 1;
        port_no = 443;
        p += 8;
    } else if (strncasecmp(p, "http://", 7) == 0) {
        p += 7;
    }
    host_start = p;
    while (*p != '\0' && *p != '/' && *p != '?' && *p != '#' && *p != ':')
        p++;
    host_end = p;
    host_len = (size_t)(host_end - host_start);
    if (host_len == 0 || host_len >= host_cap || host_len >= 256) {
        errno = EINVAL;
        return -1;
    }
    for (i = 0; i < host_len; i++) {
        if (bad_host_char(host_start[i])) {
            errno = EINVAL;
            return -1;
        }
    }
    memcpy(host, host_start, host_len);
    host[host_len] = '\0';

    colon = p;
    if (*colon == ':') {
        long value = 0;
        const char *d = colon + 1;

        if (!isdigit((unsigned char)*d)) {
            errno = EINVAL;
            return -1;
        }
        while (isdigit((unsigned char)*d) && value < 65536)
            value = value * 10 + (*d++ - '0');
        if (value <= 0 || value > 65535) {
            errno = EINVAL;
            return -1;
        }
        port_no = (int)value;
        p = d;
    }
    if (*p == '\0') {
        snprintf(path, path_cap, "/");
    } else if (*p == '?') {
        snprintf(path, path_cap, "/%s", p);
    } else if (*p == '#') {
        snprintf(path, path_cap, "/");
    } else {
        snprintf(path, path_cap, "%s", p);
    }
    if (port != NULL) *port = port_no;
    if (tls != NULL) *tls = is_tls;
    return 0;
}

int prime_net_is_online(void)
{
    FILE *fp = fopen("/proc/net/route", "r");
    char line[256];
    int online = 0;

    if (fp == NULL)
        return 0;
    if (fgets(line, sizeof line, fp) == NULL) {
        fclose(fp);
        return 0;
    }
    while (fgets(line, sizeof line, fp) != NULL) {
        char iface[32];
        unsigned long dest, gateway, flags;

        if (sscanf(line, "%31s %lx %lx %lx", iface, &dest, &gateway, &flags) != 4)
            continue;
        if (dest == 0 && (flags & 0x2) != 0) {
            online = 1;
            break;
        }
    }
    fclose(fp);
    return online;
}

static int wait_fd(int fd, short events, int timeout_ms)
{
    struct pollfd pfd;

    pfd.fd = fd;
    pfd.events = events;
    pfd.revents = 0;
    do {
        if (poll(&pfd, 1, timeout_ms) > 0)
            return (pfd.revents & (events | POLLHUP | POLLERR)) != 0 ? 0 : -1;
    } while (errno == EINTR);
    return -1;
}

static int read_pipe_all(int fd, char **out, size_t *len, size_t max_bytes)
{
    char *buf = malloc(4096);
    size_t cap = 4096;
    size_t used = 0;

    if (buf == NULL)
        return -1;
    for (;;) {
        ssize_t got;

        if (used + 1 >= cap) {
            char *grown;

            if (cap >= max_bytes)
                break;
            grown = realloc(buf, cap * 2);
            if (grown == NULL) {
                free(buf);
                return -1;
            }
            buf = grown;
            cap *= 2;
        }
        got = read(fd, buf + used, cap - used - 1);
        if (got < 0) {
            if (errno == EINTR)
                continue;
            free(buf);
            return -1;
        }
        if (got == 0)
            break;
        used += (size_t)got;
    }
    buf[used] = '\0';
    *out = buf;
    *len = used;
    return 0;
}

/* HTTPS: use the system curl tool through a pipe. */
static int https_get(const char *url, char **body, size_t *len, int timeout_ms)
{
    int fds[2];
    pid_t pid;
    char secs[24];
    int status = 0;

    if (pipe(fds) != 0)
        return -1;
    snprintf(secs, sizeof secs, "%d", (timeout_ms < 0 ? 15000 : timeout_ms) / 1000);
    pid = fork();
    if (pid < 0) {
        close(fds[0]);
        close(fds[1]);
        return -1;
    }
    if (pid == 0) {
        close(fds[0]);
        dup2(fds[1], STDOUT_FILENO);
        close(fds[1]);
        execlp("curl", "curl", "-fsSL", "--max-time", secs, "--proto", "=https",
               "-A", "PrimeHarmattanOS/1.0", url, (char *)NULL);
        _exit(127);
    }
    close(fds[1]);
    if (read_pipe_all(fds[0], body, len, 4u * 1024u * 1024u) != 0) {
        close(fds[0]);
        waitpid(pid, &status, 0);
        return -1;
    }
    close(fds[0]);
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) {
            free(*body);
            *body = NULL;
            return -1;
        }
    }
    if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
        free(*body);
        *body = NULL;
        *len = 0;
        errno = WEXITSTATUS(status) == 127 ? ENOSYS : EIO;
        return -1;
    }
    return 0;
}

int prime_http_get(const char *url, char **body, size_t *len, int timeout_ms)
{
    char host[256];
    char path[1024];
    int port = 0;
    int tls = 0;
    int wait_ms = timeout_ms < 0 ? 15000 : timeout_ms;
    struct addrinfo hints;
    struct addrinfo *res = NULL;
    struct addrinfo *ai;
    char port_text[16];
    int fd = -1;
    char request[1400];
    int req_len;
    char *buf = NULL;
    size_t cap = 8192;
    size_t used = 0;
    char *end_headers;
    size_t body_start;

    last_offline = 0;
    if (body == NULL || len == NULL || url == NULL) {
        errno = EINVAL;
        return -1;
    }
    *body = NULL;
    *len = 0;

    if (prime_url_parse(url, host, sizeof host, &port, path, sizeof path, &tls) != 0)
        return -1;

    if (tls)
        return https_get(url, body, len, wait_ms);

    if (!prime_net_is_online() && access("/proc/net/route", F_OK) == 0) {
        last_offline = 1;
        errno = ENETUNREACH;
        return -1;
    }

    memset(&hints, 0, sizeof hints);
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    snprintf(port_text, sizeof port_text, "%d", port);
    if (getaddrinfo(host, port_text, &hints, &res) != 0) {
        errno = EHOSTUNREACH;
        return -1;
    }

    for (ai = res; ai != NULL; ai = ai->ai_next) {
        int flags;

        fd = socket(ai->ai_family, ai->ai_socktype | SOCK_CLOEXEC, ai->ai_protocol);
        if (fd < 0)
            continue;
        flags = fcntl(fd, F_GETFL);
        fcntl(fd, F_SETFL, flags | O_NONBLOCK);
        if (connect(fd, ai->ai_addr, ai->ai_addrlen) == 0)
            break;
        if (errno == EINPROGRESS && wait_fd(fd, POLLOUT, wait_ms) == 0) {
            int error = 0;
            socklen_t error_len = sizeof error;

            if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &error_len) == 0 && error == 0)
                break;
        }
        close(fd);
        fd = -1;
    }
    freeaddrinfo(res);
    if (fd < 0) {
        last_offline = 1;
        errno = ENETUNREACH;
        return -1;
    }
    fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) & ~O_NONBLOCK);

    req_len = snprintf(request, sizeof request,
                       "GET %s HTTP/1.0\r\nHost: %s\r\nUser-Agent: PrimeOS/1.0\r\n"
                       "Accept: */*\r\nConnection: close\r\n\r\n",
                       path, host);
    if (req_len <= 0 || (size_t)req_len >= sizeof request) {
        close(fd);
        errno = ENAMETOOLONG;
        return -1;
    }
    if (send(fd, request, (size_t)req_len, 0) != req_len) {
        close(fd);
        return -1;
    }

    buf = malloc(cap);
    if (buf == NULL) {
        close(fd);
        errno = ENOMEM;
        return -1;
    }
    for (;;) {
        ssize_t got;

        if (wait_fd(fd, POLLIN, wait_ms) != 0)
            break;
        if (used + 1 >= cap) {
            char *grown;

            if (cap >= 4u * 1024u * 1024u)
                break;
            grown = realloc(buf, cap * 2);
            if (grown == NULL) {
                free(buf);
                close(fd);
                errno = ENOMEM;
                return -1;
            }
            buf = grown;
            cap *= 2;
        }
        got = recv(fd, buf + used, cap - used - 1, 0);
        if (got < 0) {
            if (errno == EINTR)
                continue;
            break;
        }
        if (got == 0)
            break;
        used += (size_t)got;
    }
    close(fd);
    buf[used] = '\0';

    end_headers = strstr(buf, "\r\n\r\n");
    if (end_headers == NULL) {
        free(buf);
        errno = EPROTO;
        return -1;
    }
    body_start = (size_t)(end_headers - buf) + 4;

    /* Check the HTTP status line: 2xx and 3xx are OK. */
    if (strncmp(buf, "HTTP/", 5) == 0) {
        char *space = strchr(buf, ' ');
        if (space != NULL) {
            int code = atoi(space + 1);
            if (code >= 400) {
                free(buf);
                errno = EIO;
                return -1;
            }
        }
    }

    memmove(buf, buf + body_start, used - body_start + 1);
    *body = buf;
    *len = used - body_start;
    return 0;
}
