/* Prime OS - libprime-common: logging, files and small helpers.
 * Shared by every Prime OS system daemon and tool.
 */
#ifndef PRIME_COMMON_H
#define PRIME_COMMON_H

#include <stddef.h>
#include <sys/types.h>
#include <time.h>

#define PRIME_VERSION "1.0.0"
#define PRIME_SOCK_PATH "/run/prime/primed.sock"
#define PRIME_CONF_PATH "/etc/prime/prime.conf"
#define PRIME_RUN_DIR "/run/prime"

enum prime_log_level {
    PRIME_LOG_DEBUG = 0,
    PRIME_LOG_INFO,
    PRIME_LOG_WARN,
    PRIME_LOG_ERROR
};

/* Open logging. to_stderr = 1 for tools, 0 for daemons (uses syslog). */
void prime_log_open(const char *ident, int to_stderr);
void prime_log_close(void);
void prime_log_set_level(enum prime_log_level level);
void prime_log_msg(enum prime_log_level level, const char *fmt, ...)
    __attribute__((format(printf, 2, 3)));

#define prime_debug(...) prime_log_msg(PRIME_LOG_DEBUG, __VA_ARGS__)
#define prime_info(...) prime_log_msg(PRIME_LOG_INFO, __VA_ARGS__)
#define prime_warn(...) prime_log_msg(PRIME_LOG_WARN, __VA_ARGS__)
#define prime_error(...) prime_log_msg(PRIME_LOG_ERROR, __VA_ARGS__)

/* Create every missing directory in path. */
int prime_mkdir_p(const char *path, unsigned int mode);

/* Write a file through a temp file and rename, so readers never see half a file. */
int prime_write_atomic(const char *path, const char *data, size_t len, int mode);

/* Read a whole file into a malloc'd, NUL-terminated buffer. Caller frees. */
int prime_read_all(const char *path, char **out, size_t *len);

/* Trim leading and trailing white space in place. Returns the new start. */
char *prime_trim(char *s);

/* Escape a string for a JSON value. Returns 0, or -1 when out was too small. */
int prime_json_escape(const char *in, char *out, size_t cap);

/* Milliseconds on the monotonic clock. */
long long prime_now_ms(void);

/* Format a UTC time as 2026-12-14T09:39:00Z. */
void prime_iso8601(time_t t, char *buf, size_t cap);

#endif /* PRIME_COMMON_H */
