#define _POSIX_C_SOURCE 200809L

#include "prime/common.h"

#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <syslog.h>
#include <unistd.h>

static enum prime_log_level log_level = PRIME_LOG_INFO;
static int log_to_stderr = 1;
static const char *log_ident = "prime";

void prime_log_open(const char *ident, int to_stderr)
{
    log_ident = ident ? ident : "prime";
    log_to_stderr = to_stderr ? 1 : 0;
    if (!log_to_stderr)
        openlog(log_ident, LOG_PID | LOG_NDELAY, LOG_DAEMON);
}

void prime_log_close(void)
{
    if (!log_to_stderr) {
        closelog();
        log_to_stderr = 1;
    }
}

void prime_log_set_level(enum prime_log_level level)
{
    log_level = level;
}

void prime_log_msg(enum prime_log_level level, const char *fmt, ...)
{
    static const int priorities[] = { LOG_DEBUG, LOG_INFO, LOG_WARNING, LOG_ERR };
    static const char *names[] = { "debug", "info", "warn", "error" };
    char msg[1024];
    va_list ap;
    int idx;

    if (fmt == NULL || (int)level < (int)log_level)
        return;

    idx = (int)level;
    if (idx < 0 || idx > 3)
        idx = (int)PRIME_LOG_INFO;

    va_start(ap, fmt);
    vsnprintf(msg, sizeof msg, fmt, ap);
    va_end(ap);

    if (log_to_stderr) {
        char stamp[32];
        prime_iso8601(time(NULL), stamp, sizeof stamp);
        fprintf(stderr, "%s %s[%ld] %s: %s\n",
                stamp, log_ident, (long)getpid(), names[idx], msg);
        fflush(stderr);
    } else {
        syslog(priorities[idx], "%s", msg);
    }
}

int prime_mkdir_p(const char *path, unsigned int mode)
{
    char tmp[1024];
    size_t len;
    char *p;

    if (path == NULL || *path == '\0') {
        errno = EINVAL;
        return -1;
    }
    len = strlen(path);
    if (len >= sizeof tmp) {
        errno = ENAMETOOLONG;
        return -1;
    }
    memcpy(tmp, path, len + 1);

    while (len > 1 && tmp[len - 1] == '/')
        tmp[--len] = '\0';

    for (p = tmp + 1; *p != '\0'; p++) {
        if (*p != '/')
            continue;
        *p = '\0';
        if (mkdir(tmp, (mode_t)mode) != 0 && errno != EEXIST)
            return -1;
        *p = '/';
    }
    if (mkdir(tmp, (mode_t)mode) != 0 && errno != EEXIST)
        return -1;
    return 0;
}

int prime_write_atomic(const char *path, const char *data, size_t len, int mode)
{
    char dir[1024];
    char tmp[1100];
    const char *slash;
    size_t offset = 0;
    int fd;

    if (path == NULL || data == NULL) {
        errno = EINVAL;
        return -1;
    }

    slash = strrchr(path, '/');
    if (slash == NULL) {
        snprintf(dir, sizeof dir, ".");
    } else if (slash == path) {
        snprintf(dir, sizeof dir, "/");
    } else {
        size_t dlen = (size_t)(slash - path);
        if (dlen >= sizeof dir) {
            errno = ENAMETOOLONG;
            return -1;
        }
        memcpy(dir, path, dlen);
        dir[dlen] = '\0';
    }

    if ((size_t)snprintf(tmp, sizeof tmp, "%s/.prime-tmp-XXXXXX", dir) >= sizeof tmp) {
        errno = ENAMETOOLONG;
        return -1;
    }

    fd = mkstemp(tmp);
    if (fd < 0)
        return -1;

    if (fchmod(fd, (mode_t)mode) != 0)
        goto fail;

    while (offset < len) {
        ssize_t written = write(fd, data + offset, len - offset);
        if (written < 0) {
            if (errno == EINTR)
                continue;
            goto fail;
        }
        offset += (size_t)written;
    }

    if (fsync(fd) != 0)
        goto fail;
    if (close(fd) != 0) {
        fd = -1;
        goto fail;
    }
    fd = -1;
    if (rename(tmp, path) != 0)
        return -1;
    return 0;

fail:
    if (fd >= 0)
        close(fd);
    unlink(tmp);
    return -1;
}

int prime_read_all(const char *path, char **out, size_t *len)
{
    char *buf;
    size_t cap = 4096;
    size_t used = 0;
    int fd;

    if (path == NULL || out == NULL || len == NULL) {
        errno = EINVAL;
        return -1;
    }
    *out = NULL;
    *len = 0;

    fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0)
        return -1;

    buf = malloc(cap);
    if (buf == NULL) {
        close(fd);
        errno = ENOMEM;
        return -1;
    }

    for (;;) {
        ssize_t got;

        if (used + 1 >= cap) {
            char *grown = realloc(buf, cap * 2);
            if (grown == NULL) {
                free(buf);
                close(fd);
                errno = ENOMEM;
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
            close(fd);
            return -1;
        }
        if (got == 0)
            break;
        used += (size_t)got;
    }
    close(fd);
    buf[used] = '\0';
    *out = buf;
    *len = used;
    return 0;
}

char *prime_trim(char *s)
{
    char *end;

    if (s == NULL)
        return NULL;
    while (*s == ' ' || *s == '\t' || *s == '\r' || *s == '\n' || *s == '\v' || *s == '\f')
        s++;
    end = s + strlen(s);
    while (end > s && (end[-1] == ' ' || end[-1] == '\t' || end[-1] == '\r' ||
                       end[-1] == '\n' || end[-1] == '\v' || end[-1] == '\f'))
        end--;
    *end = '\0';
    return s;
}

int prime_json_escape(const char *in, char *out, size_t cap)
{
    const unsigned char *p;
    size_t used = 0;

    if (in == NULL || out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }

    for (p = (const unsigned char *)in; *p != '\0'; p++) {
        char esc[8];
        size_t n;

        switch (*p) {
        case '"':
            esc[0] = '\\'; esc[1] = '"'; n = 2; break;
        case '\\':
            esc[0] = '\\'; esc[1] = '\\'; n = 2; break;
        case '\n':
            esc[0] = '\\'; esc[1] = 'n'; n = 2; break;
        case '\r':
            esc[0] = '\\'; esc[1] = 'r'; n = 2; break;
        case '\t':
            esc[0] = '\\'; esc[1] = 't'; n = 2; break;
        default:
            if (*p < 0x20) {
                snprintf(esc, sizeof esc, "\\u%04x", (unsigned int)*p);
                n = 6;
            } else {
                esc[0] = (char)*p;
                n = 1;
            }
            break;
        }
        if (used + n + 1 > cap) {
            out[used] = '\0';
            errno = ENOSPC;
            return -1;
        }
        memcpy(out + used, esc, n);
        used += n;
    }
    out[used] = '\0';
    return 0;
}

long long prime_now_ms(void)
{
    struct timespec ts;

    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0)
        return 0;
    return (long long)ts.tv_sec * 1000LL + (long long)(ts.tv_nsec / 1000000L);
}

void prime_iso8601(time_t t, char *buf, size_t cap)
{
    struct tm tm;

    if (buf == NULL || cap == 0)
        return;
    if (gmtime_r(&t, &tm) == NULL) {
        buf[0] = '\0';
        return;
    }
    strftime(buf, cap, "%Y-%m-%dT%H:%M:%SZ", &tm);
}
