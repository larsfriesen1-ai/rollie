//
//  RLPresenter.m
//

#import "RLPresenter.h"
#import "RLChrome.h"
#import "RLScannerViewController.h"
#import "RLSettings.h"
#import "RLTheme.h"

static UIWindow *RLHostWindow = nil;
static RLPillButton *RLHostButton = nil;
static BOOL RLScannerVisible = NO;
static BOOL RLHintShown = NO;

@implementation RLPresenter

+ (instancetype)shared {
	static RLPresenter *presenter = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		presenter = [[RLPresenter alloc] init];
	});
	return presenter;
}

#pragma mark - Injection

- (void)attachToWindow:(UIWindow *)window {
	if (!window || RLScannerVisible) {
		return;
	}
	if (window.windowLevel != UIWindowLevelNormal) {
		return;
	}
	if (!window.rootViewController) {
		return;
	}
	if (window.bounds.size.width < 100.0f) {
		return;
	}

	/* The camera is portrait only; keep the pill next to the flash button. */
	if (RLHostButton) {
		if (RLHostButton.superview != window) {
			[RLHostButton removeFromSuperview];
			[window addSubview:RLHostButton];
		} else if (window.rootViewController.presentedViewController == nil) {
			/* Only float above the camera's own chrome, never above the
			   camera's modals (settings sheets, review, ...). */
			[window bringSubviewToFront:RLHostButton];
		}
		RLHostWindow = window;
		return;
	}

	RLHostWindow = window;

	RLPillButton *button = [RLPillButton buttonWithGlyph:@"qr" diameter:17.0f style:RLPillStyleCircleOutline];
	button.frame = CGRectMake(64.0f, 18.0f, 30.0f, 30.0f);
	[button addTarget:self action:@selector(qrButtonTapped) forControlEvents:UIControlEventTouchUpInside];

	UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self
																						   action:@selector(qrButtonHeld:)];
	longPress.minimumPressDuration = 0.55;
	[button addGestureRecognizer:longPress];

	[window addSubview:button];
	RLHostButton = button;

	/* Belt and braces: a two-finger double tap anywhere opens Rollie too. */
	UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
																		 action:@selector(doubleTapRecognized:)];
	tap.numberOfTouchesRequired = 2;
	tap.numberOfTapsRequired = 2;
	tap.cancelsTouchesInView = NO;
	[window addGestureRecognizer:tap];
}

- (void)qrButtonTapped {
	[[RLSettings sharedSettings] setMode:RLCameraModeQR];
	[[RLSettings sharedSettings] persist];
	[self presentScanner];
}

- (void)qrButtonHeld:(UILongPressGestureRecognizer *)recognizer {
	if (recognizer.state != UIGestureRecognizerStateBegan) {
		return;
	}
	[[RLSettings sharedSettings] setMode:RLCameraModePhoto];
	[[RLSettings sharedSettings] persist];
	[self presentScanner];
}

- (void)doubleTapRecognized:(UITapGestureRecognizer *)recognizer {
	if (recognizer.state != UIGestureRecognizerStateEnded) {
		return;
	}
	[self presentScanner];
}

#pragma mark - Presentation

- (void)presentScanner {
	if (RLScannerVisible) {
		return;
	}
	UIWindow *window = RLHostWindow ? RLHostWindow : [UIApplication sharedApplication].keyWindow;
	UIViewController *root = window.rootViewController;
	if (!root) {
		return;
	}
	while (root.presentedViewController) {
		root = root.presentedViewController;
	}
	if ([root isKindOfClass:[RLScannerViewController class]]) {
		return;
	}

	RLScannerViewController *scanner = [[RLScannerViewController alloc] initWithInitialMode:[[RLSettings sharedSettings] mode]];
	__weak RLPillButton *weakButton = RLHostButton;
	scanner.dismissHandler = ^{
		RLScannerVisible = NO;
		weakButton.hidden = NO;
		if (RLHostWindow) {
			[RLHostWindow bringSubviewToFront:weakButton];
		}
	};

	RLScannerVisible = YES;
	RLHostButton.hidden = YES;
	[root presentViewController:scanner animated:YES completion:^{
		if (!RLHintShown) {
			RLHintShown = YES;
			RLToast(@"Swipe down to close Rollie");
		}
	}];
}

@end
