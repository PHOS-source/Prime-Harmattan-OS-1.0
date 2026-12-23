/* Prime OS - libprime-sysinfo: platform state from /proc and /sys. */
#ifndef PRIME_SYSINFO_H
#define PRIME_SYSINFO_H

#include <stddef.h>

struct prime_sysinfo {
    double load1;
    double load5;
    double load15;
    unsigned long uptime_s;
    unsigned long long mem_total_kb;
    unsigned long long mem_avail_kb;
    unsigned long long swap_total_kb;
    unsigned long long swap_free_kb;
    unsigned int cpu_count;
};

/* Read load, uptime, memory and CPU count. Returns 0 on success. */
int prime_sysinfo_read(struct prime_sysinfo *out);

/* Byte counters for an interface (NULL = first interface that is not lo). */
int prime_net_counters(const char *iface,
                       unsigned long long *rx_bytes,
                       unsigned long long *tx_bytes);

/* Battery charge and charging flag. Returns 0 when a battery exists, else -1. */
int prime_battery_status(int *percent, int *charging);

/* Copy the host name into buf. */
void prime_hostname(char *buf, size_t cap);

#endif /* PRIME_SYSINFO_H */
