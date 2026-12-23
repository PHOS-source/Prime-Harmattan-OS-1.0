################################################################################
#
# prime-system
#
# Prime OS shared libraries (libprime-*), the primed platform daemon,
# the prime-ctl client and the prime-dnsguard service.
#
################################################################################

PRIME_SYSTEM_VERSION = 1.0.0
PRIME_SYSTEM_SITE = $(BR2_EXTERNAL_PRIME_OS_PATH)/../system
PRIME_SYSTEM_SITE_METHOD = local
PRIME_SYSTEM_LICENSE = MIT

define PRIME_SYSTEM_BUILD_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D) \
		CC="$(TARGET_CC)" \
		CFLAGS="$(TARGET_CFLAGS)" \
		LDFLAGS="$(TARGET_LDFLAGS)" \
		all
endef

define PRIME_SYSTEM_INSTALL_TARGET_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D) \
		DESTDIR="$(TARGET_DIR)" \
		PREFIX=/usr \
		install
endef

$(eval $(generic-package))
