/* Prime OS - prime-drivers: report the state of OS drivers and file systems.
 *
 * Reads /etc/prime/drivers.conf (DRIVER kind name required description)
 * and checks each one against /sys/module, /proc/filesystems and
 * /sys/class. `prime-drivers check` exits 1 when a required driver is
 * missing, so the boot scripts and tests can catch a bad kernel config.
 */
#define _POSIX_C_SOURCE 200809L

#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define MAX_DRIVERS 128

struct driver {
    char kind[16];
    char name[64];
    int required;
    char desc[160];
    int present;
};

static struct driver drivers[MAX_DRIVERS];
static int driver_count = 0;

static int path_exists(const char *path)
{
    struct stat st;

    return stat(path, &st) == 0;
}

static int file_has_word(const char *path, const char *word)
{
    char line[256];
    FILE *fp = fopen(path, "r");

    if (fp == NULL)
        return 0;
    while (fgets(line, sizeof line, fp) != NULL) {
        char *p = line;

        while (*p == ' ' || *p == '\t')
            p++;
        if (strncmp(p, word, strlen(word)) == 0 &&
            (p[strlen(word)] == '\0' || p[strlen(word)] == '\n' ||
             p[strlen(word)] == ' ' || p[strlen(word)] == '\t')) {
            fclose(fp);
            return 1;
        }
    }
    fclose(fp);
    return 0;
}

static int load_config(const char *path)
{
    char line[512];
    FILE *fp = fopen(path, "r");

    if (fp == NULL)
        return -1;
    driver_count = 0;
    while (fgets(line, sizeof line, fp) != NULL && driver_count < MAX_DRIVERS) {
        struct driver *d = &drivers[driver_count];
        char keyword[32];
        char kind[16];
        char name[64];
        char required[16];
        char desc[160];

        if (line[0] == '#' || line[0] == '\n' || line[0] == '\r')
            continue;
        if (sscanf(line, "%31s %15s %63s %15s %159[^\n]", keyword, kind, name,
                   required, desc) < 4)
            continue;
        if (strcmp(keyword, "DRIVER") != 0)
            continue;
        memset(d, 0, sizeof *d);
        snprintf(d->kind, sizeof d->kind, "%s", kind);
        snprintf(d->name, sizeof d->name, "%s", name);
        d->required = strcmp(required, "required") == 0;
        snprintf(d->desc, sizeof d->desc, "%s", desc);
        driver_count++;
    }
    fclose(fp);
    return 0;
}

static void check_one(struct driver *d, const char *module_dir, const char *fs_file,
                      const char *class_dir)
{
    char path[512];

    d->present = 0;
    if (strcmp(d->kind, "fs") == 0) {
        if (file_has_word(fs_file, d->name))
            d->present = 1;
        snprintf(path, sizeof path, "%s/%s", module_dir, d->name);
        if (path_exists(path))
            d->present = 1;
    } else if (strcmp(d->kind, "class") == 0) {
        snprintf(path, sizeof path, "%s/%s", class_dir, d->name);
        if (path_exists(path))
            d->present = 1;
    } else {
        snprintf(path, sizeof path, "%s/%s", module_dir, d->name);
        if (path_exists(path))
            d->present = 1;
    }
}

static int count_loaded_modules(const char *modules_file)
{
    char line[256];
    FILE *fp = fopen(modules_file, "r");
    int count = 0;

    if (fp == NULL)
        return 0;
    while (fgets(line, sizeof line, fp) != NULL)
        count++;
    fclose(fp);
    return count;
}

static void usage(void)
{
    fprintf(stderr,
            "Usage: prime-drivers [-c CONF] [-m MODULE_DIR] [-f FILESYSTEMS]\n"
            "                     [-k CLASS_DIR] [-p MODULES] <list|check|modules>\n"
            "  list      drivers and file systems as JSON\n"
            "  check     exit 1 when a required driver is missing\n"
            "  modules   loaded kernel modules\n");
}

int main(int argc, char **argv)
{
    const char *conf = "/etc/prime/drivers.conf";
    const char *module_dir = "/sys/module";
    const char *fs_file = "/proc/filesystems";
    const char *class_dir = "/sys/class";
    const char *modules_file = "/proc/modules";
    const char *cmd = NULL;
    int opt;
    int missing_required = 0;
    int i;

    while ((opt = getopt(argc, argv, "c:m:f:k:p:h")) != -1) {
        switch (opt) {
        case 'c': conf = optarg; break;
        case 'm': module_dir = optarg; break;
        case 'f': fs_file = optarg; break;
        case 'k': class_dir = optarg; break;
        case 'p': modules_file = optarg; break;
        default:
            usage();
            return opt == 'h' ? 0 : 2;
        }
    }
    if (optind >= argc) {
        usage();
        return 2;
    }
    cmd = argv[optind];

    if (load_config(conf) != 0) {
        if (strcmp(cmd, "list") == 0) {
            printf("{\"ok\":false,\"error\":\"cannot read %s\"}\n", conf);
            return 1;
        }
        if (strcmp(cmd, "check") == 0) {
            fprintf(stderr, "prime-drivers: cannot read %s: %s\n", conf, strerror(errno));
            return 1;
        }
    }
    for (i = 0; i < driver_count; i++) {
        check_one(&drivers[i], module_dir, fs_file, class_dir);
        if (drivers[i].required && !drivers[i].present)
            missing_required++;
    }

    if (strcmp(cmd, "list") == 0) {
        printf("{\"ok\":true,\"loaded_modules\":%d,\"missing_required\":%d,\"drivers\":[",
               count_loaded_modules(modules_file), missing_required);
        for (i = 0; i < driver_count; i++) {
            printf("%s{\"kind\":\"%s\",\"name\":\"%s\",\"required\":%s,\"present\":%s,\"desc\":\"%s\"}",
                   i > 0 ? "," : "", drivers[i].kind, drivers[i].name,
                   drivers[i].required ? "true" : "false",
                   drivers[i].present ? "true" : "false", drivers[i].desc);
        }
        printf("]}\n");
        return 0;
    }

    if (strcmp(cmd, "check") == 0) {
        int required = 0;
        int present = 0;

        for (i = 0; i < driver_count; i++) {
            if (!drivers[i].required)
                continue;
            required++;
            if (drivers[i].present)
                present++;
            printf("%s %-8s %-16s %s\n", drivers[i].present ? "OK" : "MISSING",
                   drivers[i].kind, drivers[i].name, drivers[i].desc);
        }
        printf("%d of %d required drivers present\n", present, required);
        if (missing_required == 0) {
            printf("All required drivers are present.\n");
            return 0;
        }
        printf("%d required driver(s) missing\n", missing_required);
        return 1;
    }

    if (strcmp(cmd, "modules") == 0) {
        char line[256];
        FILE *fp = fopen(modules_file, "r");
        int count = 0;

        if (fp == NULL) {
            fprintf(stderr, "prime-drivers: cannot read %s: %s\n", modules_file,
                    strerror(errno));
            return 1;
        }
        while (fgets(line, sizeof line, fp) != NULL) {
            char name[128];

            if (sscanf(line, "%127s", name) == 1) {
                printf("%s\n", name);
                count++;
            }
        }
        fclose(fp);
        if (count == 0)
            printf("No loadable modules loaded (drivers are built into the kernel).\n");
        return 0;
    }

    usage();
    return 2;
}
