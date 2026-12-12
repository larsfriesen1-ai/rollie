export TARGET = iphone:clang:10.3:7.0
export ARCHS = armv7

export DEBUG = 0
export FINALPACKAGE = 1

include $(THEOS)/makefiles/common.mk

SUBPROJECTS += rollie

include $(THEOS_MAKE_PATH)/aggregate.mk
