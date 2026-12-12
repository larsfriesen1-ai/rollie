//
//  RLDownloadManager.m
//

#import "RLDownloadManager.h"
#import "RLTheme.h"
#import <UIKit/UIKit.h>

static NSString *RLTopViewController(void) {
	UIViewController *root = [UIApplication sharedApplication].keyWindow.rootViewController;
	while (root.presentedViewController) {
		root = root.presentedViewController;
	}
	if ([root isKindOfClass:[UINavigationController class]]) {
		root = [(UINavigationController *)root topViewController];
	}
	return root;
}

#pragma mark - HUD

@interface RLDownloadHUD : UIView {
	UILabel *_titleLabel;
	UILabel *_detailLabel;
	UIProgressView *_progressView;
}
- (void)showWithTitle:(NSString *)title;
- (void)updateProgress:(CGFloat)progress detail:(NSString *)detail;
- (void)finishWithMessage:(NSString *)message;
@end

@implementation RLDownloadHUD

- (instancetype)initWithFrame:(CGRect)frame {
	self = [super initWithFrame:frame];
	if (self) {
		self.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.86f];
		self.layer.cornerRadius = 12.0f;
		self.layer.masksToBounds = YES;

		_titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
		_titleLabel.textColor = [UIColor whiteColor];
		_titleLabel.font = RLFontMedium(13.0f);
		_titleLabel.textAlignment = NSTextAlignmentCenter;
		_titleLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
		[self addSubview:_titleLabel];

		_detailLabel = [[UILabel alloc] initWithFrame:CGRectZero];
		_detailLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.6f];
		_detailLabel.font = RLFontRegular(11.0f);
		_detailLabel.textAlignment = NSTextAlignmentCenter;
		[self addSubview:_detailLabel];

		_progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
		_progressView.progressTintColor = RLAccentYellow();
		_progressView.trackTintColor = [UIColor colorWithWhite:1.0f alpha:0.22f];
		[self addSubview:_progressView];
	}
	return self;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat width = self.bounds.size.width;
	_titleLabel.frame = CGRectMake(12.0f, 10.0f, width - 24.0f, 16.0f);
	_progressView.frame = CGRectMake(16.0f, 32.0f, width - 32.0f, 4.0f);
	_detailLabel.frame = CGRectMake(12.0f, 44.0f, width - 24.0f, 14.0f);
}

- (void)showWithTitle:(NSString *)title {
	UIWindow *window = [UIApplication sharedApplication].keyWindow;
	if (!window) {
		return;
	}
	_titleLabel.text = title;
	_detailLabel.text = @"Starting\u2026";
	_progressView.progress = 0.0f;
	self.frame = CGRectMake(0, 0, 250.0f, 68.0f);
	self.center = CGPointMake(window.bounds.size.width / 2.0f, window.bounds.size.height / 2.0f);
	[window addSubview:self];
	self.alpha = 0.0f;
	[UIView animateWithDuration:0.15 animations:^{
		self.alpha = 1.0f;
	}];
	[self setNeedsLayout];
}

- (void)updateProgress:(CGFloat)progress detail:(NSString *)detail {
	_progressView.progress = (float)MAX(0.0, MIN(1.0, progress));
	_detailLabel.text = detail;
}

- (void)finishWithMessage:(NSString *)message {
	_detailLabel.text = message;
	_progressView.progress = 1.0f;
	[UIView animateWithDuration:0.3 delay:0.6 options:0 animations:^{
		self.alpha = 0.0f;
	} completion:^(BOOL finished) {
		[self removeFromSuperview];
	}];
}

@end

#pragma mark - Download manager

@interface RLDownloadManager () <NSURLSessionDownloadDelegate, UIAlertViewDelegate>
@end

@implementation RLDownloadManager {
	NSURLSession *_session;
	NSMutableDictionary *_taskInfo;
	RLDownloadHUD *_hud;
	NSString *_alertPath;
}

+ (instancetype)sharedManager {
	static RLDownloadManager *manager = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		manager = [[RLDownloadManager alloc] init];
	});
	return manager;
}

- (instancetype)init {
	self = [super init];
	if (self) {
		_taskInfo = [[NSMutableDictionary alloc] init];
		NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration defaultSessionConfiguration];
		configuration.timeoutIntervalForRequest = 30.0;
		configuration.timeoutIntervalForResource = 60.0 * 30.0;
		_session = [NSURLSession sessionWithConfiguration:configuration delegate:self delegateQueue:[NSOperationQueue mainQueue]];
	}
	return self;
}

+ (NSString *)downloadsDirectory {
	NSString *preferred = @"/var/mobile/Media/Rollie/Downloads";
	NSFileManager *manager = [NSFileManager defaultManager];
	NSError *error = nil;
	if (![manager fileExistsAtPath:preferred]) {
		[manager createDirectoryAtPath:preferred withIntermediateDirectories:YES attributes:nil error:&error];
	}
	if ([manager isWritableFileAtPath:preferred]) {
		return preferred;
	}

	NSString *documents = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
	NSString *fallback = [documents stringByAppendingPathComponent:@"Downloads"];
	[manager createDirectoryAtPath:fallback withIntermediateDirectories:YES attributes:nil error:NULL];
	return fallback;
}

- (NSString *)sanitizedNameFromString:(NSString *)name {
	NSString *clean = [name lastPathComponent];
	clean = [clean stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
	clean = [clean stringByReplacingOccurrencesOfString:@":" withString:@"_"];
	if (![clean length]) {
		clean = @"download";
	}
	return clean;
}

- (NSString *)uniquePathForName:(NSString *)name inDirectory:(NSString *)directory {
	NSString *base = [name stringByDeletingPathExtension];
	NSString *extension = [name pathExtension];
	NSString *candidate = [directory stringByAppendingPathComponent:name];
	NSInteger counter = 1;
	while ([[NSFileManager defaultManager] fileExistsAtPath:candidate]) {
		NSString *numbered = [NSString stringWithFormat:@"%@-%ld", base, (long)counter];
		if ([extension length]) {
			numbered = [numbered stringByAppendingPathExtension:extension];
		}
		candidate = [directory stringByAppendingPathComponent:numbered];
		counter++;
	}
	return candidate;
}

- (void)startTaskForURLString:(NSString *)urlString
					suggestedName:(NSString *)name
					   completion:(void (^)(NSString *, NSError *))completion
					 interactive:(BOOL)interactive {
	NSString *trimmed = [urlString stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	NSURL *url = [NSURL URLWithString:trimmed];
	if (!url) {
		url = [NSURL URLWithString:[trimmed stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding]];
	}
	if (!url || ![[url scheme] length]) {
		if (completion) {
			completion(nil, [NSError errorWithDomain:@"com.rollie.camqr" code:1 userInfo:@{NSLocalizedDescriptionKey: @"That link isn't a URL."}]);
		}
		return;
	}

	NSString *resolvedName = [self sanitizedNameFromString:([name length] ? name : RLFileNameFromURL(url, @"download"))];
	NSString *destination = [self uniquePathForName:resolvedName inDirectory:[RLDownloadManager downloadsDirectory]];

	NSMutableDictionary *info = [NSMutableDictionary dictionary];
	[info setObject:destination forKey:@"destination"];
	if (completion) {
		[info setObject:[completion copy] forKey:@"completion"];
	}
	[info setObject:@(interactive) forKey:@"interactive"];

	NSURLSessionDownloadTask *task = [_session downloadTaskWithURL:url];
	[_taskInfo setObject:info forKey:@([[task taskIdentifier] description])];
	[task resume];

	if (interactive) {
		_hud = [[RLDownloadHUD alloc] initWithFrame:CGRectZero];
		[_hud showWithTitle:resolvedName];
	}
}

- (void)downloadURLString:(NSString *)urlString suggestedName:(NSString *)name {
	[self startTaskForURLString:urlString suggestedName:name completion:nil interactive:YES];
}

- (void)downloadURLString:(NSString *)urlString
			suggestedName:(NSString *)name
			   completion:(void (^)(NSString *, NSError *))completion {
	[self startTaskForURLString:urlString suggestedName:name completion:completion interactive:NO];
}

- (void)downloadImageAndSave:(NSString *)urlString {
	[self startTaskForURLString:urlString suggestedName:@"image.jpg" completion:^(NSString *path, NSError *error) {
		if (error || !path) {
			RLToast(@"Couldn't save the image");
			return;
		}
		UIImage *image = [UIImage imageWithContentsOfFile:path];
		if (!image) {
			RLToast(@"That file isn't an image");
			return;
		}
		UIImageWriteToSavedPhotosAlbum(image, nil, NULL, NULL);
		RLToast(@"Saved to Camera Roll");
	} interactive:NO];
}

#pragma mark - NSURLSession

- (void)URLSession:(NSURLSession *)session
	  downloadTask:(NSURLSessionDownloadTask *)downloadTask
	 didWriteData:(int64_t)bytesWritten
totalBytesWritten:(int64_t)totalBytesWritten
totalBytesExpectedToWrite:(int64_t)totalBytesExpectedToWrite {
	NSDictionary *info = [_taskInfo objectForKey:@([[downloadTask taskIdentifier] description])];
	if (!info || ![info objectForKey:@"completion"]) {
		if (_hud && totalBytesExpectedToWrite > 0) {
			CGFloat progress = (CGFloat)totalBytesWritten / (CGFloat)totalBytesExpectedToWrite;
			NSString *detail = [NSString stringWithFormat:@"%.0f%% \u00b7 %@ of %@",
								progress * 100.0f,
								[self formattedSize:totalBytesWritten],
								[self formattedSize:totalBytesExpectedToWrite]];
			[_hud updateProgress:progress detail:detail];
		}
	}
}

- (NSString *)formattedSize:(long long)bytes {
	if (bytes > 1024 * 1024) {
		return [NSString stringWithFormat:@"%.1f MB", (double)bytes / (1024.0 * 1024.0)];
	}
	if (bytes > 1024) {
		return [NSString stringWithFormat:@"%.0f KB", (double)bytes / 1024.0];
	}
	return [NSString stringWithFormat:@"%lld B", bytes];
}

- (void)URLSession:(NSURLSession *)session
	  downloadTask:(NSURLSessionDownloadTask *)downloadTask
didFinishDownloadingToURL:(NSURL *)location {
	NSString *key = @([[downloadTask taskIdentifier] description]);
	NSMutableDictionary *info = [_taskInfo objectForKey:key];
	if (!info) {
		return;
	}
	NSString *destination = [info objectForKey:@"destination"];
	NSError *error = nil;
	[[NSFileManager defaultManager] removeItemAtPath:destination error:NULL];
	if (![[NSFileManager defaultManager] moveItemAtPath:[location path] toPath:destination error:&error]) {
		NSData *data = [NSData dataWithContentsOfFile:[location path]];
		if (data) {
			[data writeToFile:destination atomically:YES];
			error = nil;
		}
	}
	if (error) {
		[info setObject:error forKey:@"error"];
	} else {
		[info setObject:destination forKey:@"savedPath"];
	}
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
	NSString *key = @([[task taskIdentifier] description]);
	NSMutableDictionary *info = [_taskInfo objectForKey:key];
	if (!info) {
		return;
	}
	[_taskInfo removeObjectForKey:key];

	NSString *savedPath = [info objectForKey:@"savedPath"];
	NSError *storedError = [info objectForKey:@"error"];
	NSError *finalError = error ? error : storedError;
	BOOL interactive = [[info objectForKey:@"interactive"] boolValue];
	void (^completion)(NSString *, NSError *) = [info objectForKey:@"completion"];

	if (finalError || !savedPath) {
		if (interactive) {
			[_hud finishWithMessage:@"Failed"];
		}
		if (completion) {
			completion(nil, finalError ? finalError : [NSError errorWithDomain:@"com.rollie.camqr" code:2 userInfo:@{NSLocalizedDescriptionKey: @"The download didn't finish."}]);
		}
		return;
	}

	if (interactive) {
		[_hud finishWithMessage:@"Saved"];
	}

	if (completion) {
		completion(savedPath, nil);
	}

	if (interactive) {
		_alertPath = savedPath;
		NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:savedPath error:NULL];
		NSString *size = [self formattedSize:[[attributes objectForKey:NSFileSize] longLongValue]];
		NSString *message = [NSString stringWithFormat:@"%@\n\n%@ \u00b7 %@", savedPath, size,
							 [savedPath stringByDeletingLastPathComponent]];
		UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Download Complete"
														message:message
													   delegate:self
											  cancelButtonTitle:@"Done"
											  otherButtonTitles:@"Share\u2026", nil];
		[alert show];
	}
}

#pragma mark - UIAlertViewDelegate

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
	if (buttonIndex == 1 && [_alertPath length]) {
		NSURL *fileURL = [NSURL fileURLWithPath:_alertPath];
		UIActivityViewController *controller = [[UIActivityViewController alloc] initWithActivityItems:@[fileURL] applicationActivities:nil];
		UIViewController *presenter = RLTopViewController();
		if (presenter) {
			[presenter presentViewController:controller animated:YES completion:nil];
		}
	}
}

@end
