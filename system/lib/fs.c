#define _POSIX_C_SOURCE 200809L

#include "prime/fs.h"

#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/statvfs.h>

int prime_fs_exists(const char *path)
{
    struct stat st;

    return path != NULL && stat(path, &st) == 0;
}

long long prime_fs_size(const char *path)
{
    struct stat st;

    if (path == NULL || stat(path, &st) != 0 || !S_ISREG(st.st_mode))
        return -1;
    return (long long)st.st_size;
}

int prime_fs_free(const char *path, unsigned long long *total_bytes,
                  unsigned long long *free_bytes)
{
    struct statvfs vfs;

    if (path == NULL) {
        errno = EINVAL;
        return -1;
    }
    if (statvfs(path, &vfs) != 0)
        return -1;
    if (total_bytes != NULL)
        *total_bytes = (unsigned long long)vfs.f_blocks * (unsigned long long)vfs.f_frsize;
    if (free_bytes != NULL)
        *free_bytes = (unsigned long long)vfs.f_bavail * (unsigned long long)vfs.f_frsize;
    return 0;
}

static void json_add_str(char *out, size_t cap, size_t *used, const char *text)
{
    const unsigned char *p;

    if (*used + 1 >= cap)
        return;
    out[(*used)++] = '"';
    for (p = (const unsigned char *)(text != NULL ? text : ""); *p != '\0'; p++) {
        char esc[8];
        const char *add = NULL;
        size_t n = 0;

        if (*p == '"') add = "\\\"";
        else if (*p == '\\') add = "\\\\";
        else if (*p == '\n') add = "\\n";
        else if (*p == '\r') add = "\\r";
        else if (*p == '\t') add = "\\t";
        else if (*p < 0x20) {
            snprintf(esc, sizeof esc, "\\u%04x", (unsigned int)*p);
            add = esc;
        }
        if (add != NULL) {
            n = strlen(add);
            if (*used + n + 1 >= cap)
                break;
            memcpy(out + *used, add, n);
            *used += n;
        } else {
            if (*used + 2 >= cap)
                break;
            out[(*used)++] = (char)*p;
        }
    }
    if (*used + 1 < cap)
        out[(*used)++] = '"';
    out[*used] = '\0';
}

int prime_fs_stat_json(const char *path, char *out, size_t cap)
{
    struct stat st;
    DIR *d;
    struct dirent *entry;
    unsigned long long total = 0;
    unsigned long long free_bytes = 0;
    size_t used = 0;
    int count = 0;
    int n;

    if (path == NULL || out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    if (stat(path, &st) != 0)
        return -1;
    prime_fs_free(path, &total, &free_bytes);
    snprintf(out, cap, "{\"ok\":true,\"path\":");
    used = strlen(out);
    json_add_str(out, cap, &used, path);
    n = snprintf(out + used, cap - used,
                 ",\"total_bytes\":%llu,\"free_bytes\":%llu,\"entries\":[",
                 total, free_bytes);
    if (n < 0 || (size_t)n >= cap - used)
        return -1;
    used += (size_t)n;

    d = opendir(path);
    if (d != NULL) {
        while ((entry = readdir(d)) != NULL && count < 64) {
            char child[512];
            struct stat cst;

            if (strcmp(entry->d_name, ".") == 0 || strcmp(entry->d_name, "..") == 0)
                continue;
            snprintf(child, sizeof child, "%s/%s", path, entry->d_name);
            if (stat(child, &cst) != 0)
                continue;
            n = snprintf(out + used, cap - used, "%s{\"name\":", count > 0 ? "," : "");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_add_str(out, cap, &used, entry->d_name);
            n = snprintf(out + used, cap - used, ",\"dir\":%s,\"bytes\":%lld}",
                         S_ISDIR(cst.st_mode) ? "true" : "false", (long long)cst.st_size);
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            count++;
        }
        closedir(d);
    }
    snprintf(out + used, cap - used, "],\"count\":%d}", count);
    return 0;
}

int prime_fs_mounts_json(const char *proc_mounts, char *out, size_t cap)
{
    const char *path = proc_mounts != NULL ? proc_mounts : "/proc/mounts";
    char line[512];
    FILE *fp;
    size_t used = 0;
    int count = 0;
    int n;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    fp = fopen(path, "r");
    if (fp == NULL)
        return -1;
    snprintf(out, cap, "{\"ok\":true,\"mounts\":[");
    used = strlen(out);
    while (fgets(line, sizeof line, fp) != NULL && count < 64) {
        char dev[256];
        char mnt[256];
        char type[64];
        char opts[256];

        if (sscanf(line, "%255s %255s %63s %255s", dev, mnt, type, opts) != 4)
            continue;
        n = snprintf(out + used, cap - used, "%s{\"device\":", count > 0 ? "," : "");
        if (n < 0 || (size_t)n >= cap - used)
            break;
        used += (size_t)n;
        json_add_str(out, cap, &used, dev);
        n = snprintf(out + used, cap - used, ",\"path\":");
        if (n < 0 || (size_t)n >= cap - used)
            break;
        used += (size_t)n;
        json_add_str(out, cap, &used, mnt);
        n = snprintf(out + used, cap - used, ",\"type\":");
        if (n < 0 || (size_t)n >= cap - used)
            break;
        used += (size_t)n;
        json_add_str(out, cap, &used, type);
        n = snprintf(out + used, cap - used, ",\"options\":");
        if (n < 0 || (size_t)n >= cap - used)
            break;
        used += (size_t)n;
        json_add_str(out, cap, &used, opts);
        n = snprintf(out + used, cap - used, "}");
        if (n < 0 || (size_t)n >= cap - used)
            break;
        used += (size_t)n;
        count++;
    }
    fclose(fp);
    snprintf(out + used, cap - used, "],\"count\":%d}", count);
    return 0;
}
