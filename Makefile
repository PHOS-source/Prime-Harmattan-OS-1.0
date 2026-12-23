# Prime OS Build Makefile (run inside Linux / WSL2)
SHELL := /bin/bash
ROOT_DIR := $(shell pwd)
OUT_DIR := $(ROOT_DIR)/out
IMAGE_PATH := $(OUT_DIR)/prime-os.iso

.PHONY: all build build-android build-dualboot fetch-kernel build-lists system install-system test-system test-firewall run clean help

all: build

help:
	@echo "Prime OS Build Targets:"
	@echo "  make fetch-kernel   - Resolve & download latest stable Linux kernel from kernel.org"
	@echo "  make build-lists    - Compile Prime Firewall domain & CIDR blocklists"
	@echo "  make build          - Build x86_64 Prime OS kernel, rootfs, and bootable ISO"
	@echo "  make build-android  - Build ARM64 Android phone kernel, rootfs, and boot-prime-os.img"
	@echo "  make build-dualboot - Repack stock boot.img with Prime OS vs Android chooser menu"
	@echo "  make system         - Build Prime OS system libraries and services"
	@echo "  make install-system - Install them into /usr (run as root)"
	@echo "  make test-system    - Build and test primed + DNS guard (needs cc)"
	@echo "  make test-firewall  - Validate Unbound & nftables firewall rules"
	@echo "  make run            - Boot x86_64 Prime OS ISO in QEMU"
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

build: build-lists
	@bash scripts/build-os.sh

build-android: build-lists
	@bash scripts/build-android.sh

build-dualboot:
	@bash scripts/build-dualboot-image.sh out/android/stock-boot.img

test-firewall: build-lists
	@bash tests/test-firewall.sh

run:
	@bash scripts/run-qemu.sh "$(IMAGE_PATH)"

clean:
	@rm -rf "$(OUT_DIR)"
