# Prime OS system libraries and services
#
# Builds the shared libraries (libprime-common, libprime-config,
# libprime-sysinfo, libprime-ipc), the primed daemon, the prime-ctl client
# and the prime-dnsguard service. Installs units, sysusers and tmpfiles
# entries for the target rootfs.
#
# Cross builds pass CC, CFLAGS and LDFLAGS from the Buildroot package.

CC ?= cc
INSTALL ?= install
PREFIX ?= /usr
DESTDIR ?=
LIBDIR ?= $(PREFIX)/lib
SBINDIR ?= $(PREFIX)/sbin
INCLUDEDIR ?= $(PREFIX)/include

VERSION := 1.0.2
SOVERSION := 1
BUILD ?= build

CFLAGS ?= -O2 -g
PRIME_CFLAGS := -std=c11 -Wall -Wextra -fPIC -D_GNU_SOURCE -Iinclude
LDFLAGS ?=

LIB_NAMES := common config sysinfo ipc net apps tts fs
LIB_SRCS := $(foreach n,$(LIB_NAMES),lib/$(n).c)
BIN_NAMES := primed prime-ctl prime-dnsguard prime-drivers
BINS := $(addprefix $(BUILD)/,$(BIN_NAMES))
AOS_RUNNER := $(BUILD)/gguf-ai-model-runner
HEADERS := $(wildcard include/prime/*.h)
LIBS_STAMP := $(BUILD)/.libs-stamp

.PHONY: all libs install clean

all: libs $(BINS) $(AOS_RUNNER)

libs: $(LIBS_STAMP)

$(BUILD):
	@mkdir -p $(BUILD)

$(LIBS_STAMP): $(LIB_SRCS) $(HEADERS) | $(BUILD)
	@for n in $(LIB_NAMES); do \
	    echo "  CC      lib/$$n.c"; \
	    $(CC) $(CFLAGS) $(PRIME_CFLAGS) -shared \
	        -Wl,-soname,libprime-$$n.so.$(SOVERSION) \
	        -o $(BUILD)/libprime-$$n.so.$(VERSION) lib/$$n.c || exit 1; \
	    ln -sf libprime-$$n.so.$(VERSION) $(BUILD)/libprime-$$n.so.$(SOVERSION); \
	    ln -sf libprime-$$n.so.$(VERSION) $(BUILD)/libprime-$$n.so; \
	done
	@touch $@

$(BUILD)/primed: daemons/primed.c $(LIBS_STAMP) | $(BUILD)
	$(CC) $(CFLAGS) $(PRIME_CFLAGS) -o $@ daemons/primed.c \
	    -L$(BUILD) -lprime-ipc -lprime-config -lprime-sysinfo -lprime-net \
	    -lprime-apps -lprime-tts -lprime-fs -lprime-common $(LDFLAGS)

$(BUILD)/prime-ctl: daemons/prime-ctl.c $(LIBS_STAMP) | $(BUILD)
	$(CC) $(CFLAGS) $(PRIME_CFLAGS) -o $@ daemons/prime-ctl.c \
	    -L$(BUILD) -lprime-ipc -lprime-common $(LDFLAGS)

$(BUILD)/prime-dnsguard: daemons/prime-dnsguard.c $(LIBS_STAMP) | $(BUILD)
	$(CC) $(CFLAGS) $(PRIME_CFLAGS) -o $@ daemons/prime-dnsguard.c \
	    -L$(BUILD) -lprime-ipc -lprime-common $(LDFLAGS)

$(BUILD)/prime-drivers: daemons/prime-drivers.c $(LIBS_STAMP) | $(BUILD)
	$(CC) $(CFLAGS) $(PRIME_CFLAGS) -o $@ daemons/prime-drivers.c $(LDFLAGS)

# .gguf ai model runner: offline GGUF runner for Phi-4-mini-instruct (phi3)
# and Ministral-3-3B-Instruct (mistral3). No shared libraries; needs libm.
$(AOS_RUNNER): daemons/gguf-ai-model-runner.c | $(BUILD)
	$(CC) $(CFLAGS) -O3 -funroll-loops $(PRIME_CFLAGS) -pthread -o $@ daemons/gguf-ai-model-runner.c -lm $(LDFLAGS)

install: all
	install -d $(DESTDIR)$(SBINDIR)
	install -d $(DESTDIR)$(LIBDIR)
	install -d $(DESTDIR)$(INCLUDEDIR)/prime
	install -d $(DESTDIR)/etc/prime
	install -d $(DESTDIR)/etc/systemd/system
	install -d $(DESTDIR)/usr/lib/systemd/system-sleep
	install -d $(DESTDIR)/etc/udev/rules.d
	install -d $(DESTDIR)$(LIBDIR)/sysusers.d
	install -d $(DESTDIR)$(LIBDIR)/tmpfiles.d
	install -d $(DESTDIR)/usr/share/prime
	install -m 0755 $(BINS) $(DESTDIR)$(SBINDIR)/
	install -d $(DESTDIR)$(PREFIX)/bin
	install -m 0755 $(AOS_RUNNER) $(DESTDIR)$(PREFIX)/bin/gguf-ai-model-runner
	@ln -sf gguf-ai-model-runner $(DESTDIR)$(PREFIX)/bin/prime-aos
	@for n in $(LIB_NAMES); do \
	    install -m 0755 $(BUILD)/libprime-$$n.so.$(VERSION) $(DESTDIR)$(LIBDIR)/; \
	    ln -sf libprime-$$n.so.$(VERSION) $(DESTDIR)$(LIBDIR)/libprime-$$n.so.$(SOVERSION); \
	    ln -sf libprime-$$n.so.$(VERSION) $(DESTDIR)$(LIBDIR)/libprime-$$n.so; \
	done
	install -m 0644 $(HEADERS) $(DESTDIR)$(INCLUDEDIR)/prime/
	install -m 0644 etc/prime/prime.conf $(DESTDIR)/etc/prime/prime.conf
	install -m 0644 etc/prime/drivers.conf $(DESTDIR)/etc/prime/drivers.conf
	install -m 0644 etc/prime/android.conf $(DESTDIR)/etc/prime/android.conf
	install -m 0644 etc/prime/gestures.conf $(DESTDIR)/etc/prime/gestures.conf
	install -m 0644 etc/sysctl.d/99-prime-gestures.conf $(DESTDIR)/etc/sysctl.d/99-prime-gestures.conf
	install -m 0644 etc/udev/rules.d/70-prime-touch.rules $(DESTDIR)/etc/udev/rules.d/70-prime-touch.rules
	install -m 0755 etc/systemd/system-sleep/prime-gesture $(DESTDIR)/usr/lib/systemd/system-sleep/prime-gesture
	install -m 0644 etc/fstab $(DESTDIR)/etc/fstab
	install -m 0644 etc/systemd/system/primed.service $(DESTDIR)/etc/systemd/system/primed.service
	install -m 0644 etc/systemd/system/prime-dnsguard.service $(DESTDIR)/etc/systemd/system/prime-dnsguard.service
	install -m 0644 etc/systemd/system/prime-binderfs.service $(DESTDIR)/etc/systemd/system/prime-binderfs.service
	install -m 0644 etc/systemd/system/prime-waydroid.service $(DESTDIR)/etc/systemd/system/prime-waydroid.service
	install -m 0644 etc/systemd/system/prime-gesture.service $(DESTDIR)/etc/systemd/system/prime-gesture.service
	install -m 0644 etc/systemd/system/prime-backup.service $(DESTDIR)/etc/systemd/system/prime-backup.service
	install -m 0644 etc/systemd/system/prime-backup.timer $(DESTDIR)/etc/systemd/system/prime-backup.timer
	install -m 0644 etc/sysusers.d/prime.conf $(DESTDIR)$(LIBDIR)/sysusers.d/prime.conf
	install -m 0644 etc/tmpfiles.d/prime.conf $(DESTDIR)$(LIBDIR)/tmpfiles.d/prime.conf
	install -m 0644 share/resolv.conf.prime $(DESTDIR)/usr/share/prime/resolv.conf.prime
	@if [ -d share/prime/voices ]; then \
	    cp -R share/prime/voices $(DESTDIR)/usr/share/prime/; \
	    echo "  INSTALL offline voices"; \
	fi
	@for d in ringtones music sounds; do \
	    if [ -d share/prime/$$d ]; then \
	        install -d $(DESTDIR)/usr/share/prime/$$d; \
	        cp -R share/prime/$$d/. $(DESTDIR)/usr/share/prime/$$d/; \
	        echo "  INSTALL share/prime/$$d"; \
	    fi; \
	done
	@if [ -d share/prime/models ]; then \
	    install -d $(DESTDIR)/usr/share/prime/models; \
	    cp -R share/prime/models/. $(DESTDIR)/usr/share/prime/models/; \
	    echo "  INSTALL Prime AOS model registry"; \
	fi
	@if [ -d usr/bin ]; then \
	    install -d $(DESTDIR)$(PREFIX)/bin; \
	    		    install -m 0755 usr/bin/prime-voice-piper usr/bin/prime-voice-sherpa usr/bin/prime-voice-listen usr/bin/prime-gesture usr/bin/prime-backup usr/bin/prime-modem usr/bin/prime-call usr/bin/prime-nfc usr/bin/prime-cast usr/bin/prime-biometric usr/bin/prime-otg usr/bin/prime-stores usr/bin/prime-callrec usr/bin/prime-navvoice usr/bin/prime-gallery $(DESTDIR)$(PREFIX)/bin/; \
	    echo "  INSTALL voice runtime wrappers"; \
	fi
	@if [ -d usr/lib/prime/voice-runtime ]; then \
	    install -d $(DESTDIR)$(PREFIX)/lib/prime; \
	    cp -R usr/lib/prime/voice-runtime $(DESTDIR)$(PREFIX)/lib/prime/; \
	    chmod 0755 $(DESTDIR)$(PREFIX)/lib/prime/voice-runtime/x86_64/piper/piper \
	        $(DESTDIR)$(PREFIX)/lib/prime/voice-runtime/aarch64/piper/piper \
	        $(DESTDIR)$(PREFIX)/lib/prime/voice-runtime/x86_64/sherpa-onnx/sherpa-onnx-offline-tts \
	        $(DESTDIR)$(PREFIX)/lib/prime/voice-runtime/aarch64/sherpa-onnx/sherpa-onnx-offline-tts 2>/dev/null || true; \
	    echo "  INSTALL Piper and sherpa-onnx voice runtimes"; \
	fi

clean:
	rm -rf $(BUILD)
