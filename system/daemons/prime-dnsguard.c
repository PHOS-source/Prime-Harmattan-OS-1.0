/* Prime OS - prime-dnsguard: keeps /etc/resolv.conf on the local resolver.
 *
 * A DHCP client, a VPN tool or an app can put a third-party resolver into
 * /etc/resolv.conf. This service checks the file and puts the Prime OS
 * loopback-only version back, then tells primed so the Events pane shows it.
 */
#define _POSIX_C_SOURCE 200809L

#include "prime/common.h"
#include "prime/ipc.h"

#include <ctype.h>
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static volatile sig_atomic_t stop_requested = 0;

static void on_signal(int sig)
{
    (void)sig;
    stop_requested = 1;
}

static int is_loopback(const char *address)
{
    return strncmp(address, "127.", 4) == 0 || strcmp(address, "::1") == 0;
}

/* Find the first name server that is not on loopback.
 * Returns 1 and fills out when found, 0 when all are loopback, -1 when
 * the file cannot be read. */
static int find_foreign_nameserver(const char *path, char *out, size_t cap)
{
    char line[256];
    FILE *fp;
    int found = 0;

    fp = fopen(path, "r");
    if (fp == NULL)
        return -1;

    while (fgets(line, sizeof line, fp) != NULL) {
        char *trimmed = prime_trim(line);
        char *address;
        char *end;

        if (strncmp(trimmed, "nameserver", 10) != 0)
            continue;
        address = trimmed + 10;
        while (*address == ' ' || *address == '\t')
            address++;
        end = address;
        while (*end != '\0' && !isspace((unsigned char)*end))
            end++;
        *end = '\0';
        if (*address == '\0' || is_loopback(address))
            continue;

        snprintf(out, cap, "%s", address);
        found = 1;
        break;
    }
    fclose(fp);
    return found;
}

static int load_canonical(const char *path, char *buf, size_t cap)
{
    char *text = NULL;
    size_t len = 0;

    if (prime_read_all(path, &text, &len) == 0) {
        snprintf(buf, cap, "%s", text);
        free(text);
        return 0;
    }
    snprintf(buf, cap, "nameserver 127.0.0.1\noptions edns0 trust-ad\n");
    return -1;
}

static void notify_primed(const char *socket_path, const char *message)
{
    char request[512];
    char reply[512];

    snprintf(request, sizeof request, "notify %s", message);
    if (prime_ipc_request(socket_path, request, reply, sizeof reply, 1000) != 0)
        prime_debug("primed not reachable: %s", strerror(errno));
}

static int restore(const char *resolv_path, const char *canonical_path,
                   const char *socket_path, const char *offender)
{
    char text[1024];
    char message[320];

    load_canonical(canonical_path, text, sizeof text);
    if (prime_write_atomic(resolv_path, text, strlen(text), 0444) != 0) {
        prime_error("cannot restore %s: %s", resolv_path, strerror(errno));
        return -1;
    }

    snprintf(message, sizeof message,
             "Blocked third-party DNS %s, restored 127.0.0.1", offender);
    prime_warn("%s", message);
    notify_primed(socket_path, message);
    return 0;
}

static void sleep_seconds(unsigned int seconds)
{
    struct timespec delay;

    delay.tv_sec = (time_t)seconds;
    delay.tv_nsec = 0;
    while (!stop_requested && nanosleep(&delay, &delay) != 0) {
        if (errno != EINTR)
            break;
    }
}

static void usage(void)
{
    fprintf(stderr,
            "Usage: prime-dnsguard [-i SECONDS] [-r RESOLV_CONF] [-c CANONICAL]\n"
            "                     [-s SOCKET] [-1] [-v]\n"
            "  -i SECONDS   check interval (default 5)\n"
            "  -r PATH      resolv.conf to watch (default /etc/resolv.conf)\n"
            "  -c PATH      canonical loopback resolver file\n"
            "  -s PATH      primed socket\n"
            "  -1           check once and exit (for tests)\n");
}

int main(int argc, char **argv)
{
    unsigned int interval = 5;
    const char *resolv_path = "/etc/resolv.conf";
    const char *canonical_path = "/usr/share/prime/resolv.conf.prime";
    const char *socket_path = PRIME_SOCK_PATH;
    int once = 0;
    int opt;

    while ((opt = getopt(argc, argv, "i:r:c:s:1vh")) != -1) {
        switch (opt) {
        case 'i':
            interval = (unsigned int)strtoul(optarg, NULL, 10);
            if (interval < 1)
                interval = 1;
            break;
        case 'r':
            resolv_path = optarg;
            break;
        case 'c':
            canonical_path = optarg;
            break;
        case 's':
            socket_path = optarg;
            break;
        case '1':
            once = 1;
            break;
        case 'v':
            prime_log_set_level(PRIME_LOG_DEBUG);
            break;
        default:
            usage();
            return 2;
        }
    }

    prime_log_open("prime-dnsguard", 1);
    signal(SIGTERM, on_signal);
    signal(SIGINT, on_signal);

    prime_info("watching %s every %u s", resolv_path, interval);

    do {
        char offender[64];
        int foreign = find_foreign_nameserver(resolv_path, offender, sizeof offender);

        if (foreign > 0)
            restore(resolv_path, canonical_path, socket_path, offender);
        else if (foreign < 0)
            prime_debug("%s not readable: %s", resolv_path, strerror(errno));

        if (!once)
            sleep_seconds(interval);
    } while (!once && !stop_requested);

    prime_log_close();
    return 0;
}
