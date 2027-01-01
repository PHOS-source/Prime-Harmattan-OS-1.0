/* Prime OS - primed: platform state daemon.
 *
 * Owns /run/prime/primed.sock. Tools and the shell ask it for system state,
 * recent events and firewall mode changes. Protocol: one request line in,
 * one JSON line out.
 */
#define _GNU_SOURCE

#include "prime/common.h"
#include "prime/config.h"
#include "prime/ipc.h"
#include "prime/sysinfo.h"
#include "prime/net.h"
#include "prime/apps.h"
#include "prime/tts.h"
#include "prime/fs.h"

#include <arpa/inet.h>
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <poll.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#define EVENT_MAX 32
#define EVENT_TEXT 200

struct prime_event {
    long long at_ms;
    char text[EVENT_TEXT];
};

static volatile sig_atomic_t stop_requested = 0;
static volatile sig_atomic_t reload_requested = 0;

static struct prime_event events[EVENT_MAX];
static unsigned int event_count = 0;
static unsigned int event_next = 0;

static struct prime_config *platform_cfg = NULL;
static struct prime_config *firewall_cfg = NULL;
static char apps_root[512] = PRIME_APPS_ROOT;
static char voices_dir[512] = PRIME_VOICE_DIR;

/* When capture_out is set, send_reply copies the JSON there instead of
 * writing to a client. The loopback HTTP bridge uses this to answer QML. */
static char *capture_out = NULL;
static size_t capture_cap = 0;
static size_t capture_len = 0;

static void handle_request(int fd, char *request);

static long long started_ms = 0;
static int http_listen_fd = -1;
static int http_port = 47731;
static char run_dir[512] = PRIME_RUN_DIR;
static char socket_path[512] = PRIME_SOCK_PATH;
static char platform_path[512] = PRIME_CONF_PATH;
static char firewall_path[512] = "/etc/prime-firewall/prime-firewall.conf";

static void on_signal(int sig)
{
    if (sig == SIGHUP)
        reload_requested = 1;
    else
        stop_requested = 1;
}

static void dir_of(const char *path, char *out, size_t cap)
{
    const char *slash = strrchr(path, '/');

    if (slash == NULL || slash == path) {
        snprintf(out, cap, "/");
        return;
    }
    snprintf(out, cap, "%.*s", (int)(slash - path), path);
}

static void push_event(const char *text)
{
    struct prime_event *slot = &events[event_next];

    slot->at_ms = prime_now_ms();
    snprintf(slot->text, sizeof slot->text, "%s", text);
    event_next = (event_next + 1) % EVENT_MAX;
    if (event_count < EVENT_MAX)
        event_count++;
}

/* Append formatted text to a JSON buffer without overflowing it. */
static void jadd(char *buf, size_t cap, size_t *used, const char *fmt, ...)
{
    va_list ap;
    int written;

    if (*used + 1 >= cap)
        return;
    va_start(ap, fmt);
    written = vsnprintf(buf + *used, cap - *used, fmt, ap);
    va_end(ap);
    if (written < 0)
        return;
    if ((size_t)written >= cap - *used)
        *used = cap - 1;
    else
        *used += (size_t)written;
}

static size_t status_json(char *buf, size_t cap)
{
    struct prime_sysinfo info;
    char hostname[128] = "prime-os";
    char hostname_json[800];
    char shell_json[800];
    char power_json[256];
    const char *mode;
    unsigned long long uptime_s;
    size_t used = 0;
    int percent = 0;
    int charging = 0;

    memset(&info, 0, sizeof info);
    prime_sysinfo_read(&info);
    prime_hostname(hostname, sizeof hostname);
    prime_json_escape(hostname, hostname_json, sizeof hostname_json);
    prime_json_escape(prime_config_get_def(platform_cfg, "PRIME_SHELL_CMD",
                                           "/usr/bin/prime-shell"),
                      shell_json, sizeof shell_json);
    prime_json_escape(prime_config_get_def(platform_cfg, "PRIME_POWER_SAVE",
                                           "balanced"),
                      power_json, sizeof power_json);
    mode = prime_config_get_def(firewall_cfg, "PRIME_FW_MODE", "strict");
    uptime_s = (unsigned long long)((prime_now_ms() - started_ms) / 1000);

    jadd(buf, cap, &used,
         "{\"ok\":true,\"service\":\"primed\",\"version\":\"%s\",\"pid\":%ld,"
         "\"hostname\":\"%s\",\"uptime_s\":%llu,\"load1\":%.2f,\"cpu_count\":%u,"
         "\"firewall\":{\"mode\":\"%s\",\"dns\":\"127.0.0.1\"},"
         "\"platform\":{\"shell\":\"%s\",\"power\":\"%s\"}",
         PRIME_VERSION, (long)getpid(), hostname_json, uptime_s,
         info.load1, info.cpu_count, mode, shell_json, power_json);

    if (prime_battery_status(&percent, &charging) == 0) {
        jadd(buf, cap, &used,
             ",\"battery\":{\"percent\":%d,\"charging\":%s}",
             percent, charging ? "true" : "false");
    } else {
        jadd(buf, cap, &used, ",\"battery\":null");
    }
    jadd(buf, cap, &used, "}\n");
    return used;
}

static size_t sysinfo_json(char *buf, size_t cap)
{
    struct prime_sysinfo info;
    unsigned long long rx = 0;
    unsigned long long tx = 0;
    size_t used = 0;

    memset(&info, 0, sizeof info);
    prime_sysinfo_read(&info);
    prime_net_counters(NULL, &rx, &tx);

    jadd(buf, cap, &used,
         "{\"ok\":true,\"load\":[%.2f,%.2f,%.2f],\"uptime_s\":%lu,"
         "\"memory_kb\":{\"total\":%llu,\"available\":%llu},"
         "\"swap_kb\":{\"total\":%llu,\"free\":%llu},"
         "\"cpu_count\":%u,\"net\":{\"rx_bytes\":%llu,\"tx_bytes\":%llu}}\n",
         info.load1, info.load5, info.load15, info.uptime_s,
         info.mem_total_kb, info.mem_avail_kb,
         info.swap_total_kb, info.swap_free_kb,
         info.cpu_count, rx, tx);
    return used;
}

static size_t events_json(char *buf, size_t cap)
{
    size_t used = 0;
    unsigned int i;

    jadd(buf, cap, &used, "{\"ok\":true,\"events\":[");
    for (i = 0; i < event_count; i++) {
        unsigned int index = (event_next + EVENT_MAX - event_count + i) % EVENT_MAX;
        char text_json[EVENT_TEXT * 6 + 8];

        prime_json_escape(events[index].text, text_json, sizeof text_json);
        jadd(buf, cap, &used, "%s{\"at_ms\":%lld,\"text\":\"%s\"}",
             i == 0 ? "" : ",", events[index].at_ms, text_json);
    }
    jadd(buf, cap, &used, "]}\n");
    return used;
}

static int valid_mode(const char *mode)
{
    return strcmp(mode, "strict") == 0 || strcmp(mode, "balanced") == 0 ||
           strcmp(mode, "audit") == 0 || strcmp(mode, "panic") == 0;
}

/* Run `prime-firewall mode <mode>` and wait for it. */
static int set_firewall_mode(const char *mode)
{
    const char *candidates[] = { "/usr/bin/prime-firewall",
                                 "/usr/local/bin/prime-firewall", NULL };
    pid_t pid;
    int status = 0;
    int i;

    pid = fork();
    if (pid < 0)
        return -1;

    if (pid == 0) {
        for (i = 0; candidates[i] != NULL; i++)
            execl(candidates[i], "prime-firewall", "mode", mode, (char *)NULL);
        _exit(127);
    }

    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR)
            return -1;
    }
    if (!WIFEXITED(status) || WEXITSTATUS(status) != 0)
        return -1;
    return 0;
}

static void reload_configs(void)
{
    prime_config_free(platform_cfg);
    prime_config_free(firewall_cfg);
    platform_cfg = prime_config_load(platform_path);
    firewall_cfg = prime_config_load(firewall_path);
    prime_info("config reloaded (%s, %s)", platform_path, firewall_path);
}

static void send_reply(int fd, const char *json)
{
    char line[16500];
    size_t len = strlen(json);

    if (capture_out != NULL) {
        size_t n = len;

        while (n > 0 && json[n - 1] == '\n')
            n--;
        if (n >= capture_cap)
            n = capture_cap - 1;
        memcpy(capture_out, json, n);
        capture_out[n] = '\0';
        capture_len = n;
        return;
    }
    if (len + 2 > sizeof line)
        len = sizeof line - 2;
    memcpy(line, json, len);
    line[len] = '\n';
    line[len + 1] = '\0';
    prime_ipc_send_all(fd, line, len + 1);
}

/* Take the next word from *cursor and advance past the spaces. */
static char *next_word(char **cursor)
{
    char *start = *cursor;
    char *end;

    while (*start == ' ' || *start == '\t')
        start++;
    end = start;
    while (*end != '\0' && *end != ' ' && *end != '\t')
        end++;
    if (*end != '\0') {
        *end = '\0';
        end++;
    }
    *cursor = end;
    return start;
}

/* Split args on '|' in place. Leading and trailing spaces are trimmed.
 * Use this for text with spaces, for example: mail send bob|Hi|Hello there */
static int split_bars(char *args, char *fields[], int max_fields)
{
    int count = 0;
    char *p = args;

    while (count < max_fields - 1) {
        char *bar = strchr(p, '|');

        if (bar == NULL)
            break;
        *bar = '\0';
        fields[count++] = prime_trim(p);
        p = bar + 1;
    }
    fields[count++] = prime_trim(p);
    return count;
}

/* ---------------- Android runtime control ---------------- */

static int run_capture(char *const argv[], char *out, size_t cap)
{
    int fds[2];
    pid_t pid;
    size_t used = 0;
    int status = 0;

    if (out == NULL || cap == 0)
        return -1;
    out[0] = '\0';
    if (pipe(fds) != 0)
        return -1;
    pid = fork();
    if (pid < 0) {
        close(fds[0]);
        close(fds[1]);
        return -1;
    }
    if (pid == 0) {
        close(fds[0]);
        dup2(fds[1], STDOUT_FILENO);
        dup2(fds[1], STDERR_FILENO);
        close(fds[1]);
        execv(argv[0], argv);
        _exit(127);
    }
    close(fds[1]);
    for (;;) {
        ssize_t got;

        if (used + 1 >= cap) {
            char sink[256];
            got = read(fds[0], sink, sizeof sink);
        } else {
            got = read(fds[0], out + used, cap - used - 1);
            if (got > 0)
                used += (size_t)got;
        }
        if (got < 0) {
            if (errno == EINTR)
                continue;
            break;
        }
        if (got == 0)
            break;
    }
    out[used] = '\0';
    close(fds[0]);
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR)
            return -1;
    }
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

static int valid_package(const char *pkg)
{
    size_t len, i;
    int dots = 0;

    if (pkg == NULL)
        return 0;
    len = strlen(pkg);
    if (len < 3 || len > 120 || pkg[0] == '.' || pkg[len - 1] == '.')
        return 0;
    for (i = 0; i < len; i++) {
        unsigned char c = (unsigned char)pkg[i];

        if (c == '.') {
            if (i > 0 && pkg[i - 1] == '.')
                return 0;
            dots++;
        } else if (!isalnum(c) && c != '_') {
            return 0;
        }
    }
    return dots >= 1;
}

static int valid_apk_arg(const char *path)
{
    size_t len, i;

    if (path == NULL)
        return 0;
    len = strlen(path);
    if (len < 5 || len > 400 || strstr(path, "..") != NULL)
        return 0;
    if (strcmp(path + len - 4, ".apk") != 0 &&
        !(len >= 6 && (strcmp(path + len - 5, ".xapk") == 0 || strcmp(path + len - 5, ".apks") == 0)))
        return 0;
    for (i = 0; i < len; i++) {
        unsigned char c = (unsigned char)path[i];

        if (c < 0x20 || c == 0x7f)
            return 0;
    }
    return 1;
}

static int valid_audio_arg(const char *path)
{
    size_t len, i;

    if (path == NULL)
        return 0;
    len = strlen(path);
    if (len < 5 || len > 400 || strstr(path, "..") != NULL)
        return 0;
    if (strcmp(path + len - 4, ".wav") != 0 && strcmp(path + len - 4, ".m4a") != 0 &&
        strcmp(path + len - 4, ".ogg") != 0 && strcmp(path + len - 4, ".mp3") != 0)
        return 0;
    for (i = 0; i < len; i++) {
        unsigned char c = (unsigned char)path[i];

        if (c < 0x20 || c == 0x7f)
            return 0;
    }
    return 1;
}

/* Run prime-voice-listen with an optional audio file. Prints one JSON line. */
static void voice_listen_command(int fd, char *args)
{
    char *arg = prime_trim(args);
    const char *helper_cfg = prime_config_get_def(platform_cfg, "PRIME_VOICE_LISTEN",
                                                  "/usr/bin/prime-voice-listen");
    char helper[512];
    char out[16000];
    char reply[16500];
    char *argv[3];
    int rc;
    size_t i;

    if (*arg != '\0' && !valid_audio_arg(arg)) {
        send_reply(fd, "{\"ok\":false,\"error\":\"voice-listen needs a .wav, .m4a, .ogg or .mp3 path\"}");
        return;
    }
    snprintf(helper, sizeof helper, "%s", helper_cfg);
    argv[0] = helper;
    argv[1] = *arg != '\0' ? arg : NULL;
    argv[2] = NULL;
    rc = run_capture(argv, out, sizeof out);
    if (rc == 127) {
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"voice helper is not installed\",\"helper\":\"%s\"}",
                 helper);
        send_reply(fd, reply);
        return;
    }
    for (i = 0; out[i] != '\0'; i++) {
        if (out[i] == '\n' || out[i] == '\r')
            out[i] = ' ';
    }
    arg = prime_trim(out);
    if (arg[0] == '{') {
        send_reply(fd, arg);
    } else {
        char esc[3000];

        prime_json_escape(arg, esc, sizeof esc);
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"voice helper failed\",\"detail\":\"%s\",\"code\":%d}",
                 esc, rc);
        send_reply(fd, reply);
    }
}

/* Run prime-android-ctl with argv. The helper prints one JSON line. */
static void android_command(int fd, char *args)
{
    char *sub = next_word(&args);
    char *arg = prime_trim(args);
    const char *helper_cfg = prime_config_get_def(platform_cfg, "PRIME_ANDROID_CTL",
                                                  "/usr/bin/prime-android-ctl");
    char helper[512];
    char out[16000];
    char reply[16500];
    char *argv[4];
    int rc;
    int hold;
    size_t i;

    if (strcmp(sub, "status") != 0 && strcmp(sub, "start") != 0 &&
        strcmp(sub, "launch") != 0 && strcmp(sub, "stop") != 0 &&
        strcmp(sub, "install") != 0) {
        send_reply(fd, "{\"ok\":false,\"error\":\"android needs status, start, launch, stop or install\"}");
        return;
    }
    hold = strcmp(sub, "status") != 0 && strcmp(sub, "start") != 0;
    if (hold && *arg == '\0') {
        send_reply(fd, "{\"ok\":false,\"error\":\"android launch, stop and install need an argument\"}");
        return;
    }
    if (strcmp(sub, "start") == 0 && *arg != '\0') {
        send_reply(fd, "{\"ok\":false,\"error\":\"android start takes no argument\"}");
        return;
    }
    if ((strcmp(sub, "launch") == 0 || strcmp(sub, "stop") == 0) && !valid_package(arg)) {
        send_reply(fd, "{\"ok\":false,\"error\":\"package name is not valid\"}");
        return;
    }
    if (strcmp(sub, "install") == 0 && !valid_apk_arg(arg)) {
        send_reply(fd, "{\"ok\":false,\"error\":\"install needs an .apk path\"}");
        return;
    }
    snprintf(helper, sizeof helper, "%s", helper_cfg);
    argv[0] = helper;
    argv[1] = sub;
    argv[2] = (strcmp(sub, "status") == 0 || strcmp(sub, "start") == 0) ? NULL : arg;
    argv[3] = NULL;
    rc = run_capture(argv, out, sizeof out);
    if (rc == 127) {
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"android helper is not installed\",\"helper\":\"%s\"}",
                 helper);
        send_reply(fd, reply);
        return;
    }
    for (i = 0; out[i] != '\0'; i++) {
        if (out[i] == '\n' || out[i] == '\r')
            out[i] = ' ';
    }
    arg = prime_trim(out);
    if (arg[0] == '{') {
        send_reply(fd, arg);
    } else {
        char esc[3000];

        prime_json_escape(arg, esc, sizeof esc);
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"android helper failed\",\"detail\":\"%s\",\"code\":%d}",
                 esc, rc);
        send_reply(fd, reply);
    }
    if (hold) {
        char ev[260];

        snprintf(ev, sizeof ev, "Android %.10s: %.200s", sub, arg);
        push_event(ev);
    }
}

/* Run prime-backup with argv. The helper prints one JSON line. */
static int valid_backup_name(const char *s)
{
    if (*s == '\0' || s[0] == '.') return 0;
    for (; *s != '\0'; s++) {
        if (!((*s >= 'A' && *s <= 'Z') || (*s >= 'a' && *s <= 'z') ||
              (*s >= '0' && *s <= '9') || *s == '.' || *s == '_' || *s == '-'))
            return 0;
    }
    return 1;
}

static int valid_ussd_code(const char *s)
{
    size_t n = 0;
    if (*s == '\0') return 0;
    for (; *s != '\0'; s++, n++) {
        if (!((*s >= '0' && *s <= '9') || *s == '*' || *s == '#' || *s == '+'))
            return 0;
    }
    return n <= 32;
}

static void backup_command(int fd, char *args)
{
    char *sub = next_word(&args);
    char *arg = prime_trim(args);
    const char *helper_cfg = prime_config_get_def(platform_cfg, "PRIME_BACKUP",
                                                  "/usr/bin/prime-backup");
    char helper[512];
    char out[16000];
    char reply[16500];
    char *argv[4];
    int rc;
    size_t i;

    if (strcmp(sub, "list") != 0 && strcmp(sub, "create") != 0 &&
        strcmp(sub, "restore") != 0 && strcmp(sub, "schedule") != 0) {
        send_reply(fd, "{\"ok\":false,\"error\":\"backup needs list, create, restore or schedule\"}");
        return;
    }
    if (strcmp(sub, "restore") == 0 && !valid_backup_name(arg)) {
        send_reply(fd, "{\"ok\":false,\"error\":\"restore needs a backup file name\"}");
        return;
    }
    if (strcmp(sub, "schedule") == 0 && strcmp(arg, "daily") != 0 &&
        strcmp(arg, "weekly") != 0 && strcmp(arg, "monthly") != 0 &&
        strcmp(arg, "off") != 0) {
        send_reply(fd, "{\"ok\":false,\"error\":\"backup schedule needs daily, weekly, monthly or off\"}");
        return;
    }
    if (strcmp(sub, "create") == 0 && *arg != '\0' &&
        strcmp(arg, "encrypted") != 0 && strcmp(arg, "--encrypted") != 0) {
        send_reply(fd, "{\"ok\":false,\"error\":\"backup create takes no argument or encrypted\"}");
        return;
    }
    snprintf(helper, sizeof helper, "%s", helper_cfg);
    out[0] = '\0';
    argv[0] = helper;
    argv[1] = sub;
    argv[2] = *arg != '\0' ? arg : NULL;
    argv[3] = NULL;
    rc = run_capture(argv, out, sizeof out);
    if (rc == 127) {
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"backup helper is not installed\",\"helper\":\"%s\"}",
                 helper);
        send_reply(fd, reply);
        return;
    }
    for (i = 0; out[i] != '\0'; i++) {
        if (out[i] == '\n' || out[i] == '\r')
            out[i] = ' ';
    }
    arg = prime_trim(out);
    if (arg[0] == '{') {
        send_reply(fd, arg);
    } else {
        char esc[3000];

        prime_json_escape(arg, esc, sizeof esc);
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"backup helper failed\",\"detail\":\"%s\",\"code\":%d}",
                 esc, rc);
        send_reply(fd, reply);
    }
}

/* Run prime-modem with argv. The helper prints one JSON line. */
static void modem_command(int fd, char *args)
{
    char *sub = next_word(&args);
    char *arg = prime_trim(args);
    const char *helper_cfg = prime_config_get_def(platform_cfg, "PRIME_MODEM",
                                                  "/usr/bin/prime-modem");
    char helper[512];
    char out[16000];
    char reply[16500];
    char *argv[4];
    int rc;
    size_t i;

    if (strcmp(sub, "status") != 0 && strcmp(sub, "ussd") != 0) {
        send_reply(fd, "{\"ok\":false,\"error\":\"modem needs status or ussd <code>\"}");
        return;
    }
    if (strcmp(sub, "ussd") == 0 && !valid_ussd_code(arg)) {
        send_reply(fd, "{\"ok\":false,\"error\":\"USSD code can only contain digits, * and # (max 32)\"}");
        return;
    }
    if (strcmp(sub, "status") == 0 && *arg != '\0') {
        send_reply(fd, "{\"ok\":false,\"error\":\"modem status takes no argument\"}");
        return;
    }
    snprintf(helper, sizeof helper, "%s", helper_cfg);
    out[0] = '\0';
    argv[0] = helper;
    argv[1] = sub;
    argv[2] = strcmp(sub, "ussd") == 0 ? arg : NULL;
    argv[3] = NULL;
    rc = run_capture(argv, out, sizeof out);
    if (rc == 127) {
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"modem helper is not installed\",\"helper\":\"%s\"}",
                 helper);
        send_reply(fd, reply);
        return;
    }
    for (i = 0; out[i] != '\0'; i++) {
        if (out[i] == '\n' || out[i] == '\r')
            out[i] = ' ';
    }
    arg = prime_trim(out);
    if (arg[0] == '{') {
        send_reply(fd, arg);
    } else {
        char esc[3000];

        prime_json_escape(arg, esc, sizeof esc);
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"modem helper failed\",\"detail\":\"%s\",\"code\":%d}",
                 esc, rc);
        send_reply(fd, reply);
    }
}

/* Run prime-call with argv. The helper talks to oFono on D-Bus and prints one JSON line. */
static int valid_phone_number(const char *s)
{
    size_t i, n = strlen(s);
    if (n == 0 || n > 32) return 0;
    for (i = 0; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        if (!(isdigit(c) || c == '+' || c == '*' || c == '#')) return 0;
    }
    return 1;
}

static int valid_call_path(const char *s)
{
    size_t i, n = strlen(s);
    if (n == 0 || n > 96 || s[0] != '/') return 0;
    for (i = 1; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        if (!(isalnum(c) || c == '/' || c == '_' || c == '-')) return 0;
    }
    return 1;
}

static void call_command(int fd, char *args)
{
    char *sub = next_word(&args);
    char *arg = prime_trim(args);
    const char *helper_cfg = prime_config_get_def(platform_cfg, "PRIME_CALL",
                                                  "/usr/bin/prime-call");
    char helper[512];
    char out[16000];
    char reply[16500];
    char *argv[4];
    int rc;
    size_t i;

    if (strcmp(sub, "status") != 0 && strcmp(sub, "dial") != 0 &&
        strcmp(sub, "answer") != 0 && strcmp(sub, "hangup") != 0 &&
        strcmp(sub, "hangupall") != 0) {
        send_reply(fd, "{\"ok\":false,\"error\":\"call needs status, dial <number>, answer, hangup or hangupall\"}");
        return;
    }
    if (strcmp(sub, "dial") == 0 && !valid_phone_number(arg)) {
        send_reply(fd, "{\"ok\":false,\"error\":\"Phone number can only contain digits, +, * and # (max 32)\"}");
        return;
    }
    if ((strcmp(sub, "answer") == 0 || strcmp(sub, "hangup") == 0) &&
        *arg != '\0' && !valid_call_path(arg)) {
        send_reply(fd, "{\"ok\":false,\"error\":\"Call path is not valid\"}");
        return;
    }
    if ((strcmp(sub, "status") == 0 || strcmp(sub, "hangupall") == 0) && *arg != '\0') {
        send_reply(fd, "{\"ok\":false,\"error\":\"call status takes no argument\"}");
        return;
    }
    snprintf(helper, sizeof helper, "%s", helper_cfg);
    out[0] = '\0';
    argv[0] = helper;
    argv[1] = sub;
    argv[2] = *arg != '\0' ? arg : NULL;
    argv[3] = NULL;
    rc = run_capture(argv, out, sizeof out);
    if (rc == 127) {
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"call helper is not installed\",\"helper\":\"%s\"}",
                 helper);
        send_reply(fd, reply);
        return;
    }
    for (i = 0; out[i] != '\0'; i++) {
        if (out[i] == '\n' || out[i] == '\r')
            out[i] = ' ';
    }
    arg = prime_trim(out);
    if (arg[0] == '{') {
        send_reply(fd, arg);
    } else {
        char esc[3000];

        prime_json_escape(arg, esc, sizeof esc);
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"call helper failed\",\"detail\":\"%s\",\"code\":%d}",
                 esc, rc);
        send_reply(fd, reply);
    }
}

/* Run a real feature helper: nfc, cast, biometric, otg, stores, callrec, navvoice, gallery. */
static int ext_allowed(const char *list, const char *sub)
{
    size_t n = strlen(sub);
    const char *p = list;
    if (n == 0) return 0;
    while (*p) {
        const char *q;
        while (*p == ' ') p++;
        q = p;
        while (*q && *q != ' ') q++;
        if ((size_t)(q - p) == n && strncmp(p, sub, n) == 0) return 1;
        p = q;
    }
    return 0;
}

static int ext_valid_arg(const char *cmd, const char *sub, const char *arg)
{
    size_t n = strlen(arg), i;
    if (strcmp(cmd, "nfc") == 0) {
        if (strcmp(sub, "lockpayment") == 0 || strcmp(sub, "beam") == 0)
            return strcmp(arg, "on") == 0 || strcmp(arg, "off") == 0;
        return n == 0;
    }
    if (strcmp(cmd, "cast") == 0) {
        if (strcmp(sub, "connect") == 0) {
            if (n != 17) return 0;
            for (i = 0; i < n; i++) {
                unsigned char c = (unsigned char)arg[i];
                if ((i % 3) == 2) { if (c != ':') return 0; }
                else if (!isxdigit(c)) return 0;
            }
            return 1;
        }
        return n == 0;
    }
    if (strcmp(cmd, "otg") == 0) {
        if (strcmp(sub, "mount") == 0 || strcmp(sub, "unmount") == 0) {
            if (n < 5 || n > 80 || strncmp(arg, "/dev/", 5) != 0) return 0;
            for (i = 5; i < n; i++) {
                char c = arg[i];
                if (!(isalnum((unsigned char)c) || c == '/' || c == '_' || c == '-' || c == '.')) return 0;
            }
            return 1;
        }
        return n == 0;
    }
    if (strcmp(cmd, "navvoice") == 0) {
        if (strcmp(sub, "speak") == 0) {
            if (n == 0 || n > 300) return 0;
            for (i = 0; i < n; i++) {
                unsigned char c = (unsigned char)arg[i];
                if (c < 32 || c == 127) return 0;
            }
            return 1;
        }
        return n == 0;
    }
    if (strcmp(cmd, "biometric") == 0 || strcmp(cmd, "stores") == 0 ||
        strcmp(cmd, "callrec") == 0 || strcmp(cmd, "gallery") == 0)
        return n == 0;
    return 0;
}

static void ext_command(int fd, const char *cmd, char *args)
{
    struct { const char *name; const char *subs; } specs[] = {
        {"nfc", "status on off scan tags clear lockpayment beam"},
        {"cast", "status scan connect stop"},
        {"biometric", "status enroll-fingerprint verify-fingerprint enroll-face verify-face"},
        {"otg", "status list mount unmount"},
        {"stores", "status install-fdroid install-aurora update"},
        {"callrec", "start stop list"},
        {"navvoice", "status speak"},
        {"gallery", "status scan tags sync"},
    };
    char *sub = next_word(&args);
    char *arg = prime_trim(args);
    const char *subs = NULL;
    const char *helper_cfg;
    char key[64];
    char defpath[128];
    char helper[512];
    char out[16000];
    char reply[16500];
    char *argv[4];
    size_t i, k;
    int rc;

    for (i = 0; i < sizeof specs / sizeof specs[0]; i++) {
        if (strcmp(specs[i].name, cmd) == 0) { subs = specs[i].subs; break; }
    }
    if (subs == NULL) {
        send_reply(fd, "{\"ok\":false,\"error\":\"unknown helper\"}");
        return;
    }
    if (!ext_allowed(subs, sub) || !ext_valid_arg(cmd, sub, arg)) {
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"%s needs a valid subcommand and argument\"}", cmd);
        send_reply(fd, reply);
        return;
    }
    snprintf(key, sizeof key, "PRIME_%s", cmd);
    for (k = 6; key[k] != '\0'; k++) key[k] = (char)toupper((unsigned char)key[k]);
    snprintf(defpath, sizeof defpath, "/usr/bin/prime-%s", cmd);
    helper_cfg = prime_config_get_def(platform_cfg, key, defpath);
    snprintf(helper, sizeof helper, "%s", helper_cfg);
    out[0] = '\0';
    argv[0] = helper;
    argv[1] = sub;
    argv[2] = *arg != '\0' ? arg : NULL;
    argv[3] = NULL;
    rc = run_capture(argv, out, sizeof out);
    if (rc == 127) {
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"feature helper is not installed\",\"helper\":\"%s\"}", helper);
        send_reply(fd, reply);
        return;
    }
    for (i = 0; out[i] != '\0'; i++) {
        if (out[i] == '\n' || out[i] == '\r') out[i] = ' ';
    }
    arg = prime_trim(out);
    if (arg[0] == '{') {
        send_reply(fd, arg);
    } else {
        char esc[3000];
        prime_json_escape(arg, esc, sizeof esc);
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"%s helper failed\",\"detail\":\"%s\",\"code\":%d}", cmd, esc, rc);
        send_reply(fd, reply);
    }
}

/* ---------------- Maps search (OpenStreetMap Nominatim) ---------------- */

static void url_encode(const char *in, char *out, size_t cap)
{
    static const char hex[] = "0123456789ABCDEF";
    size_t used = 0;

    for (; in != NULL && *in != '\0' && used + 4 < cap; in++) {
        unsigned char c = (unsigned char)*in;

        if (isalnum(c) || c == '-' || c == '_' || c == '.' || c == '~') {
            out[used++] = (char)c;
        } else {
            out[used++] = '%';
            out[used++] = hex[c >> 4];
            out[used++] = hex[c & 15];
        }
    }
    out[used] = '\0';
}

static void maps_search_command(int fd, const char *query)
{
    char enc[600];
    char url[768];
    char *body = NULL;
    size_t len = 0;
    char *out;
    const size_t out_cap = 15000;
    size_t used;
    const char *p;
    int count = 0;

    if (query == NULL || *query == '\0') {
        send_reply(fd, "{\"ok\":false,\"error\":\"maps search needs a place name\"}");
        return;
    }
    url_encode(query, enc, sizeof enc);
    snprintf(url, sizeof url,
             "https://nominatim.openstreetmap.org/search?format=json&limit=5&q=%s", enc);
    if (prime_http_get(url, &body, &len, 12000) != 0) {
        int offline = prime_net_last_error_offline();

        send_reply(fd, offline
            ? "{\"ok\":false,\"offline\":true,\"error\":\"device is offline\"}"
            : "{\"ok\":false,\"error\":\"search failed (firewall or network)\"}");
        return;
    }
    out = malloc(out_cap);
    if (out == NULL) {
        free(body);
        send_reply(fd, "{\"ok\":false,\"error\":\"out of memory\"}");
        return;
    }
    snprintf(out, out_cap, "{\"ok\":true,\"provider\":\"OpenStreetMap Nominatim\",\"results\":[");
    used = strlen(out);
    p = body;
    while (count < 5 && (p = strstr(p, "\"lat\":\"")) != NULL) {
        char lat[40] = "";
        char lon[40] = "";
        char type[48] = "place";
        char name[600] = "";
        char name_json[3600];
        const char *q;
        const char *e;
        const char *p2;
        const char *pn;
        const char *scan;
        const char *next;
        size_t n;
        size_t k2 = 0;
        int k;

        q = p + 7;
        e = strchr(q, '"');
        if (e == NULL)
            break;
        n = (size_t)(e - q);
        if (n >= sizeof lat)
            n = sizeof lat - 1;
        memcpy(lat, q, n);
        lat[n] = '\0';

        p2 = strstr(e, "\"lon\":\"");
        if (p2 == NULL || p2 - e > 400) {
            p = e + 1;
            continue;
        }
        q = p2 + 7;
        e = strchr(q, '"');
        if (e == NULL)
            break;
        n = (size_t)(e - q);
        if (n >= sizeof lon)
            n = sizeof lon - 1;
        memcpy(lon, q, n);
        lon[n] = '\0';

        pn = strstr(e, "\"display_name\":\"");
        if (pn == NULL || pn - e > 8000) {
            p = e + 1;
            continue;
        }
        {
            const char *pt = strstr(e, "\"type\":\"");

            if (pt != NULL && pt < pn && pt - e < 500) {
                q = pt + 8;
                e = strchr(q, '"');
                if (e != NULL && e < pn) {
                    n = (size_t)(e - q);
                    if (n >= sizeof type)
                        n = sizeof type - 1;
                    memcpy(type, q, n);
                    type[n] = '\0';
                }
            }
        }
        scan = pn + 16;
        while (*scan != '\0' && *scan != '"') {
            if (*scan == '\\' && scan[1] != '\0') {
                scan++;
                if (*scan == 'n' || *scan == 't') {
                    if (k2 + 1 < sizeof name)
                        name[k2++] = ' ';
                } else if (*scan == 'u') {
                    scan += 4;
                } else {
                    if (k2 + 1 < sizeof name)
                        name[k2++] = *scan;
                }
            } else {
                if (k2 + 1 < sizeof name)
                    name[k2++] = *scan;
            }
            scan++;
        }
        name[k2] = '\0';
        next = (*scan == '"') ? scan + 1 : scan;
        if (prime_json_escape(name, name_json, sizeof name_json) != 0)
            name_json[0] = '\0';
        k = snprintf(out + used, out_cap - used,
                     "%s{\"name\":\"%s\",\"lat\":%s,\"lon\":%s,\"type\":\"%s\"}",
                     count > 0 ? "," : "", name_json, lat, lon, type);
        if (k < 0 || (size_t)k >= out_cap - used)
            break;
        used += (size_t)k;
        count++;
        p = next;
    }
    snprintf(out + used, out_cap - used, "],\"count\":%d}", count);
    free(body);
    send_reply(fd, out);
    free(out);
}

/* ---------------- Notes ---------------- */

/* Turn \n, \t and \\ written on the request line back into bytes. */
static void decode_escapes(const char *in, char *out, size_t cap)
{
    size_t used = 0;

    if (cap == 0)
        return;
    for (; in != NULL && *in != '\0' && used + 1 < cap; in++) {
        if (*in == '\\' && in[1] != '\0') {
            in++;
            if (*in == 'n')
                out[used++] = '\n';
            else if (*in == 't')
                out[used++] = '\t';
            else
                out[used++] = *in;
        } else {
            out[used++] = *in;
        }
    }
    out[used] = '\0';
}

static void notes_command(int fd, char *args)
{
    char *sub = next_word(&args);
    char reply[16384];

    if (strcmp(sub, "list") == 0) {
        if (prime_notes_json(apps_root, prime_trim(args), reply, sizeof reply) == 0)
            send_reply(fd, reply);
        else
            send_reply(fd, "{\"ok\":false,\"error\":\"cannot list notes\"}");
    } else if (strcmp(sub, "save") == 0) {
        char *fields[3];
        char body[1600];
        char id[64] = "";
        int n = split_bars(args, fields, 3);

        decode_escapes(n >= 3 ? fields[2] : "", body, sizeof body);
        if (n >= 2 &&
            prime_notes_save(apps_root, fields[0], fields[1], body,
                             id, sizeof id) == 0) {
            snprintf(reply, sizeof reply, "{\"ok\":true,\"id\":\"%s\"}", id);
            send_reply(fd, reply);
        } else {
            send_reply(fd, "{\"ok\":false,\"error\":\"notes save needs id|title|body\"}");
        }
    } else if (strcmp(sub, "delete") == 0) {
        char *id = prime_trim(next_word(&args));

        if (*id != '\0' && prime_notes_delete(apps_root, id) == 0)
            send_reply(fd, "{\"ok\":true}");
        else
            send_reply(fd, "{\"ok\":false,\"error\":\"note not found\"}");
    } else {
        send_reply(fd, "{\"ok\":false,\"error\":\"notes needs list, save or delete\"}");
    }
}

/* ---------------- Loopback HTTP bridge for the shell (QML) ---------------- */

static int write_all(int fd, const char *data, size_t len)
{
    size_t sent = 0;

    while (sent < len) {
        ssize_t n = send(fd, data + sent, len - sent, MSG_NOSIGNAL);

        if (n < 0) {
            if (errno == EINTR)
                continue;
            return -1;
        }
        sent += (size_t)n;
    }
    return 0;
}

static void http_reply(int fd, int code, const char *status, const char *body)
{
    char head[256];
    size_t blen = strlen(body);
    int hlen = snprintf(head, sizeof head,
                        "HTTP/1.1 %d %s\r\n"
                        "Content-Type: application/json\r\n"
                        "Content-Length: %zu\r\n"
                        "Cache-Control: no-store\r\n"
                        "Access-Control-Allow-Origin: *\r\n"
                        "Access-Control-Allow-Headers: X-Prime-IPC, Content-Type\r\n"
                        "Access-Control-Allow-Methods: POST, OPTIONS\r\n"
                        "Connection: close\r\n\r\n",
                        code, status, blen);

    write_all(fd, head, (size_t)hlen);
    write_all(fd, body, blen);
}

static int ci_equal(const char *a, const char *b, size_t n)
{
    size_t i;

    for (i = 0; i < n; i++) {
        if (tolower((unsigned char)a[i]) != tolower((unsigned char)b[i]))
            return 0;
    }
    return 1;
}

/* Find a header value in the request header block. Returns length or -1. */
static int header_value(const char *headers, const char *name, char *value, size_t cap)
{
    size_t nlen = strlen(name);
    const char *line = strstr(headers, "\r\n");

    while (line != NULL) {
        const char *p = line + 2;
        const char *end = strstr(p, "\r\n");
        const char *v;
        size_t n;

        if (end == NULL || end == p)
            break;
        if ((size_t)(end - p) > nlen && ci_equal(p, name, nlen) && p[nlen] == ':') {
            v = p + nlen + 1;
            while (v < end && (*v == ' ' || *v == '\t'))
                v++;
            n = (size_t)(end - v);
            if (n >= cap)
                n = cap - 1;
            memcpy(value, v, n);
            value[n] = '\0';
            return (int)n;
        }
        line = end;
    }
    return -1;
}

static void handle_http(int fd)
{
    char buf[8192];
    size_t used = 0;
    char *end_hdr = NULL;
    char *body;
    char token[64];
    char origin[128];
    char len_text[32];
    char request[1500];
    char reply[16000];
    long content_length = 0;
    int i;

    for (;;) {
        struct pollfd pfd;
        ssize_t got;

        pfd.fd = fd;
        pfd.events = POLLIN;
        pfd.revents = 0;
        if (poll(&pfd, 1, 1000) <= 0)
            break;
        got = recv(fd, buf + used, sizeof buf - 1 - used, 0);
        if (got <= 0)
            break;
        used += (size_t)got;
        buf[used] = '\0';
        end_hdr = strstr(buf, "\r\n\r\n");
        if (end_hdr != NULL)
            break;
        if (used + 1 >= sizeof buf)
            break;
    }
    if (end_hdr == NULL) {
        http_reply(fd, 400, "Bad Request", "{\"ok\":false,\"error\":\"bad request\"}");
        return;
    }
    body = end_hdr + 4;
    *end_hdr = '\0';

    /* CORS preflight from the local preview page. */
    if (strncmp(buf, "OPTIONS /ctl ", 13) == 0) {
        http_reply(fd, 204, "No Content", "");
        return;
    }

    /* Only QML uses this bridge. Requiring the header makes web pages fail CORS preflight. */
    if (header_value(buf, "X-Prime-IPC", token, sizeof token) < 0 || strcmp(token, "1") != 0) {
        http_reply(fd, 403, "Forbidden", "{\"ok\":false,\"error\":\"missing X-Prime-IPC header\"}");
        return;
    }
    if (header_value(buf, "Origin", origin, sizeof origin) >= 0 &&
        strncmp(origin, "http://127.0.0.1:", 17) != 0 &&
        strncmp(origin, "http://localhost:", 17) != 0) {
        http_reply(fd, 403, "Forbidden", "{\"ok\":false,\"error\":\"origin not allowed\"}");
        return;
    }
    if (strncmp(buf, "POST /ctl ", 10) != 0) {
        http_reply(fd, 405, "Method Not Allowed", "{\"ok\":false,\"error\":\"use POST /ctl\"}");
        return;
    }
    if (header_value(buf, "Content-Length", len_text, sizeof len_text) >= 0)
        content_length = strtol(len_text, NULL, 10);
    if (content_length < 0 || content_length > 1400) {
        http_reply(fd, 413, "Payload Too Large", "{\"ok\":false,\"error\":\"request too long\"}");
        return;
    }
    /* Read the rest of the body when the first packet did not hold it all. */
    {
        size_t have = used - (size_t)(body - buf);

        while (have < (size_t)content_length && have + 1 < sizeof buf) {
            struct pollfd pfd;
            ssize_t got;

            pfd.fd = fd;
            pfd.events = POLLIN;
            pfd.revents = 0;
            if (poll(&pfd, 1, 400) <= 0)
                break;
            got = recv(fd, body + have, (size_t)content_length - have, 0);
            if (got <= 0)
                break;
            have += (size_t)got;
            buf[used = (size_t)(body - buf) + have] = '\0';
        }
    }
    snprintf(request, sizeof request, "%s", body);
    for (i = 0; request[i] != '\0'; i++) {
        if (request[i] == '\n' || request[i] == '\r') {
            http_reply(fd, 400, "Bad Request", "{\"ok\":false,\"error\":\"one request line only\"}");
            return;
        }
    }
    {
        char *req = prime_trim(request);

        if (*req == '\0') {
            http_reply(fd, 400, "Bad Request", "{\"ok\":false,\"error\":\"empty request\"}");
            return;
        }
        reply[0] = '\0';
        capture_out = reply;
        capture_cap = sizeof reply;
        capture_len = 0;
        handle_request(-1, req);
        capture_out = NULL;
        if (reply[0] == '\0')
            snprintf(reply, sizeof reply, "{\"ok\":false,\"error\":\"no reply\"}");
        http_reply(fd, 200, "OK", reply);
    }
}

static int http_listen(int port)
{
    int fd;
    int one = 1;
    struct sockaddr_in addr;

    fd = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0)
        return -1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    memset(&addr, 0, sizeof addr);
    addr.sin_family = AF_INET;
    addr.sin_port = htons((unsigned short)port);
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (bind(fd, (struct sockaddr *)&addr, sizeof addr) != 0 || listen(fd, 8) != 0) {
        close(fd);
        return -1;
    }
    return fd;
}

static void web_fetch(int fd, const char *url)
{
    char *body = NULL;
    size_t len = 0;
    char reply[16384];
    char *escaped;
    size_t esc_cap;
    char title[160];

    if (*url == '\0') {
        send_reply(fd, "{\"ok\":false,\"error\":\"fetch needs a URL\"}");
        return;
    }
    if (prime_http_get(url, &body, &len, 12000) != 0) {
        int offline = prime_net_last_error_offline();
        prime_web_history_add(apps_root, url, "offline or blocked", 0);
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"offline\":%s,\"error\":\"%s\"}",
                 offline ? "true" : "false",
                 offline ? "device is offline" : "request failed (firewall or network)");
        send_reply(fd, reply);
        return;
    }

    title[0] = '\0';
    if (strncmp(body, "<!DOCTYPE", 9) == 0 || strncmp(body, "<html", 5) == 0) {
        char *t = strstr(body, "<title>");
        if (t != NULL) {
            char *e = strstr(t + 7, "</title>");
            if (e != NULL) {
                size_t n = (size_t)(e - (t + 7));
                if (n >= sizeof title)
                    n = sizeof title - 1;
                memcpy(title, t + 7, n);
                title[n] = '\0';
                for (n = 0; title[n] != '\0'; n++)
                    if (title[n] == '\n' || title[n] == '\r' || title[n] == '\t' ||
                        title[n] == '"' || title[n] == '\\')
                        title[n] = ' ';
            }
        }
        if (title[0] == '\0')
            snprintf(title, sizeof title, "Web page");
    } else {
        snprintf(title, sizeof title, "Fetched %.40s", body);
    }
    prime_web_history_add(apps_root, url, title, 1);

    esc_cap = 12000;
    escaped = malloc(esc_cap);
    if (escaped == NULL) {
        free(body);
        send_reply(fd, "{\"ok\":false,\"error\":\"out of memory\"}");
        return;
    }
    /* Escape the start of the body for the JSON reply. */
    if (len > 2000)
        len = 2000;
    if (prime_json_escape(body, escaped, esc_cap) != 0) {
        escaped[esc_cap - 1] = '\0';
    }
    snprintf(reply, sizeof reply,
             "{\"ok\":true,\"url\":\"%.300s\",\"bytes\":%lu,\"title\":\"%s\",\"body\":\"%s\"}",
             url, (unsigned long)len, title, escaped);
    free(escaped);
    free(body);
    send_reply(fd, reply);
}

static void handle_request(int fd, char *request)
{
    char cmd[64] = "";
    char reply[16384];
    char *cursor = request;
    size_t used = 0;
    char *args;
    char *sub;

    cursor = prime_trim(cursor);
    while (*cursor != '\0' && *cursor != ' ' && *cursor != '\t' && used + 1 < sizeof cmd)
        cmd[used++] = *cursor++;
    cmd[used] = '\0';
    while (*cursor == ' ' || *cursor == '\t')
        cursor++;
    args = cursor;

    if (strcmp(cmd, "ping") == 0) {
        send_reply(fd, "{\"ok\":true,\"service\":\"primed\"}");
    } else if (strcmp(cmd, "version") == 0) {
        send_reply(fd, "{\"ok\":true,\"service\":\"primed\",\"version\":\"" PRIME_VERSION "\"}");
    } else if (strcmp(cmd, "status") == 0) {
        status_json(reply, sizeof reply);
        send_reply(fd, reply);
    } else if (strcmp(cmd, "sysinfo") == 0) {
        sysinfo_json(reply, sizeof reply);
        send_reply(fd, reply);
    } else if (strcmp(cmd, "events") == 0) {
        events_json(reply, sizeof reply);
        send_reply(fd, reply);
    } else if (strcmp(cmd, "notify") == 0) {
        if (*args == '\0') {
            send_reply(fd, "{\"ok\":false,\"error\":\"notify needs a message\"}");
            return;
        }
        push_event(args);
        prime_info("event: %s", args);
        send_reply(fd, "{\"ok\":true}");
    } else if (strcmp(cmd, "firewall-mode") == 0) {
        if (!valid_mode(args)) {
            send_reply(fd, "{\"ok\":false,\"error\":\"mode must be strict, balanced, audit or panic\"}");
            return;
        }
        if (set_firewall_mode(args) != 0) {
            send_reply(fd, "{\"ok\":false,\"error\":\"prime-firewall failed\"}");
            return;
        }
        if (firewall_cfg != NULL) {
            prime_config_set(firewall_cfg, "PRIME_FW_MODE", args);
            prime_config_save(firewall_cfg);
        }
        push_event("firewall mode changed");
        snprintf(reply, sizeof reply,
                 "{\"ok\":true,\"mode\":\"%s\"}", args);
        send_reply(fd, reply);
    } else if (strcmp(cmd, "reload") == 0) {
        reload_configs();
        send_reply(fd, "{\"ok\":true}");
    } else if (strcmp(cmd, "net-check") == 0) {
        snprintf(reply, sizeof reply, "{\"ok\":true,\"online\":%s}",
                 prime_net_is_online() ? "true" : "false");
        send_reply(fd, reply);
    } else if (strcmp(cmd, "net-get") == 0) {
        web_fetch(fd, args);
    } else if (strcmp(cmd, "web") == 0) {
        sub = next_word(&args);
        if (strcmp(sub, "fetch") == 0) {
            web_fetch(fd, args);
        } else if (strcmp(sub, "history") == 0) {
            if (prime_web_history_json(apps_root, reply, sizeof reply) != 0)
                send_reply(fd, "{\"ok\":false,\"error\":\"cannot read web history\"}");
            else
                send_reply(fd, reply);
        } else {
            send_reply(fd, "{\"ok\":false,\"error\":\"web needs fetch <url> or history\"}");
        }
    } else if (strcmp(cmd, "contacts") == 0) {
        sub = next_word(&args);
        if (strcmp(sub, "list") == 0) {
            prime_contacts_json(apps_root, args, reply, sizeof reply);
            send_reply(fd, reply);
        } else if (strcmp(sub, "add") == 0) {
            char *fields[2];
            if (split_bars(args, fields, 2) == 2 && fields[0] != NULL && fields[1] != NULL &&
                *fields[0] != '\0' && *fields[1] != '\0' &&
                prime_contacts_add(apps_root, fields[0], fields[1]) == 0)
                send_reply(fd, "{\"ok\":true}");
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"contacts add needs Name|Phone\"}");
        } else if (strcmp(sub, "remove") == 0) {
            if (*args != '\0' && prime_contacts_remove(apps_root, prime_trim(args)) == 0)
                send_reply(fd, "{\"ok\":true}");
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"contact not found\"}");
        } else if (strcmp(sub, "count") == 0) {
            snprintf(reply, sizeof reply, "{\"ok\":true,\"count\":%d}",
                     prime_contacts_count(apps_root));
            send_reply(fd, reply);
        } else {
            send_reply(fd, "{\"ok\":false,\"error\":\"contacts needs list|add|remove|count\"}");
        }
    } else if (strcmp(cmd, "messages") == 0) {
        sub = next_word(&args);
        if (strcmp(sub, "threads") == 0) {
            if (prime_threads_json(apps_root, reply, sizeof reply) != 0)
                send_reply(fd, "{\"ok\":false,\"error\":\"cannot list threads\"}");
            else
                send_reply(fd, reply);
        } else if (strcmp(sub, "read") == 0) {
            char *thread = next_word(&args);
            if (prime_messages_json(apps_root, thread, reply, sizeof reply) != 0)
                send_reply(fd, "{\"ok\":false,\"error\":\"thread not found\"}");
            else
                send_reply(fd, reply);
        } else if (strcmp(sub, "send") == 0) {
            char *fields[2];
            if (split_bars(args, fields, 2) == 2 && fields[0] != NULL && fields[1] != NULL &&
                prime_messages_send(apps_root, fields[0], 1, fields[1]) == 0)
                send_reply(fd, "{\"ok\":true}");
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"messages send needs thread|text\"}");
        } else {
            send_reply(fd, "{\"ok\":false,\"error\":\"messages needs send|threads|read\"}");
        }
    } else if (strcmp(cmd, "mail") == 0) {
        sub = next_word(&args);
        if (strcmp(sub, "list") == 0) {
            prime_mail_json(apps_root, args, reply, sizeof reply);
            send_reply(fd, reply);
        } else if (strcmp(sub, "send") == 0) {
            char *fields[3];
            char id[64] = "";
            if (split_bars(args, fields, 3) == 3 && *fields[0] != '\0' &&
                prime_mail_send(apps_root, fields[0], fields[1], fields[2], id, sizeof id) == 0) {
                snprintf(reply, sizeof reply, "{\"ok\":true,\"id\":\"%s\"}", id);
                send_reply(fd, reply);
            } else {
                send_reply(fd, "{\"ok\":false,\"error\":\"mail send needs to|subject|body\"}");
            }
        } else if (strcmp(sub, "read") == 0) {
            char *id = next_word(&args);
            if (prime_mail_mark(apps_root, id, 1) == 0)
                send_reply(fd, "{\"ok\":true}");
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"mail id not found\"}");
        } else if (strcmp(sub, "unread") == 0) {
            snprintf(reply, sizeof reply, "{\"ok\":true,\"unread\":%d}",
                     prime_mail_unread(apps_root));
            send_reply(fd, reply);
        } else {
            send_reply(fd, "{\"ok\":false,\"error\":\"mail needs list|send|read|unread\"}");
        }
    } else if (strcmp(cmd, "weather") == 0) {
        sub = next_word(&args);
        if (strcmp(sub, "set") == 0) {
            if (*args != '\0' && prime_weather_set(apps_root, args) == 0)
                send_reply(fd, "{\"ok\":true}");
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"weather set needs a JSON value\"}");
        } else if (strcmp(sub, "get") == 0) {
            if (prime_weather_json(apps_root, reply, sizeof reply) == 0)
                send_reply(fd, reply);
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"no weather cache\"}");
        } else {
            send_reply(fd, "{\"ok\":false,\"error\":\"weather needs get or set\"}");
        }
    } else if (strcmp(cmd, "voices") == 0) {
        sub = next_word(&args);
        if (strcmp(sub, "list") == 0) {
            if (prime_voice_list_json(voices_dir, reply, sizeof reply) != 0)
                send_reply(fd, "{\"ok\":false,\"error\":\"cannot list voices\"}");
            else
                send_reply(fd, reply);
        } else if (strcmp(sub, "find") == 0) {
            char *lang = next_word(&args);
            char *gender = next_word(&args);
            struct prime_voice v;
            if (*lang == '\0') {
                send_reply(fd, "{\"ok\":false,\"error\":\"voices find needs a language (en or tw)\"}");
            } else if (prime_voice_find(voices_dir, lang, *gender != '\0' ? gender : NULL, &v) != 0) {
                send_reply(fd, "{\"ok\":false,\"error\":\"no installed voice for this language\"}");
            } else {
                snprintf(reply, sizeof reply,
                         "{\"ok\":true,\"voice\":{\"id\":\"%s\",\"name\":\"%s\",\"lang\":\"%s\","
                         "\"gender\":\"%s\",\"engine\":\"%s\",\"model\":\"%s\",\"bytes\":%llu}}",
                         v.id, v.name, v.lang, v.gender, v.engine, v.model, v.model_bytes);
                send_reply(fd, reply);
            }
        } else {
            send_reply(fd, "{\"ok\":false,\"error\":\"voices needs list or find <lang> [gender]\"}");
        }
    } else if (strcmp(cmd, "android") == 0) {
        android_command(fd, args);
    } else if (strcmp(cmd, "backup") == 0) {
        backup_command(fd, args);
    } else if (strcmp(cmd, "modem") == 0) {
        modem_command(fd, args);
    } else if (strcmp(cmd, "call") == 0) {
        call_command(fd, args);
    } else if (strcmp(cmd, "nfc") == 0 || strcmp(cmd, "cast") == 0 ||
               strcmp(cmd, "biometric") == 0 || strcmp(cmd, "otg") == 0 ||
               strcmp(cmd, "stores") == 0 || strcmp(cmd, "callrec") == 0 ||
               strcmp(cmd, "navvoice") == 0 || strcmp(cmd, "gallery") == 0) {
        ext_command(fd, cmd, args);
    } else if (strcmp(cmd, "voice-listen") == 0) {
        voice_listen_command(fd, args);
    } else if (strcmp(cmd, "maps") == 0) {
        sub = next_word(&args);
        if (strcmp(sub, "search") == 0) {
            maps_search_command(fd, prime_trim(args));
        } else if (strcmp(sub, "places") == 0) {
            if (prime_maps_places_json(apps_root, reply, sizeof reply) == 0)
                send_reply(fd, reply);
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"cannot read saved places\"}");
        } else if (strcmp(sub, "save") == 0) {
            char *fields[3];
            if (split_bars(args, fields, 3) == 3 && *fields[0] != '\0' &&
                prime_maps_place_save(apps_root, fields[0], atof(fields[1]), atof(fields[2])) == 0)
                send_reply(fd, "{\"ok\":true}");
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"maps save needs name|lat|lon\"}");
        } else if (strcmp(sub, "remove") == 0) {
            if (*prime_trim(args) != '\0' && prime_maps_place_remove(apps_root, prime_trim(args)) == 0)
                send_reply(fd, "{\"ok\":true}");
            else
                send_reply(fd, "{\"ok\":false,\"error\":\"place not found\"}");
        } else {
            send_reply(fd, "{\"ok\":false,\"error\":\"maps needs search, places, save or remove\"}");
        }
    } else if (strcmp(cmd, "notes") == 0) {
        notes_command(fd, args);
    } else if (cmd[0] == '\0') {
        send_reply(fd, "{\"ok\":false,\"error\":\"empty request\"}");
    } else {
        char cmd_json[512];

        prime_json_escape(cmd, cmd_json, sizeof cmd_json);
        snprintf(reply, sizeof reply,
                 "{\"ok\":false,\"error\":\"unknown command\",\"command\":\"%s\"}",
                 cmd_json);
        send_reply(fd, reply);
    }
}

static void write_status_file(void)
{
    char body[4096];
    char path[600];
    size_t len;

    len = status_json(body, sizeof body);
    if (len == 0)
        return;
    snprintf(path, sizeof path, "%s/status.json", run_dir);
    if (prime_write_atomic(path, body, len, 0644) != 0)
        prime_warn("cannot write %s: %s", path, strerror(errno));
}

static void write_pidfile(void)
{
    char path[600];
    char text[64];

    snprintf(path, sizeof path, "%s/primed.pid", run_dir);
    snprintf(text, sizeof text, "%ld\n", (long)getpid());
    if (prime_write_atomic(path, text, strlen(text), 0644) != 0)
        prime_warn("cannot write %s: %s", path, strerror(errno));
}

static void usage(void)
{
    fprintf(stderr,
            "Usage: primed [-s SOCKET] [-c PLATFORM_CONF] [-f FIREWALL_CONF]\n"
            "              [-a APPS_DIR] [-w VOICES_DIR] [-v]\n"
            "  -s PATH   UNIX socket (default " PRIME_SOCK_PATH ")\n"
            "  -c PATH   platform config (default " PRIME_CONF_PATH ")\n"
            "  -f PATH   firewall config\n"
            "  -a DIR    app data root (default " PRIME_APPS_ROOT ")\n"
            "  -w DIR    offline voice dir (default " PRIME_VOICE_DIR ")\n"
            "  -v        debug logging\n");
}

int main(int argc, char **argv)
{
    int opt;
    int listen_fd;
    long long last_status = 0;

    while ((opt = getopt(argc, argv, "s:c:f:a:w:vh")) != -1) {
        switch (opt) {
        case 's':
            snprintf(socket_path, sizeof socket_path, "%s", optarg);
            break;
        case 'c':
            snprintf(platform_path, sizeof platform_path, "%s", optarg);
            break;
        case 'f':
            snprintf(firewall_path, sizeof firewall_path, "%s", optarg);
            break;
        case 'a':
            snprintf(apps_root, sizeof apps_root, "%s", optarg);
            break;
        case 'w':
            snprintf(voices_dir, sizeof voices_dir, "%s", optarg);
            break;
        case 'v':
            prime_log_set_level(PRIME_LOG_DEBUG);
            break;
        default:
            usage();
            return 2;
        }
    }

    prime_log_open("primed", 1);
    signal(SIGTERM, on_signal);
    signal(SIGINT, on_signal);
    signal(SIGHUP, on_signal);
    signal(SIGPIPE, SIG_IGN);

    dir_of(socket_path, run_dir, sizeof run_dir);
    if (prime_mkdir_p(run_dir, 0750) != 0) {
        prime_error("cannot create %s: %s", run_dir, strerror(errno));
        return 1;
    }

    listen_fd = prime_ipc_listen(socket_path, 0660, 16);
    if (listen_fd < 0) {
        prime_error("cannot listen on %s: %s", socket_path, strerror(errno));
        return 1;
    }

    started_ms = prime_now_ms();
    reload_configs();
    if (prime_config_get_bool(platform_cfg, "PRIME_IPC_HTTP", 1)) {
        int port = prime_config_get_int(platform_cfg, "PRIME_IPC_HTTP_PORT", 47731);

        if (port > 0 && port < 65536) {
            http_port = port;
            http_listen_fd = http_listen(http_port);
            if (http_listen_fd < 0)
                prime_warn("cannot listen on 127.0.0.1:%d: %s", http_port, strerror(errno));
            else
                prime_info("loopback bridge on http://127.0.0.1:%d/ctl", http_port);
        }
    }
    write_pidfile();
    push_event("primed started");
    prime_info("listening on %s", socket_path);
    write_status_file();
    last_status = prime_now_ms();

    while (!stop_requested) {
        int client_fd;

        if (reload_requested) {
            reload_requested = 0;
            reload_configs();
        }

        {
            struct pollfd pfds[2];
            int nfds = 1;
            int ready;

            pfds[0].fd = listen_fd;
            pfds[0].events = POLLIN;
            pfds[0].revents = 0;
            if (http_listen_fd >= 0) {
                pfds[1].fd = http_listen_fd;
                pfds[1].events = POLLIN;
                pfds[1].revents = 0;
                nfds = 2;
            }
            ready = poll(pfds, (nfds_t)nfds, 500);
            if (ready > 0 && (pfds[0].revents & POLLIN)) {
                client_fd = accept4(listen_fd, NULL, NULL, SOCK_CLOEXEC);
                if (client_fd >= 0) {
                    char request[1536];
                    int got = prime_ipc_recv_line(client_fd, request, sizeof request, 3000);

                    if (got > 0)
                        handle_request(client_fd, request);
                    close(client_fd);
                }
            }
            if (ready > 0 && nfds == 2 && (pfds[1].revents & POLLIN)) {
                int http_fd = accept4(http_listen_fd, NULL, NULL, SOCK_CLOEXEC);

                if (http_fd >= 0) {
                    handle_http(http_fd);
                    close(http_fd);
                }
            }
        }

        if (prime_now_ms() - last_status >= 5000) {
            write_status_file();
            last_status = prime_now_ms();
        }
    }

    prime_info("stopping");
    close(listen_fd);
    if (http_listen_fd >= 0)
        close(http_listen_fd);
    unlink(socket_path);
    {
        char pid_path[600];

        snprintf(pid_path, sizeof pid_path, "%s/primed.pid", run_dir);
        unlink(pid_path);
    }
    prime_config_free(platform_cfg);
    prime_config_free(firewall_cfg);
    prime_log_close();
    return 0;
}
