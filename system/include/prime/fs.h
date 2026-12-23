/* Prime OS - libprime-fs: file system and storage helpers. */
#ifndef PRIME_FS_H
#define PRIME_FS_H

#include <stddef.h>

int prime_fs_exists(const char *path);
/* Size of a file in bytes, or -1. */
long long prime_fs_size(const char *path);
/* Space on the file system that holds path. Returns 0 on success. */
int prime_fs_free(const char *path, unsigned long long *total_bytes,
                  unsigned long long *free_bytes);
/* JSON: {"ok":true,"path":"...","total_bytes":N,"free_bytes":N,"entries":[{"name":"...","dir":true,"bytes":N}]} */
int prime_fs_stat_json(const char *path, char *out, size_t cap);
/* Mounted file systems with type and options, read from /proc/mounts.
 * JSON: {"ok":true,"mounts":[{"device":"...","path":"...","type":"...","options":"..."}]} */
int prime_fs_mounts_json(const char *proc_mounts, char *out, size_t cap);

#endif /* PRIME_FS_H */
