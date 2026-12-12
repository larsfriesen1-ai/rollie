export TARGET = iphone:clang:10.3:7.0
export ARCHS = armv7

# Theos turns every warning into an error by default. Rollie builds clean,
# but this keeps things painless when building with a different toolchain.
export GO_EASY_ON_ME = 1

export DEBUG = 0
export FINALPACKAGE = 1

include $(THEOS)/makefiles/common.mk

SUBPROJECTS += rollie

include $(THEOS_MAKE_PATH)/aggregate.mk
