include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Rollie
Rollie_FILES = Tweak.xm \
	RLTheme.m \
	RLSettings.m \
	RLHistoryStore.m \
	RLLinkParser.m \
	RLDownloadManager.m \
	RLChrome.m \
	RLResultViewController.m \
	RLScannerViewController.m \
	RLPresenter.m

Rollie_FRAMEWORKS = UIKit Foundation AVFoundation AssetsLibrary CoreMedia CoreVideo CoreImage QuartzCore CoreGraphics AudioToolbox

Rollie_LDFLAGS = -Wl,-undefined,dynamic_lookup

Rollie_CFLAGS = -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused-parameter

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 Camera 2>/dev/null || true"
