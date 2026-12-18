ARCHS = armv7
TARGET = iphone:clang:10.3:6.0
THEOS_PACKAGE_COMPRESS = gzip
_THEOS_PLATFORM_DPKG_DEB_COMPRESSION = gzip

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Music18
Music18_FILES = Tweak.xm
Music18_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
Music18_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore MediaPlayer Accelerate AVFoundation CoreMedia AudioToolbox

include $(THEOS_MAKE_PATH)/tweak.mk
