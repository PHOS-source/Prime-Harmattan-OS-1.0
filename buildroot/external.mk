# Prime OS External Buildroot Rules
include $(sort $(wildcard $(BR2_EXTERNAL_PRIME_OS_PATH)/package/*/*.mk))
