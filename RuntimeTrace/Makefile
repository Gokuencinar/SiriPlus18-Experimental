TARGET = iphone:clang:latest:15.0
ARCHS = arm64e
THEOS_PACKAGE_SCHEME = roothide

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SiriPlus18Trace
SiriPlus18Trace_FILES = Tweak.x
SiriPlus18Trace_CFLAGS = -fobjc-arc -Wall -Wextra
SiriPlus18Trace_FRAMEWORKS = Foundation UIKit

include $(THEOS_MAKE_PATH)/tweak.mk
