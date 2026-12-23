#define _POSIX_C_SOURCE 200809L

#include "prime/apps.h"

#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

static void mkdir_path(const char *path)
{
    char tmp[512];
    char *p;

    snprintf(tmp, sizeof tmp, "%s", path);
    for (p = tmp + 1; *p != '\0'; p++) {
        if (*p == '/') {
            *p = '\0';
            mkdir(tmp, 0755);
            *p = '/';
        }
    }
    mkdir(tmp, 0755);
}

static void app_dir(const char *root, const char *name, char *out, size_t cap)
{
    const char *base = root != NULL ? root : PRIME_APPS_ROOT;

    snprintf(out, cap, "%s/%s", base, name);
    mkdir_path(out);
}

/* Copy text for one TSV field: tabs and new lines become spaces. */
static void clean_field(const char *in, char *out, size_t cap)
{
    size_t used = 0;

    if (cap == 0)
        return;
    for (; in != NULL && *in != '\0' && used + 1 < cap; in++) {
        char c = *in;

        if (c == '\t' || c == '\r' || c == '\n')
            c = ' ';
        out[used++] = c;
    }
    out[used] = '\0';
}

static void json_str(char *out, size_t cap, size_t *used, const char *text)
{
    const unsigned char *p;

    if (*used + 1 >= cap)
        return;
    out[(*used)++] = '"';
    for (p = (const unsigned char *)(text != NULL ? text : ""); *p != '\0'; p++) {
        char esc[8];
        const char *add = NULL;
        size_t n;

        if (*p == '"') add = "\\\"";
        else if (*p == '\\') add = "\\\\";
        else if (*p < 0x20) {
            snprintf(esc, sizeof esc, "\\u%04x", (unsigned int)*p);
            add = esc;
        }
        if (add != NULL) {
            n = strlen(add);
            if (*used + n + 2 >= cap)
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

/* Split a tab separated line in place. The last field takes the remainder,
 * so a message body can hold tabs. Returns the number of fields found. */
static int split_tabs(char *line, char *fields[], int max_fields)
{
    int count = 0;
    char *p = line;

    while (count < max_fields - 1) {
        char *tab = strchr(p, '\t');

        if (tab == NULL)
            break;
        *tab = '\0';
        fields[count++] = p;
        p = tab + 1;
    }
    fields[count++] = p;
    return count;
}

static void strip_newline(char *s)
{
    size_t len = strlen(s);

    while (len > 0 && (s[len - 1] == '\n' || s[len - 1] == '\r'))
        s[--len] = '\0';
}

static void now_hhmm(char *out, size_t cap)
{
    time_t t = time(NULL);
    struct tm tm;

    if (localtime_r(&t, &tm) != NULL)
        strftime(out, cap, "%H:%M", &tm);
    else
        snprintf(out, cap, "Now");
}

static int append_line(const char *path, const char *line)
{
    FILE *fp = fopen(path, "a");

    if (fp == NULL)
        return -1;
    if (fputs(line, fp) == EOF || fputc('\n', fp) == EOF) {
        fclose(fp);
        return -1;
    }
    return fclose(fp) == 0 ? 0 : -1;
}

/* ---------------- Contacts ---------------- */

int prime_contacts_add(const char *root, const char *name, const char *phone)
{
    char dir[400];
    char path[480];
    char clean_name[80];
    char clean_phone[40];
    char line[512];
    char *out;
    size_t out_cap = 65536;
    size_t used = 0;
    FILE *in;
    FILE *fp;

    if (name == NULL || *name == '\0' || phone == NULL || *phone == '\0') {
        errno = EINVAL;
        return -1;
    }
    clean_field(name, clean_name, sizeof clean_name);
    clean_field(phone, clean_phone, sizeof clean_phone);
    if (clean_name[0] == '\0' || clean_phone[0] == '\0') {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "contacts", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/contacts.tsv", dir);

    out = malloc(out_cap);
    if (out == NULL)
        return -1;
    out[0] = '\0';

    in = fopen(path, "r");
    if (in != NULL) {
        while (fgets(line, sizeof line, in) != NULL) {
            char copy[512];
            char *tab;

            snprintf(copy, sizeof copy, "%s", line);
            strip_newline(copy);
            tab = strchr(copy, '\t');
            if (tab != NULL)
                *tab = '\0';
            if (strcmp(copy, clean_name) == 0)
                continue; /* drop the old record with the same name */
            if (used + strlen(line) + 1 < out_cap) {
                memcpy(out + used, line, strlen(line));
                used += strlen(line);
            }
        }
        fclose(in);
    }

    fp = fopen(path, "w");
    if (fp == NULL) {
        free(out);
        return -1;
    }
    fwrite(out, 1, used, fp);
    fprintf(fp, "%s\t%s\n", clean_name, clean_phone);
    free(out);
    return fclose(fp) == 0 ? 0 : -1;
}

int prime_contacts_remove(const char *root, const char *name)
{
    char dir[400];
    char path[480];
    char line[512];
    char *out;
    size_t out_cap = 65536;
    size_t used = 0;
    FILE *in;
    FILE *fp;
    int removed = 0;

    if (name == NULL) {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "contacts", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/contacts.tsv", dir);
    in = fopen(path, "r");
    if (in == NULL)
        return -1;
    out = malloc(out_cap);
    if (out == NULL) {
        fclose(in);
        return -1;
    }
    while (fgets(line, sizeof line, in) != NULL) {
        char copy[512];
        char *tab;

        snprintf(copy, sizeof copy, "%s", line);
        strip_newline(copy);
        tab = strchr(copy, '\t');
        if (tab != NULL)
            *tab = '\0';
        if (strcmp(copy, name) == 0) {
            removed++;
            continue;
        }
        if (used + strlen(line) + 1 < out_cap) {
            memcpy(out + used, line, strlen(line));
            used += strlen(line);
        }
    }
    fclose(in);
    fp = fopen(path, "w");
    if (fp == NULL) {
        free(out);
        return -1;
    }
    fwrite(out, 1, used, fp);
    free(out);
    fclose(fp);
    return removed > 0 ? 0 : -1;
}

int prime_contacts_count(const char *root)
{
    char dir[400];
    char path[480];
    char line[512];
    FILE *fp;
    int count = 0;

    app_dir(root, "contacts", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/contacts.tsv", dir);
    fp = fopen(path, "r");
    if (fp == NULL)
        return 0;
    while (fgets(line, sizeof line, fp) != NULL)
        if (strchr(line, '\t') != NULL)
            count++;
    fclose(fp);
    return count;
}

int prime_contacts_json(const char *root, const char *query, char *out, size_t cap)
{
    char dir[400];
    char path[480];
    char line[512];
    char q[80] = "";
    FILE *fp;
    size_t used = 0;
    int count = 0;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    if (query != NULL) {
        size_t i;

        snprintf(q, sizeof q, "%s", query);
        for (i = 0; q[i] != '\0'; i++)
            q[i] = (char)tolower((unsigned char)q[i]);
    }
    app_dir(root, "contacts", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/contacts.tsv", dir);
    snprintf(out, cap, "{\"ok\":true,\"contacts\":[");
    used = strlen(out);

    fp = fopen(path, "r");
    if (fp != NULL) {
        while (fgets(line, sizeof line, fp) != NULL) {
            char *tab;
            char name[256];
            char phone[128];
            int n;

            strip_newline(line);
            tab = strchr(line, '\t');
            if (tab == NULL)
                continue;
            *tab = '\0';
            clean_field(line, name, sizeof name);
            clean_field(tab + 1, phone, sizeof phone);
            if (q[0] != '\0') {
                char lower[400];
                size_t i;

                snprintf(lower, sizeof lower, "%s %s", name, phone);
                for (i = 0; lower[i] != '\0'; i++)
                    lower[i] = (char)tolower((unsigned char)lower[i]);
                if (strstr(lower, q) == NULL)
                    continue;
            }
            n = snprintf(out + used, cap - used, "%s{\"name\":", count > 0 ? "," : "");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, name);
            n = snprintf(out + used, cap - used, ",\"phone\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, phone);
            n = snprintf(out + used, cap - used, "}");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            count++;
        }
        fclose(fp);
    }
    snprintf(out + used, cap - used, "],\"count\":%d}", count);
    return 0;
}

/* ---------------- Messaging ---------------- */

static int thread_id_ok(const char *thread)
{
    const char *p;

    if (thread == NULL || *thread == '\0' || strlen(thread) > 48)
        return 0;
    for (p = thread; *p != '\0'; p++) {
        if (!isalnum((unsigned char)*p) && *p != '-' && *p != '_')
            return 0;
    }
    return 1;
}

int prime_messages_send(const char *root, const char *thread, int mine, const char *text)
{
    char dir[400];
    char path[480];
    char time_text[16];
    char clean_text[PRIME_APPS_FIELD];
    char line[PRIME_APPS_FIELD + 128];

    if (!thread_id_ok(thread) || text == NULL || *text == '\0') {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "messages", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/%s.log", dir, thread);
    now_hhmm(time_text, sizeof time_text);
    clean_field(text, clean_text, sizeof clean_text);
    snprintf(line, sizeof line, "%d\t%s\t%s", mine ? 1 : 0, time_text, clean_text);
    return append_line(path, line);
}

int prime_threads_json(const char *root, char *out, size_t cap)
{
    char dir[400];
    DIR *d;
    struct dirent *entry;
    size_t used = 0;
    int count = 0;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "messages", dir, sizeof dir);
    snprintf(out, cap, "{\"ok\":true,\"threads\":[");
    used = strlen(out);

    d = opendir(dir);
    if (d != NULL) {
        while ((entry = readdir(d)) != NULL && count < 32) {
            char path[600];
            char id[64];
            char line[PRIME_APPS_FIELD + 128];
            char last[PRIME_APPS_FIELD];
            char *dot;
            FILE *fp;
            int messages = 0;
            int n;

            if (strlen(entry->d_name) < 5 || strcmp(entry->d_name + strlen(entry->d_name) - 4, ".log") != 0)
                continue;
            snprintf(id, sizeof id, "%s", entry->d_name);
            dot = strrchr(id, '.');
            *dot = '\0';
            snprintf(path, sizeof path, "%s/%s", dir, entry->d_name);
            last[0] = '\0';
            fp = fopen(path, "r");
            if (fp != NULL) {
                while (fgets(line, sizeof line, fp) != NULL) {
                    char *fields[3];

                    strip_newline(line);
                    messages++;
                    if (split_tabs(line, fields, 3) == 3)
                        clean_field(fields[2], last, sizeof last);
                }
                fclose(fp);
            }
            if (messages == 0)
                continue;
            n = snprintf(out + used, cap - used, "%s{\"id\":", count > 0 ? "," : "");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, id);
            n = snprintf(out + used, cap - used, ",\"last\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, last);
            n = snprintf(out + used, cap - used, ",\"count\":%d}", messages);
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

int prime_messages_json(const char *root, const char *thread, char *out, size_t cap)
{
    char dir[400];
    char path[480];
    char line[PRIME_APPS_FIELD + 128];
    FILE *fp;
    size_t used = 0;
    int count = 0;

    if (!thread_id_ok(thread)) {
        errno = EINVAL;
        return -1;
    }
    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "messages", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/%s.log", dir, thread);
    fp = fopen(path, "r");
    if (fp == NULL)
        return -1;
    snprintf(out, cap, "{\"ok\":true,\"thread\":\"%s\",\"messages\":[", thread);
    used = strlen(out);
    while (fgets(line, sizeof line, fp) != NULL) {
        char *fields[3];
        char text[PRIME_APPS_FIELD];
        int n;

        strip_newline(line);
        if (split_tabs(line, fields, 3) != 3)
            continue;
        clean_field(fields[2], text, sizeof text);
        n = snprintf(out + used, cap - used, "%s{\"me\":%s,\"time\":",
                     count > 0 ? "," : "", strcmp(fields[0], "1") == 0 ? "true" : "false");
        if (n < 0 || (size_t)n >= cap - used)
            break;
        used += (size_t)n;
        json_str(out, cap, &used, fields[1]);
        n = snprintf(out + used, cap - used, ",\"text\":");
        if (n < 0 || (size_t)n >= cap - used)
            break;
        used += (size_t)n;
        json_str(out, cap, &used, text);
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

/* ---------------- Mail ---------------- */

static void next_mail_id(const char *root, char *out, size_t cap)
{
    char dir[400];
    char path[480];
    char line[PRIME_APPS_FIELD + 128];
    FILE *fp;
    int count = 0;

    app_dir(root, "mail", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/mail.tsv", dir);
    fp = fopen(path, "r");
    if (fp != NULL) {
        while (fgets(line, sizeof line, fp) != NULL)
            count++;
        fclose(fp);
    }
    snprintf(out, cap, "m%ld-%d", (long)time(NULL), count + 1);
}

int prime_mail_send(const char *root, const char *to, const char *subject,
                    const char *body, char *id_out, size_t id_cap)
{
    char dir[400];
    char path[480];
    char id[64];
    char time_text[16];
    char clean_to[256];
    char clean_subject[256];
    char clean_body[PRIME_APPS_FIELD];
    char line[PRIME_APPS_FIELD + 700];

    if (to == NULL || *to == '\0') {
        errno = EINVAL;
        return -1;
    }
    next_mail_id(root, id, sizeof id);
    app_dir(root, "mail", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/mail.tsv", dir);
    now_hhmm(time_text, sizeof time_text);
    clean_field(to, clean_to, sizeof clean_to);
    clean_field(subject != NULL ? subject : "(no subject)", clean_subject, sizeof clean_subject);
    clean_field(body != NULL ? body : "", clean_body, sizeof clean_body);
    snprintf(line, sizeof line, "%s\t%s\t%s\t%s\t0\t%s", id, clean_to, clean_subject,
             time_text, clean_body);
    if (append_line(path, line) != 0)
        return -1;
    if (id_out != NULL && id_cap > 0)
        snprintf(id_out, id_cap, "%s", id);
    return 0;
}

int prime_mail_mark(const char *root, const char *id, int read)
{
    char dir[400];
    char path[480];
    char line[PRIME_APPS_FIELD + 700];
    char *out;
    size_t out_cap = 262144;
    size_t used = 0;
    FILE *in;
    FILE *fp;
    int changed = 0;

    if (id == NULL) {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "mail", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/mail.tsv", dir);
    in = fopen(path, "r");
    if (in == NULL)
        return -1;
    out = malloc(out_cap);
    if (out == NULL) {
        fclose(in);
        return -1;
    }
    while (fgets(line, sizeof line, in) != NULL) {
        char copy[PRIME_APPS_FIELD + 700];
        char *fields[6];

        snprintf(copy, sizeof copy, "%s", line);
        strip_newline(copy);
        if (split_tabs(copy, fields, 6) == 6 && strcmp(fields[0], id) == 0) {
            snprintf(line, sizeof line, "%s\t%s\t%s\t%s\t%d\t%s\n",
                     fields[0], fields[1], fields[2], fields[3], read ? 1 : 0, fields[5]);
            changed++;
        }
        if (used + strlen(line) + 1 < out_cap) {
            memcpy(out + used, line, strlen(line));
            used += strlen(line);
        }
    }
    fclose(in);
    fp = fopen(path, "w");
    if (fp == NULL) {
        free(out);
        return -1;
    }
    fwrite(out, 1, used, fp);
    free(out);
    fclose(fp);
    return changed > 0 ? 0 : -1;
}

int prime_mail_json(const char *root, const char *query, char *out, size_t cap)
{
    char dir[400];
    char path[480];
    char line[PRIME_APPS_FIELD + 700];
    char q[80] = "";
    FILE *fp;
    size_t used = 0;
    int count = 0;
    int unread = 0;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    if (query != NULL) {
        size_t i;

        snprintf(q, sizeof q, "%s", query);
        for (i = 0; q[i] != '\0'; i++)
            q[i] = (char)tolower((unsigned char)q[i]);
    }
    app_dir(root, "mail", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/mail.tsv", dir);
    snprintf(out, cap, "{\"ok\":true,\"mail\":[");
    used = strlen(out);

    fp = fopen(path, "r");
    if (fp != NULL) {
        while (fgets(line, sizeof line, fp) != NULL) {
            char *fields[6];
            char lower[1600];
            int is_read;
            size_t i;
            int n;

            strip_newline(line);
            if (split_tabs(line, fields, 6) != 6)
                continue;
            is_read = strcmp(fields[4], "1") == 0;
            if (!is_read)
                unread++;
            if (q[0] != '\0') {
                snprintf(lower, sizeof lower, "%s %s %s", fields[1], fields[2], fields[5]);
                for (i = 0; lower[i] != '\0'; i++)
                    lower[i] = (char)tolower((unsigned char)lower[i]);
                if (strstr(lower, q) == NULL)
                    continue;
            }
            n = snprintf(out + used, cap - used, "%s{\"id\":", count > 0 ? "," : "");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[0]);
            n = snprintf(out + used, cap - used, ",\"from\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[1]);
            n = snprintf(out + used, cap - used, ",\"subject\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[2]);
            n = snprintf(out + used, cap - used, ",\"time\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[3]);
            n = snprintf(out + used, cap - used, ",\"read\":%s,\"body\":",
                         is_read ? "true" : "false");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[5]);
            n = snprintf(out + used, cap - used, "}");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            count++;
        }
        fclose(fp);
    }
    snprintf(out + used, cap - used, "],\"count\":%d,\"unread\":%d}", count, unread);
    return 0;
}

int prime_mail_unread(const char *root)
{
    char dir[400];
    char path[480];
    char line[PRIME_APPS_FIELD + 700];
    FILE *fp;
    int unread = 0;

    app_dir(root, "mail", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/mail.tsv", dir);
    fp = fopen(path, "r");
    if (fp == NULL)
        return 0;
    while (fgets(line, sizeof line, fp) != NULL) {
        char *fields[6];

        strip_newline(line);
        if (split_tabs(line, fields, 6) == 6 && strcmp(fields[4], "1") != 0)
            unread++;
    }
    fclose(fp);
    return unread;
}

/* ---------------- Weather ---------------- */

int prime_weather_set(const char *root, const char *json)
{
    char dir[400];
    char path[480];
    char clean[2048];
    size_t i;
    FILE *fp;

    if (json == NULL) {
        errno = EINVAL;
        return -1;
    }
    for (i = 0; json[i] != '\0' && i + 1 < sizeof clean; i++)
        clean[i] = (json[i] == '\n' || json[i] == '\r' || json[i] == '\t') ? ' ' : json[i];
    clean[i] = '\0';
    app_dir(root, "weather", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/cache.json", dir);
    fp = fopen(path, "w");
    if (fp == NULL)
        return -1;
    fputs(clean, fp);
    fputc('\n', fp);
    return fclose(fp) == 0 ? 0 : -1;
}

int prime_weather_json(const char *root, char *out, size_t cap)
{
    char dir[400];
    char path[480];
    FILE *fp;
    size_t used;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "weather", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/cache.json", dir);
    fp = fopen(path, "r");
    if (fp == NULL)
        return -1;
    used = fread(out, 1, cap - 1, fp);
    fclose(fp);
    while (used > 0 && (out[used - 1] == '\n' || out[used - 1] == '\r'))
        used--;
    out[used] = '\0';
    return used > 0 ? 0 : -1;
}

/* ---------------- Web history ---------------- */

int prime_web_history_add(const char *root, const char *url, const char *title, int ok)
{
    char dir[400];
    char path[480];
    char time_text[16];
    char clean_url[256];
    char clean_title[256];
    char line[600];

    if (url == NULL || *url == '\0') {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "web", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/history.tsv", dir);
    now_hhmm(time_text, sizeof time_text);
    clean_field(url, clean_url, sizeof clean_url);
    clean_field(title != NULL ? title : "", clean_title, sizeof clean_title);
    snprintf(line, sizeof line, "%s\t%s\t%s\t%d", clean_url, clean_title, time_text, ok ? 1 : 0);
    return append_line(path, line);
}

int prime_web_history_json(const char *root, char *out, size_t cap)
{
    char dir[400];
    char path[480];
    char line[600];
    FILE *fp;
    size_t used = 0;
    int count = 0;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "web", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/history.tsv", dir);
    snprintf(out, cap, "{\"ok\":true,\"history\":[");
    used = strlen(out);
    fp = fopen(path, "r");
    if (fp != NULL) {
        while (fgets(line, sizeof line, fp) != NULL) {
            char *fields[4];
            int n;

            strip_newline(line);
            if (split_tabs(line, fields, 4) != 4)
                continue;
            if (count >= 16)
                break;
            n = snprintf(out + used, cap - used, "%s{\"url\":", count > 0 ? "," : "");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[0]);
            n = snprintf(out + used, cap - used, ",\"title\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[1]);
            n = snprintf(out + used, cap - used, ",\"time\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[2]);
            n = snprintf(out + used, cap - used, ",\"ok\":%s}",
                         strcmp(fields[3], "1") == 0 ? "true" : "false");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            count++;
        }
        fclose(fp);
    }
    snprintf(out + used, cap - used, "],\"count\":%d}", count);
    return 0;
}

/* ---------------- Shared record helpers ---------------- */

/* Escape one field so it fits on one TSV line: backslash, tab and new line. */
static void escape_field(const char *in, char *out, size_t cap)
{
    size_t used = 0;

    if (cap == 0)
        return;
    for (; in != NULL && *in != '\0' && used + 2 < cap; in++) {
        char c = *in;

        if (c == '\\') { out[used++] = '\\'; out[used++] = '\\'; }
        else if (c == '\t') { out[used++] = '\\'; out[used++] = 't'; }
        else if (c == '\n') { out[used++] = '\\'; out[used++] = 'n'; }
        else if (c != '\r') out[used++] = c;
    }
    out[used] = '\0';
}

static void unescape_field(const char *in, char *out, size_t cap)
{
    size_t used = 0;

    if (cap == 0)
        return;
    for (; in != NULL && *in != '\0' && used + 1 < cap; in++) {
        if (*in == '\\' && in[1] != '\0') {
            in++;
            if (*in == 'n') out[used++] = '\n';
            else if (*in == 't') out[used++] = '\t';
            else out[used++] = *in;
        } else {
            out[used++] = *in;
        }
    }
    out[used] = '\0';
}

/* Rewrite path without the record whose first field is key, then append
 * append_line (when not NULL). The write goes through a temp file and rename,
 * so a crash never leaves half a file. Returns 0 on success. */
static int rewrite_records(const char *path, const char *key, int drop_key,
                           const char *append_line)
{
    char tmp[560];
    char line[8192];
    FILE *in;
    FILE *out;

    snprintf(tmp, sizeof tmp, "%s.tmp", path);
    out = fopen(tmp, "w");
    if (out == NULL)
        return -1;
    if (drop_key && key != NULL && *key != '\0') {
        in = fopen(path, "r");
        if (in != NULL) {
            while (fgets(line, sizeof line, in) != NULL) {
                char copy[8192];
                char *tab;

                snprintf(copy, sizeof copy, "%s", line);
                strip_newline(copy);
                tab = strchr(copy, '\t');
                if (tab != NULL)
                    *tab = '\0';
                if (strcmp(copy, key) == 0)
                    continue;
                fputs(line, out);
                if (line[0] != '\0' && line[strlen(line) - 1] != '\n')
                    fputc('\n', out);
            }
            fclose(in);
        }
    }
    if (append_line != NULL && *append_line != '\0') {
        fputs(append_line, out);
        fputc('\n', out);
    }
    if (fclose(out) != 0) {
        remove(tmp);
        return -1;
    }
    if (rename(tmp, path) != 0) {
        remove(tmp);
        return -1;
    }
    return 0;
}

/* ---------------- Notes ---------------- */

#define NOTE_FIELD 3000

static int note_id_ok(const char *id)
{
    const char *p;

    if (id == NULL || *id == '\0' || strlen(id) > 48)
        return 0;
    for (p = id; *p != '\0'; p++) {
        if (!isalnum((unsigned char)*p) && *p != '-' && *p != '_')
            return 0;
    }
    return 1;
}

int prime_notes_save(const char *root, const char *id, const char *title,
                     const char *body, char *id_out, size_t id_cap)
{
    char dir[400];
    char path[480];
    char new_id[64];
    char time_text[16];
    char clean_title[200];
    char clean_body[NOTE_FIELD];
    char line[NOTE_FIELD * 2 + 300];

    app_dir(root, "notes", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/notes.tsv", dir);
    if (id != NULL && note_id_ok(id)) {
        snprintf(new_id, sizeof new_id, "%s", id);
    } else {
        snprintf(new_id, sizeof new_id, "n%ld-%ld", (long)time(NULL), (long)getpid());
    }
    now_hhmm(time_text, sizeof time_text);
    clean_field(title != NULL ? title : "", clean_title, sizeof clean_title);
    escape_field(body, clean_body, sizeof clean_body);
    snprintf(line, sizeof line, "%s\t%s\t%s\t%s", new_id, clean_title, clean_body, time_text);
    if (rewrite_records(path, new_id, 1, line) != 0)
        return -1;
    if (id_out != NULL && id_cap > 0)
        snprintf(id_out, id_cap, "%s", new_id);
    return 0;
}

int prime_notes_delete(const char *root, const char *id)
{
    char dir[400];
    char path[480];

    if (!note_id_ok(id)) {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "notes", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/notes.tsv", dir);
    return rewrite_records(path, id, 1, NULL);
}

int prime_notes_json(const char *root, const char *query, char *out, size_t cap)
{
    char dir[400];
    char path[480];
    char line[8192];
    char q[80] = "";
    FILE *fp;
    size_t used = 0;
    int count = 0;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    if (query != NULL) {
        size_t i;

        snprintf(q, sizeof q, "%s", query);
        for (i = 0; q[i] != '\0'; i++)
            q[i] = (char)tolower((unsigned char)q[i]);
    }
    app_dir(root, "notes", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/notes.tsv", dir);
    snprintf(out, cap, "{\"ok\":true,\"notes\":[");
    used = strlen(out);
    fp = fopen(path, "r");
    if (fp != NULL) {
        while (fgets(line, sizeof line, fp) != NULL) {
            char *fields[4];
            char title[400];
            char body[NOTE_FIELD * 2];
            char lower[NOTE_FIELD + 500];
            size_t i;
            int n;

            strip_newline(line);
            if (split_tabs(line, fields, 4) != 4)
                continue;
            unescape_field(fields[1], title, sizeof title);
            unescape_field(fields[2], body, sizeof body);
            if (q[0] != '\0') {
                snprintf(lower, sizeof lower, "%s %s", title, body);
                for (i = 0; lower[i] != '\0'; i++)
                    lower[i] = (char)tolower((unsigned char)lower[i]);
                if (strstr(lower, q) == NULL)
                    continue;
            }
            n = snprintf(out + used, cap - used, "%s{\"id\":", count > 0 ? "," : "");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[0]);
            n = snprintf(out + used, cap - used, ",\"title\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, title);
            n = snprintf(out + used, cap - used, ",\"body\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, body);
            n = snprintf(out + used, cap - used, ",\"time\":");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[3]);
            n = snprintf(out + used, cap - used, "}");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            count++;
        }
        fclose(fp);
    }
    snprintf(out + used, cap - used, "],\"count\":%d}", count);
    return 0;
}

/* ---------------- Saved map places ---------------- */

int prime_maps_place_save(const char *root, const char *name, double lat, double lon)
{
    char dir[400];
    char path[480];
    char clean_name[120];
    char line[300];

    if (name == NULL || *name == '\0') {
        errno = EINVAL;
        return -1;
    }
    clean_field(name, clean_name, sizeof clean_name);
    if (lat < -85.0) lat = -85.0;
    if (lat > 85.0) lat = 85.0;
    app_dir(root, "maps", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/places.tsv", dir);
    snprintf(line, sizeof line, "%s\t%.6f\t%.6f", clean_name, lat, lon);
    return rewrite_records(path, clean_name, 1, line);
}

int prime_maps_place_remove(const char *root, const char *name)
{
    char dir[400];
    char path[480];

    if (name == NULL || *name == '\0') {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "maps", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/places.tsv", dir);
    return rewrite_records(path, name, 1, NULL);
}

int prime_maps_places_json(const char *root, char *out, size_t cap)
{
    char dir[400];
    char path[480];
    char line[512];
    FILE *fp;
    size_t used = 0;
    int count = 0;

    if (out == NULL || cap == 0) {
        errno = EINVAL;
        return -1;
    }
    app_dir(root, "maps", dir, sizeof dir);
    snprintf(path, sizeof path, "%s/places.tsv", dir);
    snprintf(out, cap, "{\"ok\":true,\"places\":[");
    used = strlen(out);
    fp = fopen(path, "r");
    if (fp != NULL) {
        while (fgets(line, sizeof line, fp) != NULL) {
            char *fields[3];
            int n;

            strip_newline(line);
            if (split_tabs(line, fields, 3) != 3)
                continue;
            n = snprintf(out + used, cap - used, "%s{\"name\":", count > 0 ? "," : "");
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            json_str(out, cap, &used, fields[0]);
            n = snprintf(out + used, cap - used, ",\"lat\":%s,\"lon\":%s}",
                         fields[1], fields[2]);
            if (n < 0 || (size_t)n >= cap - used)
                break;
            used += (size_t)n;
            count++;
        }
        fclose(fp);
    }
    snprintf(out + used, cap - used, "],\"count\":%d}", count);
    return 0;
}
