TARGET = iphone:clang:latest:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = roothide

include $(THEOS)/makefiles/common.mk

TOOL_NAME = SiriPlusRuntimeProbe
SiriPlusRuntimeProbe_FILES = main.m
SiriPlusRuntimeProbe_CFLAGS = -fobjc-arc -Wall -Wextra
SiriPlusRuntimeProbe_FRAMEWORKS = Foundation
SiriPlusRuntimeProbe_INSTALL_PATH = /usr/libexec
SiriPlusRuntimeProbe_CODESIGN_FLAGS = -S$(THEOS_PROJECT_DIR)/probe.entitlements

include $(THEOS_MAKE_PATH)/tool.mk
