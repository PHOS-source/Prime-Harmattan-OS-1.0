# Prime Harmattan OS build Makefile (run on a Linux host with Android build tools)
# Target phones: Google Pixel (6-10) and Motorola Signature 27.
SHELL := /bin/bash
ROOT_DIR := $(shell pwd)
OUT_DIR := $(ROOT_DIR)/out

.PHONY: all build build-android build-dualboot fetch-kernel build-lists system install-system test-system test-firewall clean help

all: build

help:
	@echo "Prime Harmattan OS Build Targets (phones: Pixel, Motorola Signature 27):"
	@echo "  make fetch-kernel   - Resolve & download latest stable Linux kernel from kernel.org"
	@echo "  make build-lists    - Compile Prime Firewall domain & CIDR blocklists"
	@echo "  make build          - Build the ARM64 phone OS image (same as build-android)"
	@echo "  make build-android  - Build ARM64 phone kernel, rootfs, and initramfs"
	@echo "  make build-dualboot - Repack stock boot.img / init_boot.img with the Prime / Android menu"
	@echo "  make system         - Build Prime OS system libraries and services"
	@echo "  make install-system - Install them into /usr (run as root)"
	@echo "  make test-system    - Build and test primed + DNS guard (needs cc)"
	@echo "  make test-firewall  - Validate Unbound & nftables firewall rules"
	@echo "  make clean          - Remove build artifacts in out/"

fetch-kernel:
	@bash scripts/fetch-latest-kernel.sh

build-lists:
	@bash firewall/lists/build-lists.sh

system:
	@$(MAKE) -C system

install-system:
	@$(MAKE) -C system install

test-system:
	@bash tests/test-system.sh

build-android: build-lists
	@bash scripts/build-android.sh

build: build-android

build-dualboot:
	@bash scripts/build-dualboot-image.sh out/android/stock-boot.img

test-firewall: build-lists
	@bash tests/test-firewall.sh

clean:
	@rm -rf "$(OUT_DIR)"
