//
//  RLSettings.m
//

#import "RLSettings.h"

static NSString *const kRLPreferencesPath = @"/var/mobile/Library/Preferences/com.rollie.camqr.plist";

@implementation RLSettings {
	NSMutableDictionary *_storage;
}

+ (instancetype)sharedSettings {
	static RLSettings *settings = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		settings = [[RLSettings alloc] init];
	});
	return settings;
}

- (instancetype)init {
	self = [super init];
	if (self) {
		_storage = [[NSMutableDictionary alloc] init];
		NSDictionary *disk = [NSDictionary dictionaryWithContentsOfFile:kRLPreferencesPath];
		if ([disk isKindOfClass:[NSDictionary class]]) {
			[_storage addEntriesFromDictionary:disk];
		}
	}
	return self;
}

- (id)objectForKey:(NSString *)key fallback:(id)fallback {
	id value = [_storage objectForKey:key];
	return value ? value : fallback;
}

- (BOOL)boolForKey:(NSString *)key fallback:(BOOL)fallback {
	id value = [_storage objectForKey:key];
	return value ? [value boolValue] : fallback;
}

- (NSInteger)integerForKey:(NSString *)key fallback:(NSInteger)fallback {
	id value = [_storage objectForKey:key];
	return value ? [value integerValue] : fallback;
}

- (BOOL)scanSound {
	return [self boolForKey:@"ScanSound" fallback:YES];
}

- (void)setScanSound:(BOOL)value {
	[_storage setObject:@(value) forKey:@"ScanSound"];
}

- (BOOL)vibrate {
	return [self boolForKey:@"Vibrate" fallback:YES];
}

- (void)setVibrate:(BOOL)value {
	[_storage setObject:@(value) forKey:@"Vibrate"];
}

- (BOOL)grid {
	return [self boolForKey:@"Grid" fallback:NO];
}

- (void)setGrid:(BOOL)value {
	[_storage setObject:@(value) forKey:@"Grid"];
}

- (BOOL)hdrEnabled {
	return [self boolForKey:@"HDR" fallback:NO];
}

- (void)setHdrEnabled:(BOOL)value {
	[_storage setObject:@(value) forKey:@"HDR"];
}

- (BOOL)torch {
	return [self boolForKey:@"Torch" fallback:NO];
}

- (void)setTorch:(BOOL)value {
	[_storage setObject:@(value) forKey:@"Torch"];
}

- (BOOL)autoOpen {
	return [self boolForKey:@"AutoOpen" fallback:NO];
}

- (void)setAutoOpen:(BOOL)value {
	[_storage setObject:@(value) forKey:@"AutoOpen"];
}

- (BOOL)saveHistory {
	return [self boolForKey:@"SaveHistory" fallback:YES];
}

- (void)setSaveHistory:(BOOL)value {
	[_storage setObject:@(value) forKey:@"SaveHistory"];
}

- (NSInteger)timerSeconds {
	return [self integerForKey:@"Timer" fallback:0];
}

- (void)setTimerSeconds:(NSInteger)value {
	[_storage setObject:@(value) forKey:@"Timer"];
}

- (NSInteger)flashSetting {
	return [self integerForKey:@"Flash" fallback:RLFlashSettingOff];
}

- (void)setFlashSetting:(NSInteger)value {
	[_storage setObject:@(value) forKey:@"Flash"];
}

- (NSInteger)zoomPreset {
	return [self integerForKey:@"Zoom" fallback:0];
}

- (void)setZoomPreset:(NSInteger)value {
	[_storage setObject:@(value) forKey:@"Zoom"];
}

- (NSInteger)mode {
	return [self integerForKey:@"Mode" fallback:RLCameraModePhoto];
}

- (void)setMode:(NSInteger)value {
	[_storage setObject:@(value) forKey:@"Mode"];
}

- (NSString *)filterName {
	NSString *name = [_storage objectForKey:@"Filter"];
	return [name isKindOfClass:[NSString class]] ? name : nil;
}

- (void)setFilterName:(NSString *)value {
	if ([value length]) {
		[_storage setObject:value forKey:@"Filter"];
	} else {
		[_storage removeObjectForKey:@"Filter"];
	}
}

- (void)persist {
	NSString *directory = [kRLPreferencesPath stringByDeletingLastPathComponent];
	[[NSFileManager defaultManager] createDirectoryAtPath:directory
							  withIntermediateDirectories:YES
											   attributes:nil
													error:NULL];
	[_storage writeToFile:kRLPreferencesPath atomically:YES];
}

@end
