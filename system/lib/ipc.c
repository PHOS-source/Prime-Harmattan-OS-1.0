#define _GNU_SOURCE

#include "prime/ipc.h"

#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>

static int wait_fd(int fd, short events, int timeout_ms)
{
    struct pollfd pfd;
    int rc;

    pfd.fd = fd;
    pfd.events = events;
    pfd.revents = 0;

    do {
        rc = poll(&pfd, 1, timeout_ms);
    } while (rc < 0 && errno == EINTR);

    if (rc <= 0)
        return -1;
    if ((pfd.revents & (events | POLLHUP | POLLERR)) == 0)
        return -1;
    return 0;
}

static int set_blocking(int fd, int blocking)
{
    int flags = fcntl(fd, F_GETFL);

    if (flags < 0)
        return -1;
    if (blocking)
        flags &= ~O_NONBLOCK;
    else
        flags |= O_NONBLOCK;
    return fcntl(fd, F_SETFL, flags);
}

int prime_ipc_listen(const char *path, unsigned int mode, int backlog)
{
    struct sockaddr_un addr;
    int fd;

    if (path == NULL || strlen(path) >= sizeof addr.sun_path) {
        errno = ENAMETOOLONG;
        return -1;
    }

    memset(&addr, 0, sizeof addr);
    addr.sun_family = AF_UNIX;
    memcpy(addr.sun_path, path, strlen(path) + 1);

    fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0)
        return -1;

    unlink(path);
    if (bind(fd, (struct sockaddr *)&addr, sizeof addr) != 0) {
        close(fd);
        return -1;
    }
    if (chmod(path, (mode_t)mode) != 0) {
        close(fd);
        unlink(path);
        return -1;
    }
    if (listen(fd, backlog > 0 ? backlog : 8) != 0) {
        close(fd);
        unlink(path);
        return -1;
    }
    return fd;
}

int prime_ipc_accept(int listen_fd, int timeout_ms)
{
    int fd;

    if (timeout_ms >= 0 && wait_fd(listen_fd, POLLIN, timeout_ms) != 0)
        return -1;

    do {
        fd = accept4(listen_fd, NULL, NULL, SOCK_CLOEXEC);
    } while (fd < 0 && errno == EINTR);

    return fd;
}

int prime_ipc_connect(const char *path, int timeout_ms)
{
    struct sockaddr_un addr;
    int fd;
    int error = 0;
    socklen_t error_len = sizeof error;

    if (path == NULL || strlen(path) >= sizeof addr.sun_path) {
        errno = ENAMETOOLONG;
        return -1;
    }

    memset(&addr, 0, sizeof addr);
    addr.sun_family = AF_UNIX;
    memcpy(addr.sun_path, path, strlen(path) + 1);

    fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0)
        return -1;

    if (set_blocking(fd, 0) != 0) {
        close(fd);
        return -1;
    }

    if (connect(fd, (struct sockaddr *)&addr, sizeof addr) != 0) {
        if (errno != EINPROGRESS && errno != EAGAIN) {
            close(fd);
            return -1;
        }
        if (wait_fd(fd, POLLOUT, timeout_ms < 0 ? 3000 : timeout_ms) != 0) {
            close(fd);
            errno = ETIMEDOUT;
            return -1;
        }
        if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &error_len) != 0 || error != 0) {
            close(fd);
            errno = error != 0 ? error : ECONNREFUSED;
            return -1;
        }
    }

    if (set_blocking(fd, 1) != 0) {
        close(fd);
        return -1;
    }
    return fd;
}

int prime_ipc_send_all(int fd, const char *data, size_t len)
{
    size_t sent = 0;

    if (fd < 0 || (data == NULL && len > 0)) {
        errno = EINVAL;
        return -1;
    }

    while (sent < len) {
        ssize_t written = send(fd, data + sent, len - sent, MSG_NOSIGNAL);
        if (written < 0) {
            if (errno == EINTR)
                continue;
            return -1;
        }
        sent += (size_t)written;
    }
    return 0;
}

int prime_ipc_recv_line(int fd, char *buf, size_t cap, int timeout_ms)
{
    size_t used = 0;

    if (fd < 0 || buf == NULL || cap < 2) {
        errno = EINVAL;
        return -1;
    }

    for (;;) {
        char c;

        if (wait_fd(fd, POLLIN, timeout_ms) != 0)
            return -1;

        for (;;) {
            ssize_t got = recv(fd, &c, 1, 0);
            if (got < 0 && errno == EINTR)
                continue;
            if (got < 0)
                return -1;
            if (got == 0) {
                buf[used] = '\0';
                return (int)used;
            }
            break;
        }

        if (c == '\n') {
            buf[used] = '\0';
            return (int)used;
        }
        if (used + 1 >= cap) {
            buf[used] = '\0';
            errno = EMSGSIZE;
            return -1;
        }
        buf[used++] = c;
    }
}

int prime_ipc_request(const char *path, const char *request,
                      char *reply, size_t cap, int timeout_ms)
{
    char line[1024];
    size_t length;
    int fd;
    int rc;

    if (path == NULL || request == NULL || reply == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }

    length = strlen(request);
    if (length + 2 > sizeof line) {
        errno = ENAMETOOLONG;
        return -1;
    }
    memcpy(line, request, length);
    if (length == 0 || line[length - 1] != '\n')
        line[length++] = '\n';
    line[length] = '\0';

    fd = prime_ipc_connect(path, timeout_ms);
    if (fd < 0)
        return -1;

    if (prime_ipc_send_all(fd, line, length) != 0) {
        prime_ipc_close(fd);
        return -1;
    }

    rc = prime_ipc_recv_line(fd, reply, cap, timeout_ms);
    prime_ipc_close(fd);
    return rc >= 0 ? 0 : -1;
}

void prime_ipc_close(int fd)
{
    if (fd >= 0)
        close(fd);
}
