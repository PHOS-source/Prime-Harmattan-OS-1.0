/* Prime OS - libprime-ipc: UNIX socket helpers for the primed protocol.
 * The protocol is one request line and one JSON reply line per connection.
 */
#ifndef PRIME_IPC_H
#define PRIME_IPC_H

#include <stddef.h>

/* Create, bind (replacing any stale socket file) and listen on path. */
int prime_ipc_listen(const char *path, unsigned int mode, int backlog);

/* Accept one client. timeout_ms < 0 waits forever. */
int prime_ipc_accept(int listen_fd, int timeout_ms);

/* Connect to a primed socket. */
int prime_ipc_connect(const char *path, int timeout_ms);

int prime_ipc_send_all(int fd, const char *data, size_t len);

/* Read one line without the newline. Returns length, 0 on empty, -1 on error. */
int prime_ipc_recv_line(int fd, char *buf, size_t cap, int timeout_ms);

/* One-shot request. Returns 0 and fills reply, or -1. */
int prime_ipc_request(const char *path, const char *request,
                      char *reply, size_t cap, int timeout_ms);

void prime_ipc_close(int fd);

#endif /* PRIME_IPC_H */
