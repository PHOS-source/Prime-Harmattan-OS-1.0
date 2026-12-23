/* Prime OS - libprime-net: internet access for Prime OS apps and Prime AOS.
 * Plain HTTP is done with sockets. HTTPS is done with the system curl tool,
 * when it is installed. Every request goes through Prime Firewall DNS.
 */
#ifndef PRIME_NET_H
#define PRIME_NET_H

#include <stddef.h>

/* Split a URL into host, port, path and tls flag.
 * Accepts http://host[:port]/path, https://host[:port]/path and host/path.
 * Returns 0 on success, -1 on a bad URL. */
int prime_url_parse(const char *url, char *host, size_t host_cap, int *port,
                    char *path, size_t path_cap, int *tls);

/* 1 when the device has a default network route, 0 when it is offline. */
int prime_net_is_online(void);

/* GET a URL. On success *body is a malloc'd buffer (NUL-terminated) and
 * *len is its size. Caller frees. timeout_ms < 0 uses 15000 ms. */
int prime_http_get(const char *url, char **body, size_t *len, int timeout_ms);

/* 1 when the last prime_http_get failed because the device is offline. */
int prime_net_last_error_offline(void);

#endif /* PRIME_NET_H */
