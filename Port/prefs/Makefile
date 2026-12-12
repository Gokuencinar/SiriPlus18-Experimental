include $(THEOS)/makefiles/common.mk
BUNDLE_NAME = SiriPlus18Prefs
SiriPlus18Prefs_FILES = RootController.m ../SP18Settings.m
SiriPlus18Prefs_CFLAGS = -fobjc-arc -Wall -Wextra -I..
SiriPlus18Prefs_FRAMEWORKS = UIKit Foundation
SiriPlus18Prefs_LDFLAGS = -F$(THEOS_PROJECT_DIR)/prefs/Link
SiriPlus18Prefs_PRIVATE_FRAMEWORKS = Preferences
SiriPlus18Prefs_INSTALL_PATH = /Library/PreferenceBundles
SiriPlus18Prefs_RESOURCE_DIRS = Resources
include $(THEOS_MAKE_PATH)/bundle.mk
