TARGET = iphone:clang:latest:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
include $(THEOS)/makefiles/common.mk
TOOL_NAME = SP18ResponseTests
SP18ResponseTests_FILES = main.m ../SP18ResponseText.m
SP18ResponseTests_CFLAGS = -fobjc-arc -Wall -Wextra -I..
SP18ResponseTests_FRAMEWORKS = Foundation
SP18ResponseTests_INSTALL_PATH = /usr/libexec
include $(THEOS_MAKE_PATH)/tool.mk
