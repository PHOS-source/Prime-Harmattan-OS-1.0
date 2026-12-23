#define _POSIX_C_SOURCE 200809L

#include "prime/sysinfo.h"
#include "prime/common.h"

#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int read_meminfo(struct prime_sysinfo *out)
{
    char line[256];
    FILE *fp = fopen("/proc/meminfo", "r");

    if (fp == NULL)
        return -1;

    while (fgets(line, sizeof line, fp) != NULL) {
        char key[64];
        unsigned long long value;

        if (sscanf(line, "%63s %llu", key, &value) != 2)
            continue;
        if (strcmp(key, "MemTotal:") == 0)
            out->mem_total_kb = value;
        else if (strcmp(key, "MemAvailable:") == 0)
            out->mem_avail_kb = value;
        else if (strcmp(key, "SwapTotal:") == 0)
            out->swap_total_kb = value;
        else if (strcmp(key, "SwapFree:") == 0)
            out->swap_free_kb = value;
    }
    fclose(fp);
    return 0;
}

int prime_sysinfo_read(struct prime_sysinfo *out)
{
    FILE *fp;
    double up = 0.0;
    long cpus;

    if (out == NULL) {
        errno = EINVAL;
        return -1;
    }
    memset(out, 0, sizeof *out);

    fp = fopen("/proc/loadavg", "r");
    if (fp != NULL) {
        if (fscanf(fp, "%lf %lf %lf", &out->load1, &out->load5, &out->load15) != 3)
            memset(out, 0, sizeof *out);
        fclose(fp);
    }

    fp = fopen("/proc/uptime", "r");
    if (fp != NULL) {
        if (fscanf(fp, "%lf", &up) == 1)
            out->uptime_s = (unsigned long)up;
        fclose(fp);
    }

    read_meminfo(out);

    cpus = sysconf(_SC_NPROCESSORS_ONLN);
    out->cpu_count = cpus > 0 ? (unsigned int)cpus : 1;
    return 0;
}

int prime_net_counters(const char *iface,
                       unsigned long long *rx_bytes,
                       unsigned long long *tx_bytes)
{
    char line[512];
    FILE *fp;
    int line_no = 0;
    int found = -1;

    if (rx_bytes == NULL || tx_bytes == NULL) {
        errno = EINVAL;
        return -1;
    }

    fp = fopen("/proc/net/dev", "r");
    if (fp == NULL)
        return -1;

    while (fgets(line, sizeof line, fp) != NULL) {
        char *colon;
        char *name;
        unsigned long long rx, tx;

        if (line_no++ < 2)
            continue;

        name = prime_trim(line);
        colon = strchr(name, ':');
        if (colon == NULL)
            continue;
        *colon = '\0';
        name = prime_trim(name);

        if (iface == NULL) {
            if (strcmp(name, "lo") == 0)
                continue;
        } else if (strcmp(name, iface) != 0) {
            continue;
        }

        if (sscanf(colon + 1, " %llu %*u %*u %*u %*u %*u %*u %*u %llu",
                   &rx, &tx) != 2)
            continue;

        *rx_bytes = rx;
        *tx_bytes = tx;
        found = 0;
        break;
    }
    fclose(fp);
    return found;
}

static int read_number(const char *path, int *value)
{
    FILE *fp = fopen(path, "r");
    int parsed;

    if (fp == NULL)
        return -1;
    parsed = fscanf(fp, "%d", value);
    fclose(fp);
    return parsed == 1 ? 0 : -1;
}

int prime_battery_status(int *percent, int *charging)
{
    DIR *dir;
    struct dirent *entry;
    int found = -1;

    if (percent == NULL || charging == NULL) {
        errno = EINVAL;
        return -1;
    }
    *percent = -1;
    *charging = 0;

    dir = opendir("/sys/class/power_supply");
    if (dir == NULL)
        return -1;

    while ((entry = readdir(dir)) != NULL) {
        char path[512];
        char status[32];
        FILE *fp;

        if (strncmp(entry->d_name, "BAT", 3) != 0)
            continue;

        snprintf(path, sizeof path, "/sys/class/power_supply/%s/capacity", entry->d_name);
        if (read_number(path, percent) != 0)
            continue;

        snprintf(path, sizeof path, "/sys/class/power_supply/%s/status", entry->d_name);
        fp = fopen(path, "r");
        if (fp != NULL) {
            if (fgets(status, sizeof status, fp) != NULL) {
                status[strcspn(status, "\r\n")] = '\0';
                *charging = (strcmp(status, "Charging") == 0 ||
                             strcmp(status, "Full") == 0);
            }
            fclose(fp);
        }
        found = 0;
        break;
    }
    closedir(dir);
    return found;
}

void prime_hostname(char *buf, size_t cap)
{
    if (buf == NULL || cap == 0)
        return;
    if (gethostname(buf, cap - 1) != 0) {
        snprintf(buf, cap, "prime-os");
        return;
    }
    buf[cap - 1] = '\0';
}
