TARGET = iphone:clang:latest:15.0
ARCHS = arm64e
THEOS_PACKAGE_SCHEME = roothide

include $(THEOS)/makefiles/common.mk
TWEAK_NAME = SiriPlus18
SiriPlus18_FILES = Tweak.x SP18Settings.m SP18Client.m SP18AccountClient.m SP18ResponseText.m SP18WebAccountSession.m SP18TemporaryTurn.m
SiriPlus18_CFLAGS = -fobjc-arc -Wall -Wextra
SiriPlus18_FRAMEWORKS = Foundation UIKit WebKit
include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
