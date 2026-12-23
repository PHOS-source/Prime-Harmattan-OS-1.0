#define _POSIX_C_SOURCE 200809L

#include "prime/tts.h"

#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

static char *trim(char *s)
{
    char *end;

    while (*s == ' ' || *s == '\t' || *s == '\r' || *s == '\n')
        s++;
    end = s + strlen(s);
    while (end > s && (end[-1] == ' ' || end[-1] == '\t' || end[-1] == '\r' || end[-1] == '\n'))
        end--;
    *end = '\0';
    return s;
}

static void copy_field(char *dst, size_t cap, const char *src)
{
    if (cap == 0)
        return;
    snprintf(dst, cap, "%s", src != NULL ? src : "");
}

static void parse_voice_dir(const char *dir, const char *id, struct prime_voice *out)
{
    char path[512];
    char line[512];
    FILE *fp;

    memset(out, 0, sizeof *out);
    copy_field(out->id, sizeof out->id, id);
    copy_field(out->name, sizeof out->name, id);
    copy_field(out->lang, sizeof out->lang, "en");
    copy_field(out->gender, sizeof out->gender, "none");
    copy_field(out->engine, sizeof out->engine, "unknown");
    snprintf(out->dir, sizeof out->dir, "%s/%s", dir, id);

    snprintf(path, sizeof path, "%s/%s/voice.conf", dir, id);
    fp = fopen(path, "r");
    if (fp != NULL) {
        while (fgets(line, sizeof line, fp) != NULL) {
            char *eq;
            char *key;
            char *value;

            key = trim(line);
            if (*key == '\0' || *key == '#')
                continue;
            eq = strchr(key, '=');
            if (eq == NULL)
                continue;
            *eq = '\0';
            key = trim(key);
            value = trim(eq + 1);
            if (strcmp(key, "NAME") == 0) copy_field(out->name, sizeof out->name, value);
            else if (strcmp(key, "LANG") == 0) copy_field(out->lang, sizeof out->lang, value);
            else if (strcmp(key, "GENDER") == 0) copy_field(out->gender, sizeof out->gender, value);
            else if (strcmp(key, "ENGINE") == 0) copy_field(out->engine, sizeof out->engine, value);
            else if (strcmp(key, "MODEL") == 0) copy_field(out->model, sizeof out->model, value);
        }
        fclose(fp);
    }

    if (out->model[0] != '\0') {
        struct stat st;

        snprintf(path, sizeof path, "%s/%s/%s", dir, id, out->model);
        if (stat(path, &st) == 0 && S_ISREG(st.st_mode)) {
            out->model_bytes = (unsigned long long)st.st_size;
            out->ready = st.st_size > 1024;
        }
    }
}

int prime_voice_find(const char *dir, const char *lang, const char *gender,
                     struct prime_voice *out)
{
    const char *base = dir != NULL ? dir : PRIME_VOICE_DIR;
    DIR *d;
    struct dirent *entry;
    int found = -1;

    if (lang == NULL || out == NULL) {
        errno = EINVAL;
        return -1;
    }
    d = opendir(base);
    if (d == NULL)
        return -1;

    while ((entry = readdir(d)) != NULL) {
        struct prime_voice v;

        if (entry->d_name[0] == '.')
            continue;
        parse_voice_dir(base, entry->d_name, &v);
        if (strcmp(v.lang, lang) != 0)
            continue;
        if (gender != NULL && *gender != '\0' && strcmp(v.gender, gender) != 0)
            continue;
        if (!v.ready)
            continue;
        *out = v;
        found = 0;
        if (gender != NULL)
            break;
    }
    closedir(d);
    if (found != 0)
        errno = ENOENT;
    return found;
}

static void append_escaped(char *out, size_t cap, size_t *used, const char *text)
{
    const unsigned char *p;

    for (p = (const unsigned char *)text; *p != '\0'; p++) {
        const char *esc = NULL;
        char uni[8];
        size_t need = 1;

        if (*p == '"') esc = "\\\"";
        else if (*p == '\\') esc = "\\\\";
        else if (*p < 0x20) {
            snprintf(uni, sizeof uni, "\\u%04x", (unsigned int)*p);
            esc = uni;
        }
        if (esc != NULL) {
            size_t n = strlen(esc);
            if (*used + n + 1 >= cap)
                return;
            memcpy(out + *used, esc, n);
            *used += n;
        } else {
            if (*used + need + 1 >= cap)
                return;
            out[(*used)++] = (char)*p;
        }
    }
    out[*used] = '\0';
}

int prime_voice_list_json(const char *dir, char *out, size_t cap)
{
    const char *base = dir != NULL ? dir : PRIME_VOICE_DIR;
    DIR *d;
    struct dirent *entry;
    size_t used = 0;
    int count = 0;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    out[0] = '\0';
    if ((size_t)snprintf(out, cap, "{\"ok\":true,\"dir\":\"%s\",\"voices\":[", base) >= cap)
        return -1;
    used = strlen(out);

    d = opendir(base);
    if (d != NULL) {
        while ((entry = readdir(d)) != NULL) {
            struct prime_voice v;
            int n;

            if (entry->d_name[0] == '.')
                continue;
            parse_voice_dir(base, entry->d_name, &v);
            n = snprintf(out + used, cap - used,
                         "%s{\"id\":\"%s\",\"name\":\"%s\",\"lang\":\"%s\","
                         "\"gender\":\"%s\",\"engine\":\"%s\",\"model\":\"%s\","
                         "\"bytes\":%llu,\"ready\":%s}",
                         count > 0 ? "," : "", v.id, v.name, v.lang, v.gender,
                         v.engine, v.model, v.model_bytes, v.ready ? "true" : "false");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            count++;
        }
        closedir(d);
    }
    if ((size_t)snprintf(out + used, cap - used, "],\"count\":%d}", count) >= cap - used)
        return -1;
    return 0;
}
