/*
 * Prime Harmattan OS Dual-Boot Framebuffer & Volume-Key OS Chooser
 * Runs inside the Android initramfs (/init) before Android or Prime OS starts.
 * Lets the user pick an OS using Volume Up / Volume Down + Power (or arrow keys + Enter).
 *
 * Settings come from the init script through the environment:
 *   PRIME_NEXT     prime | android   (the OS saved by prime-dualboot)
 *   PRIME_DEVICE   phone model name  (shown in the title)
 *   PRIME_TIMEOUT  seconds before the saved OS starts (default 8)
 *   PRIME_FAILS    failed Prime OS boots (3 = safe mode, Android starts)
 */

#include <errno.h>
#include <fcntl.h>
#include <linux/fb.h>
#include <linux/input.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/reboot.h>
#include <sys/select.h>
#include <time.h>
#include <unistd.h>

#define DEFAULT_TIMEOUT_SECONDS 8
#define MAX_INPUT_FDS 16

enum boot_choice {
    CHOICE_PRIME_OS = 0,
    CHOICE_ANDROID  = 1,
    CHOICE_SHELL    = 2,
    CHOICE_POWEROFF = 3,
    CHOICE_COUNT    = 4
};

static const char *CHOICE_LABELS[CHOICE_COUNT] = {
    "Prime Harmattan OS  (Mainline Linux + Harmattan 1.2 UI + Prime Firewall)",
    "Android   (Stock Android /init.android)",
    "Recovery  (Emergency shell)",
    "Power off (Turn the phone off)"
};

static const char *CHOICE_SHORT[CHOICE_COUNT] = {
    "Prime Harmattan OS", "Android", "Recovery shell", "Power off"
};

struct fb_ctx {
    int fd;
    uint8_t *mem;
    size_t size;
    uint32_t width;
    uint32_t height;
    uint32_t stride;
    uint32_t bpp;
};

static int fb_init(struct fb_ctx *fb) {
    struct fb_var_screeninfo vinfo;
    struct fb_fix_screeninfo finfo;

    memset(fb, 0, sizeof(*fb));
    fb->fd = open("/dev/fb0", O_RDWR);
    if (fb->fd < 0) {
        fb->fd = open("/dev/graphics/fb0", O_RDWR);
    }
    if (fb->fd < 0) return -1;

    if (ioctl(fb->fd, FBIOGET_VSCREENINFO, &vinfo) < 0 ||
        ioctl(fb->fd, FBIOGET_FSCREENINFO, &finfo) < 0) {
        close(fb->fd);
        fb->fd = -1;
        return -1;
    }

    fb->width = vinfo.xres;
    fb->height = vinfo.yres;
    fb->stride = finfo.line_length;
    fb->bpp = vinfo.bits_per_pixel;
    fb->size = finfo.smem_len;

    fb->mem = mmap(NULL, fb->size, PROT_READ | PROT_WRITE, MAP_SHARED, fb->fd, 0);
    if (fb->mem == MAP_FAILED) {
        fb->mem = NULL;
        close(fb->fd);
        fb->fd = -1;
        return -1;
    }
    return 0;
}

static void fb_fill_rect(struct fb_ctx *fb, uint32_t x, uint32_t y, uint32_t w, uint32_t h, uint32_t argb) {
    if (!fb->mem || fb->bpp != 32) return;
    for (uint32_t row = y; row < y + h && row < fb->height; row++) {
        uint32_t *line = (uint32_t *)(fb->mem + row * fb->stride);
        for (uint32_t col = x; col < x + w && col < fb->width; col++) {
            line[col] = argb;
        }
    }
}

static void fb_draw_menu(struct fb_ctx *fb, int selected, int remaining_sec, int countdown_active, int safe_mode, const char *device) {
    if (fb->mem && fb->bpp == 32) {
        /* Clear dark Harmattan backdrop */
        fb_fill_rect(fb, 0, 0, fb->width, fb->height, 0xFF07090C);
        /* Top cyan accent bar */
        fb_fill_rect(fb, 0, 0, fb->width, 10, 0xFF00B4FF);
        /* Safe mode warning bar */
        if (safe_mode) {
            fb_fill_rect(fb, 0, 10, fb->width, 26, 0xFF7A1E1E);
        }

        uint32_t box_w = fb->width > 120 ? fb->width - 80 : fb->width;
        uint32_t box_h = 64;
        uint32_t gap = 14;
        uint32_t start_y = fb->height / 5;
        for (int i = 0; i < CHOICE_COUNT; i++) {
            uint32_t y = start_y + (uint32_t)i * (box_h + gap);
            uint32_t bg = (i == selected) ? 0xFF005580 : 0xFF141B24;
            fb_fill_rect(fb, 40, y, box_w, box_h, bg);
            if (i == selected) {
                fb_fill_rect(fb, 40, y, 12, box_h, 0xFF00B4FF);
            }
        }
    }

    /* Mirror the menu onto the serial console so serial users see it too */
    printf("\033[2J\033[H");
    printf("============================================================\n");
    printf("   PRIME HARMATTAN OS DUAL-BOOT MANAGER\n");
    printf("   Device: %s\n", (device && device[0]) ? device : "Android phone");
    printf("============================================================\n");
    if (safe_mode) {
        printf("   SAFE MODE: Prime Harmattan OS failed 3 boots. Android starts.\n");
    }
    printf("\n");
    for (int i = 0; i < CHOICE_COUNT; i++) {
        printf("  %s %d. %s\n\n", (i == selected) ? ">>" : "  ", i + 1, CHOICE_LABELS[i]);
    }
    printf("------------------------------------------------------------\n");
    printf("  Controls: [Volume Up/Down] Move   [Power / Enter] Boot\n");
    printf("  Keys: 1 Prime Harmattan OS  2 Android  3 Recovery  4 Power off\n");
    if (countdown_active) {
        printf("  Starting %s in %d second(s)...\n", CHOICE_SHORT[selected], remaining_sec);
    } else {
        printf("  Timer paused. Press Power/Enter to boot.\n");
    }
    fflush(stdout);
}

static void fb_draw_goodbye(struct fb_ctx *fb) {
    if (fb->mem && fb->bpp == 32) {
        fb_fill_rect(fb, 0, 0, fb->width, fb->height, 0xFF000000);
    }
    printf("\033[2J\033[H");
    printf("Goodbye, Prime Operator\n");
    fflush(stdout);
}

static int open_input_devices(int *fds, int max_fds) {
    int count = 0;
    for (int i = 0; i < 16 && count < max_fds; i++) {
        char path[64];
        snprintf(path, sizeof(path), "/dev/input/event%d", i);
        int fd = open(path, O_RDONLY | O_NONBLOCK);
        if (fd >= 0) fds[count++] = fd;
    }
    return count;
}

int main(void) {
    struct fb_ctx fb;
    int input_fds[MAX_INPUT_FDS];
    int n_inputs = 0;

    const char *next = getenv("PRIME_NEXT");
    const char *device = getenv("PRIME_DEVICE");
    const char *timeout_env = getenv("PRIME_TIMEOUT");
    const char *fails_env = getenv("PRIME_FAILS");

    int timeout = DEFAULT_TIMEOUT_SECONDS;
    if (timeout_env && atoi(timeout_env) > 0) timeout = atoi(timeout_env);
    int fails = fails_env ? atoi(fails_env) : 0;
    int safe_mode = (fails >= 3);

    int selected = (next && strcmp(next, "android") == 0) ? CHOICE_ANDROID : CHOICE_PRIME_OS;
    if (safe_mode) selected = CHOICE_ANDROID;

    int countdown_active = 1;
    time_t start_t = time(NULL);

    fb_init(&fb);
    n_inputs = open_input_devices(input_fds, MAX_INPUT_FDS);

    while (1) {
        time_t now = time(NULL);
        int remaining = timeout - (int)(now - start_t);
        if (countdown_active && remaining <= 0) {
            break;
        }

        fb_draw_menu(&fb, selected, remaining > 0 ? remaining : 0, countdown_active, safe_mode, device);

        fd_set rfds;
        FD_ZERO(&rfds);
        int max_fd = STDIN_FILENO;
        FD_SET(STDIN_FILENO, &rfds);
        for (int i = 0; i < n_inputs; i++) {
            FD_SET(input_fds[i], &rfds);
            if (input_fds[i] > max_fd) max_fd = input_fds[i];
        }

        struct timeval tv = { .tv_sec = 1, .tv_usec = 0 };
        int ret = select(max_fd + 1, &rfds, NULL, NULL, &tv);
        if (ret <= 0) continue;

        /* Keyboard / Serial console input */
        if (FD_ISSET(STDIN_FILENO, &rfds)) {
            char ch = 0;
            if (read(STDIN_FILENO, &ch, 1) > 0) {
                countdown_active = 0;
                if (ch == '\n' || ch == '\r') break;
                if (ch == '1') { selected = CHOICE_PRIME_OS; break; }
                if (ch == '2') { selected = CHOICE_ANDROID; break; }
                if (ch == '3') { selected = CHOICE_SHELL; break; }
                if (ch == '4') { selected = CHOICE_POWEROFF; break; }
                if (ch == 'k' || ch == 'A') selected = (selected + CHOICE_COUNT - 1) % CHOICE_COUNT;
                if (ch == 'j' || ch == 'B') selected = (selected + 1) % CHOICE_COUNT;
            }
        }

        /* Phone hardware buttons (evdev) */
        for (int i = 0; i < n_inputs; i++) {
            if (!FD_ISSET(input_fds[i], &rfds)) continue;
            struct input_event ev;
            while (read(input_fds[i], &ev, sizeof(ev)) == (ssize_t)sizeof(ev)) {
                if (ev.type == EV_KEY && ev.value == 1) {
                    countdown_active = 0;
                    if (ev.code == KEY_VOLUMEUP || ev.code == KEY_UP) {
                        selected = (selected + CHOICE_COUNT - 1) % CHOICE_COUNT;
                    } else if (ev.code == KEY_VOLUMEDOWN || ev.code == KEY_DOWN) {
                        selected = (selected + 1) % CHOICE_COUNT;
                    } else if (ev.code == KEY_POWER || ev.code == KEY_ENTER) {
                        goto boot_selected;
                    }
                }
            }
        }
    }

boot_selected:
    /* Shutdown animation: dark screen with the goodbye message. */
    if (selected == CHOICE_POWEROFF) {
        fb_draw_goodbye(&fb);
        sleep(2);
    }
    for (int i = 0; i < n_inputs; i++) close(input_fds[i]);
    if (fb.mem) munmap(fb.mem, fb.size);
    if (fb.fd >= 0) close(fb.fd);

    /* Power off here: the init script cannot run after the framebuffer is closed. */
    if (selected == CHOICE_POWEROFF) {
        sync();
#ifdef RB_POWER_OFF
        reboot(RB_POWER_OFF);
#endif
        for (;;) pause();
    }

    /* Exit code tells /init what to start: 0 Prime Harmattan OS, 1 Android, 2 Shell, 3 Power off */
    return selected;
}
