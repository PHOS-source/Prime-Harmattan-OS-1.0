/* Prime OS - prime-ctl: small client for the primed socket. */
#define _POSIX_C_SOURCE 200809L

#include "prime/common.h"
#include "prime/ipc.h"

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void usage(void)
{
    fprintf(stderr,
            "Usage: prime-ctl [-s SOCKET] <command> [args]\n"
            "\n"
            "System:\n"
            "  status                 platform and firewall state\n"
            "  sysinfo                load, memory and network counters\n"
            "  events                 recent system events\n"
            "  notify <text>          add an event (shows in the Events pane)\n"
            "  firewall-mode <mode>   strict | balanced | audit | panic\n"
            "  reload                 reload primed config files\n"
            "  ping | version\n"
            "\n"
            "Internet and app data (use | between fields that hold spaces):\n"
            "  net-check              is the device online?\n"
            "  net-get <url>          fetch a URL through Prime Firewall\n"
            "  web fetch <url>        fetch a page and save it in Web history\n"
            "  web history            recent Web history\n"
            "  contacts list [q]      list or search contacts\n"
            "  contacts add <Name>|<Phone>\n"
            "  contacts remove <Name>\n"
            "  messages threads       list message threads\n"
            "  messages read <thread> read one thread\n"
            "  messages send <thread>|<text>\n"
            "  mail list [q]          inbox or search\n"
            "  mail send <to>|<subject>|<body>\n"
            "  mail read <id>         mark a message as read\n"
            "  mail unread            number of unread messages\n"
            "  weather get | weather set <json>\n"
            "  voices list\n"
            "  voices find <en|tw> [male|female]\n"
            "  maps search <place>     search OpenStreetMap Nominatim\n"
            "  maps places             saved map places\n"
            "  maps save <name>|<lat>|<lon>\n"
            "  maps remove <name>\n"
            "  notes list [q]          list or search notes\n"
            "  notes save <id>|<title>|<body>\n"
            "  notes delete <id>\n"
            "  android status          Android runtime state (Waydroid + ART)\n"
            "  android start           start the Waydroid container and session\n"
            "  android launch <package> run an APK through prime-sandbox\n"
            "  android stop <package>  stop an Android app\n"
            "  android install <apk>   install an APK/XAPK with prime-pkg-installer\n"
            "  voice-listen [file]     turn operator voice into text (offline STT)\n");
}

int main(int argc, char **argv)
{
    const char *socket_path = PRIME_SOCK_PATH;
    char request[1536];
    char reply[16384];
    size_t used = 0;
    int index = 1;

    if (argc > 1 && strcmp(argv[1], "-h") == 0) {
        usage();
        return 0;
    }
    if (argc > 1 && strcmp(argv[1], "-s") == 0) {
        if (argc < 4) {
            usage();
            return 2;
        }
        socket_path = argv[2];
        index = 3;
    }
    if (index >= argc) {
        usage();
        return 2;
    }

    request[0] = '\0';
    for (; index < argc; index++) {
        size_t len = strlen(argv[index]);

        if (used + len + 2 > sizeof request) {
            fprintf(stderr, "prime-ctl: request too long\n");
            return 2;
        }
        if (used > 0)
            request[used++] = ' ';
        memcpy(request + used, argv[index], len);
        used += len;
        request[used] = '\0';
    }

    if (prime_ipc_request(socket_path, request, reply, sizeof reply, 5000) != 0) {
        fprintf(stderr, "prime-ctl: cannot reach primed at %s: %s\n",
                socket_path, strerror(errno));
        return 1;
    }

    printf("%s\n", reply);
    return strstr(reply, "\"ok\":false") != NULL ? 1 : 0;
}
