#define _POSIX_C_SOURCE 200809L

#include "prime/config.h"
#include "prime/common.h"

#include <ctype.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct line {
    int is_kv;
    int quoted;
    char *raw;
    char *key;
    char *value;
};

struct prime_config {
    char *path;
    struct line *lines;
    size_t count;
    size_t capacity;
};

static int grow(struct prime_config *cfg)
{
    struct line *grown;
    size_t cap;

    if (cfg->count < cfg->capacity)
        return 0;
    cap = cfg->capacity == 0 ? 16 : cfg->capacity * 2;
    grown = realloc(cfg->lines, cap * sizeof *grown);
    if (grown == NULL)
        return -1;
    cfg->lines = grown;
    cfg->capacity = cap;
    return 0;
}

static void free_line(struct line *ln)
{
    free(ln->raw);
    free(ln->key);
    free(ln->value);
    memset(ln, 0, sizeof *ln);
}

static void strip_inline_comment(char *value)
{
    char *hash = strstr(value, " #");

    if (hash != NULL)
        *hash = '\0';
}

static int parse_value(char *value)
{
    size_t len = strlen(value);

    if (len >= 2 && (value[0] == '"' || value[0] == '\'') && value[len - 1] == value[0]) {
        value[len - 1] = '\0';
        memmove(value, value + 1, len - 1);
        return 1;
    }
    strip_inline_comment(value);
    return 0;
}

static int add_line(struct prime_config *cfg, char *raw)
{
    char *work = NULL;
    char *trimmed;
    char *eq;
    struct line *ln;

    if (grow(cfg) != 0)
        return -1;

    ln = &cfg->lines[cfg->count];
    memset(ln, 0, sizeof *ln);
    ln->raw = strdup(raw);
    if (ln->raw == NULL)
        return -1;

    trimmed = ln->raw;
    while (*trimmed == ' ' || *trimmed == '\t')
        trimmed++;

    if (*trimmed == '\0' || *trimmed == '#') {
        ln->is_kv = 0;
        cfg->count++;
        return 0;
    }

    work = strdup(raw);
    if (work == NULL) {
        free_line(ln);
        return -1;
    }
    eq = strchr(work, '=');
    if (eq == NULL) {
        free(work);
        ln->is_kv = 0;
        cfg->count++;
        return 0;
    }

    *eq = '\0';
    ln->key = strdup(prime_trim(work));
    ln->value = strdup(prime_trim(eq + 1));
    ln->quoted = ln->value ? parse_value(ln->value) : 0;
    free(work);

    if (ln->key == NULL || ln->value == NULL) {
        free_line(ln);
        return -1;
    }
    ln->is_kv = 1;
    cfg->count++;
    return 0;
}

struct prime_config *prime_config_load(const char *path)
{
    struct prime_config *cfg;
    char *text = NULL;
    size_t len = 0;
    size_t i = 0;

    if (path == NULL) {
        errno = EINVAL;
        return NULL;
    }

    cfg = calloc(1, sizeof *cfg);
    if (cfg == NULL)
        return NULL;
    cfg->path = strdup(path);
    if (cfg->path == NULL) {
        free(cfg);
        return NULL;
    }

    if (prime_read_all(path, &text, &len) != 0)
        return cfg; /* missing file: empty config */

    while (i < len) {
        size_t start = i;
        size_t end;
        char *raw;

        while (i < len && text[i] != '\n')
            i++;
        end = i;
        if (end > start && text[end - 1] == '\r')
            end--;
        if (i < len)
            i++;

        raw = malloc(end - start + 1);
        if (raw == NULL)
            break;
        memcpy(raw, text + start, end - start);
        raw[end - start] = '\0';

        if (add_line(cfg, raw) != 0) {
            free(raw);
            break;
        }
        free(raw);
    }
    free(text);
    return cfg;
}

void prime_config_free(struct prime_config *cfg)
{
    size_t i;

    if (cfg == NULL)
        return;
    for (i = 0; i < cfg->count; i++)
        free_line(&cfg->lines[i]);
    free(cfg->lines);
    free(cfg->path);
    free(cfg);
}

const char *prime_config_get(const struct prime_config *cfg, const char *key)
{
    size_t i;

    if (cfg == NULL || key == NULL)
        return NULL;
    for (i = 0; i < cfg->count; i++) {
        if (cfg->lines[i].is_kv && strcmp(cfg->lines[i].key, key) == 0)
            return cfg->lines[i].value;
    }
    return NULL;
}

const char *prime_config_get_def(const struct prime_config *cfg,
                                 const char *key, const char *fallback)
{
    const char *value = prime_config_get(cfg, key);

    return value != NULL ? value : fallback;
}

int prime_config_get_int(const struct prime_config *cfg, const char *key, int fallback)
{
    const char *value = prime_config_get(cfg, key);
    char *end = NULL;
    long parsed;

    if (value == NULL || *value == '\0')
        return fallback;
    parsed = strtol(value, &end, 10);
    if (end == value)
        return fallback;
    return (int)parsed;
}

int prime_config_get_bool(const struct prime_config *cfg, const char *key, int fallback)
{
    const char *value = prime_config_get(cfg, key);

    if (value == NULL)
        return fallback;
    if (strcmp(value, "1") == 0 || strcmp(value, "true") == 0 ||
        strcmp(value, "yes") == 0 || strcmp(value, "on") == 0)
        return 1;
    if (strcmp(value, "0") == 0 || strcmp(value, "false") == 0 ||
        strcmp(value, "no") == 0 || strcmp(value, "off") == 0)
        return 0;
    return fallback;
}

int prime_config_set(struct prime_config *cfg, const char *key, const char *value)
{
    size_t i;
    char *copy;

    if (cfg == NULL || key == NULL || value == NULL) {
        errno = EINVAL;
        return -1;
    }

    for (i = 0; i < cfg->count; i++) {
        if (!cfg->lines[i].is_kv || strcmp(cfg->lines[i].key, key) != 0)
            continue;
        copy = strdup(value);
        if (copy == NULL)
            return -1;
        free(cfg->lines[i].value);
        cfg->lines[i].value = copy;
        cfg->lines[i].quoted = strpbrk(value, " \t#") != NULL;
        return 0;
    }

    if (grow(cfg) != 0)
        return -1;
    memset(&cfg->lines[cfg->count], 0, sizeof cfg->lines[0]);
    cfg->lines[cfg->count].key = strdup(key);
    cfg->lines[cfg->count].value = strdup(value);
    if (cfg->lines[cfg->count].key == NULL || cfg->lines[cfg->count].value == NULL) {
        free_line(&cfg->lines[cfg->count]);
        return -1;
    }
    cfg->lines[cfg->count].is_kv = 1;
    cfg->lines[cfg->count].quoted = strpbrk(value, " \t#") != NULL;
    cfg->count++;
    return 0;
}

int prime_config_save(struct prime_config *cfg)
{
    char *buffer = NULL;
    size_t length = 0;
    size_t i;
    FILE *stream;
    int rc;

    if (cfg == NULL || cfg->path == NULL) {
        errno = EINVAL;
        return -1;
    }

    stream = open_memstream(&buffer, &length);
    if (stream == NULL)
        return -1;

    for (i = 0; i < cfg->count; i++) {
        struct line *ln = &cfg->lines[i];

        if (!ln->is_kv) {
            fprintf(stream, "%s\n", ln->raw != NULL ? ln->raw : "");
            continue;
        }
        if (ln->quoted)
            fprintf(stream, "%s=\"%s\"\n", ln->key, ln->value);
        else
            fprintf(stream, "%s=%s\n", ln->key, ln->value);
    }

    if (fclose(stream) != 0) {
        free(buffer);
        return -1;
    }

    rc = prime_write_atomic(cfg->path, buffer, length, 0644);
    free(buffer);
    return rc;
}

size_t prime_config_count(const struct prime_config *cfg)
{
    return cfg != NULL ? cfg->count : 0;
}

const char *prime_config_key_at(const struct prime_config *cfg, size_t index)
{
    if (cfg == NULL || index >= cfg->count || !cfg->lines[index].is_kv)
        return NULL;
    return cfg->lines[index].key;
}

const char *prime_config_value_at(const struct prime_config *cfg, size_t index)
{
    if (cfg == NULL || index >= cfg->count || !cfg->lines[index].is_kv)
        return NULL;
    return cfg->lines[index].value;
}
