/* Prime OS - libprime-config: read and rewrite key=value config files.
 * Comments, blank lines and key order are kept when the file is saved.
 */
#ifndef PRIME_CONFIG_H
#define PRIME_CONFIG_H

#include <stddef.h>

struct prime_config;

/* Load a config file. A missing file gives an empty config, not an error. */
struct prime_config *prime_config_load(const char *path);
void prime_config_free(struct prime_config *cfg);

/* Get a value, or NULL when the key is not set. */
const char *prime_config_get(const struct prime_config *cfg, const char *key);
const char *prime_config_get_def(const struct prime_config *cfg,
                                 const char *key, const char *fallback);
int prime_config_get_int(const struct prime_config *cfg, const char *key, int fallback);
int prime_config_get_bool(const struct prime_config *cfg, const char *key, int fallback);

/* Set a key in memory. Returns 0 on success. */
int prime_config_set(struct prime_config *cfg, const char *key, const char *value);

/* Write the config back to its path. Returns 0 on success. */
int prime_config_save(struct prime_config *cfg);

size_t prime_config_count(const struct prime_config *cfg);
const char *prime_config_key_at(const struct prime_config *cfg, size_t index);
const char *prime_config_value_at(const struct prime_config *cfg, size_t index);

#endif /* PRIME_CONFIG_H */
