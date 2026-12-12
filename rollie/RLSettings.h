//
//  RLSettings.h
//  Rollie
//
//  Small plist-backed settings store. It deliberately avoids
//  NSUserDefaults because the tweak lives inside the Camera process and we
//  don't want to pollute com.apple.camera's preferences domain.
//

#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, RLFlashSetting) {
	RLFlashSettingOff = 0,
	RLFlashSettingAuto = 1,
	RLFlashSettingOn = 2
};

typedef NS_ENUM(NSInteger, RLCameraMode) {
	RLCameraModeVideo = 0,
	RLCameraModePhoto = 1,
	RLCameraModeSquare = 2,
	RLCameraModePanorama = 3,
	RLCameraModeQR = 4
};

@interface RLSettings : NSObject

+ (instancetype)sharedSettings;

@property (nonatomic, assign) BOOL scanSound;
@property (nonatomic, assign) BOOL vibrate;
@property (nonatomic, assign) BOOL grid;
@property (nonatomic, assign) BOOL hdrEnabled;
@property (nonatomic, assign) BOOL torch;
@property (nonatomic, assign) BOOL autoOpen;
@property (nonatomic, assign) BOOL saveHistory;
@property (nonatomic, assign) NSInteger timerSeconds;   /* 0, 3 or 10 */
@property (nonatomic, assign) NSInteger flashSetting;   /* RLFlashSetting */
@property (nonatomic, assign) NSInteger zoomPreset;     /* 0 = 1x, 1 = 2x, 2 = 3x */
@property (nonatomic, assign) NSInteger mode;           /* RLCameraMode */
@property (nonatomic, copy)   NSString *filterName;     /* CIFilter name or nil */

- (void)persist;

@end
