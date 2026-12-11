TARGET = iphone:clang:latest:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = roothide
include $(THEOS)/makefiles/common.mk
TOOL_NAME = SP18WorkflowProbe
SP18WorkflowProbe_FILES = main.m
SP18WorkflowProbe_CFLAGS = -fobjc-arc -Wall -Wextra
SP18WorkflowProbe_FRAMEWORKS = Foundation
SP18WorkflowProbe_INSTALL_PATH = /usr/libexec
SP18WorkflowProbe_CODESIGN_FLAGS = -S$(THEOS_PROJECT_DIR)/probe.entitlements
include $(THEOS_MAKE_PATH)/tool.mk
