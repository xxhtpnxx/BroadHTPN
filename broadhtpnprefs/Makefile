TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = BroadHTPNPrefs
BroadHTPNPrefs_FILES = BHRootListController.m BHColorCell.m
BroadHTPNPrefs_FRAMEWORKS = UIKit
BroadHTPNPrefs_PRIVATE_FRAMEWORKS = Preferences
BroadHTPNPrefs_INSTALL_PATH = /Library/PreferenceBundles
BroadHTPNPrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk
