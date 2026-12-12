//
//  RLScannerViewController.m
//  Rollie
//

#import "RLScannerViewController.h"
#import "RLChrome.h"
#import "RLDownloadManager.h"
#import "RLHistoryStore.h"
#import "RLLinkParser.h"
#import "RLResultViewController.h"
#import "RLSettings.h"
#import "RLTheme.h"

#import <AVFoundation/AVFoundation.h>
#import <AssetsLibrary/AssetsLibrary.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreImage/CoreImage.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <QuartzCore/QuartzCore.h>
#import <math.h>
#import <dlfcn.h>

/* CIDetectorTypeQRCode and CIQRCodeFeature only exist from iOS 8, while our
   deployment target is 7.0. Resolve them at runtime so the tweak never
   touches a NULL weak symbol on iOS 7.1.2. */
static NSString *RLQRDetectorType(void) {
	static NSString *type = nil;
	static BOOL resolved = NO;
	if (!resolved) {
		resolved = YES;
		void *symbol = dlsym(RTLD_DEFAULT, "CIDetectorTypeQRCode");
		if (symbol) {
			NSString *__unsafe_unretained *value = (NSString *__unsafe_unretained *)symbol;
			if (*value) {
				type = *value;
			}
		}
	}
	return type;
}

static Class RLQRCodeFeatureClass(void) {
	static Class cls = Nil;
	static BOOL resolved = NO;
	if (!resolved) {
		resolved = YES;
		cls = NSClassFromString(@"CIQRCodeFeature");
	}
	return cls;
}

static const CGFloat kRLBottomBarHeight = 112.0f;
static const CGFloat kRLShutterSize = 66.0f;
static const CGFloat kRLTopRowY = 18.0f;
static const NSTimeInterval kRLRescanCooldown = 3.0;

@interface RLScannerViewController () <AVCaptureMetadataOutputObjectsDelegate,
									   AVCaptureVideoDataOutputSampleBufferDelegate,
									   AVCaptureFileOutputRecordingDelegate,
									   UIAlertViewDelegate>
@end

@interface RLScannerViewController (Private)
- (void)buildTopBarChrome;
- (void)buildBottomBarChrome;
- (void)buildOptionsPanel;
- (void)refreshOptionButtons;
- (AVCaptureDevice *)deviceAtPosition:(AVCaptureDevicePosition)position;
- (void)buildSessionIfNeeded;
- (void)configureOutputsForMode:(NSInteger)mode;
- (void)installFallbackVideoOutput;
- (void)startSession;
- (void)stopSession;
- (void)applicationDidBecomeActive;
- (void)sessionRuntimeError:(NSNotification *)notification;
- (void)updatePreviewMirroring;
- (void)switchToMode:(NSInteger)mode;
- (void)toggleFlashOrTorch;
- (void)toggleTorch;
- (void)updateFlashAppearance;
- (void)updateHDRAppearance;
- (void)toggleHDR;
- (void)setZoomPreset:(NSInteger)preset;
- (void)applyZoomPreset:(NSInteger)preset;
- (void)toggleOptions;
- (void)optionTapped:(RLPillButton *)button;
- (void)showFilters;
- (void)shutterTapped;
- (void)runCountdownFrom:(NSInteger)seconds completion:(void (^)(void))completion;
- (void)flashScreen;
- (BOOL)shouldAcceptPayload:(NSString *)payload;
- (void)captureStill;
- (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo;
- (void)playShutterSound;
- (UIImage *)processedImageFromImage:(UIImage *)image square:(BOOL)square;
- (NSString *)decodeQRFromImage:(UIImage *)image;
- (void)toggleRecording;
- (void)flipCamera;
- (void)showDetectionRect:(CGRect)rect payload:(NSString *)payload;
- (void)hideDetection;
- (void)handlePayload:(NSString *)payload;
- (void)presentResultForLink:(RLLink *)link;
- (void)thumbnailTapped;
- (void)handlePanToClose:(UIPanGestureRecognizer *)recognizer;
- (void)closeScanner;
- (void)applyStoredFlashMode;
- (void)handleTapToFocus:(UITapGestureRecognizer *)recognizer;
@end

@implementation RLScannerViewController {
	AVCaptureSession *_session;
	AVCaptureDevice *_device;
	AVCaptureDeviceInput *_input;
	AVCaptureVideoPreviewLayer *_previewLayer;
	AVCaptureMetadataOutput *_metadataOutput;
	AVCaptureStillImageOutput *_stillOutput;
	AVCaptureMovieFileOutput *_movieOutput;
	AVCaptureVideoDataOutput *_videoOutput;

	UIView *_previewContainer;
	UIView *_topBar;
	CAGradientLayer *_topGradient;
	UIView *_bottomBar;
	RLPillButton *_flashButton;
	UIButton *_chevronButton;
	RLPillButton *_hdrButton;
	RLPillButton *_filtersButton;
	RLShutterButton *_shutterButton;
	RLPillButton *_flipButton;
	RLModeDial *_modeDial;
	RLZoomPill *_zoomPill;
	RLThumbnailButton *_thumbnailButton;
	RLGridOverlayView *_gridView;
	UIView *_detectOverlay;
	CAShapeLayer *_detectShape;
	UILabel *_payloadChip;
	UILabel *_countdownLabel;
	UIView *_flashView;

	RLPanelView *_optionsPanel;
	NSMutableArray *_optionButtons;

	NSInteger _mode;
	NSInteger _zoomPreset;
	AVCaptureDevicePosition _position;
	BOOL _scanPaused;
	BOOL _resultPresented;
	BOOL _recording;
	BOOL _sessionBuilt;
	NSString *_lastPayload;
	CFTimeInterval _lastPayloadTime;
	NSString *_lastSeenPayload;
	CFTimeInterval _lastSeenTime;
	UIImage *_lastCapture;

	CIDetector *_fallbackDetector;
	CFTimeInterval _lastFallbackScan;
}

#pragma mark - Lifecycle

- (instancetype)initWithInitialMode:(NSInteger)mode {
	self = [super initWithNibName:nil bundle:nil];
	if (self) {
		_mode = (mode >= RLCameraModeVideo && mode <= RLCameraModeQR) ? mode : RLCameraModeQR;
		_zoomPreset = [[RLSettings sharedSettings] zoomPreset];
		_position = AVCaptureDevicePositionBack;
		self.modalPresentationStyle = UIModalPresentationFullScreen;
		self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];

	self.view.backgroundColor = [UIColor blackColor];

	_previewContainer = [[UIView alloc] initWithFrame:CGRectZero];
	_previewContainer.backgroundColor = [UIColor blackColor];
	_previewContainer.clipsToBounds = YES;
	[self.view addSubview:_previewContainer];

	_previewLayer = [AVCaptureVideoPreviewLayer layerWithSession:nil];
	_previewLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
	[_previewContainer.layer addSublayer:_previewLayer];

	_gridView = [[RLGridOverlayView alloc] initWithFrame:CGRectZero];
	_gridView.hidden = ![[RLSettings sharedSettings] grid];
	[_previewContainer addSubview:_gridView];

	_detectOverlay = [[UIView alloc] initWithFrame:CGRectZero];
	_detectOverlay.userInteractionEnabled = NO;
	_detectOverlay.backgroundColor = [UIColor clearColor];
	[_previewContainer addSubview:_detectOverlay];

	_detectShape = [CAShapeLayer layer];
	_detectShape.fillColor = [[RLAccentYellow() colorWithAlphaComponent:0.10f] CGColor];
	_detectShape.strokeColor = [RLAccentYellow() CGColor];
	_detectShape.lineWidth = 3.0f;
	_detectShape.opacity = 0.0f;
	[_detectOverlay.layer addSublayer:_detectShape];

	_payloadChip = [[UILabel alloc] initWithFrame:CGRectZero];
	_payloadChip.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.72f];
	_payloadChip.textColor = [UIColor whiteColor];
	_payloadChip.font = RLFontMedium(12.0f);
	_payloadChip.textAlignment = NSTextAlignmentCenter;
	_payloadChip.numberOfLines = 2;
	_payloadChip.layer.cornerRadius = 8.0f;
	_payloadChip.layer.masksToBounds = YES;
	_payloadChip.alpha = 0.0f;
	[_previewContainer addSubview:_payloadChip];

	[self buildTopBarChrome];
	[self buildBottomBarChrome];
	[self buildOptionsPanel];

	UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanToClose:)];
	pan.cancelsTouchesInView = NO;
	[self.view addGestureRecognizer:pan];

	UITapGestureRecognizer *tapToFocus = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTapToFocus:)];
	tapToFocus.cancelsTouchesInView = NO;
	[_previewContainer addGestureRecognizer:tapToFocus];

	_countdownLabel = [[UILabel alloc] initWithFrame:CGRectZero];
	_countdownLabel.textColor = [UIColor whiteColor];
	_countdownLabel.font = RLFontRegular(96.0f);
	_countdownLabel.textAlignment = NSTextAlignmentCenter;
	_countdownLabel.hidden = YES;
	[self.view addSubview:_countdownLabel];

	_flashView = [[UIView alloc] initWithFrame:CGRectZero];
	_flashView.backgroundColor = [UIColor whiteColor];
	_flashView.alpha = 0.0f;
	_flashView.userInteractionEnabled = NO;
	[self.view addSubview:_flashView];

	[[NSNotificationCenter defaultCenter] addObserver:self
											 selector:@selector(applicationDidBecomeActive)
												 name:UIApplicationDidBecomeActiveNotification
											   object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self
											 selector:@selector(sessionRuntimeError:)
												 name:AVCaptureSessionRuntimeErrorNotification
											   object:nil];

	if (RLQRDetectorType()) {
		_fallbackDetector = [CIDetector detectorOfType:RLQRDetectorType()
											   context:nil
											   options:@{CIDetectorAccuracy: CIDetectorAccuracyHigh}];
	}

	_modeDial.selectedIndex = _mode;
	_shutterButton.videoMode = (_mode == RLCameraModeVideo);
	[self applyZoomPreset:_zoomPreset];
	[self updateFlashAppearance];
	[self updateHDRAppearance];
	_filtersButton.active = [[[RLSettings sharedSettings] filterName] length] > 0;
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[UIApplication sharedApplication].idleTimerDisabled = YES;
	[self buildSessionIfNeeded];
	[self startSession];
}

- (void)viewDidDisappear:(BOOL)animated {
	[super viewDidDisappear:animated];
	[UIApplication sharedApplication].idleTimerDisabled = NO;
	[self stopSession];
}

- (void)dealloc {
	[[NSNotificationCenter defaultCenter] removeObserver:self];
	[_session stopRunning];
}

- (BOOL)prefersStatusBarHidden {
	return YES;
}

- (BOOL)shouldAutorotate {
	return NO;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
	return UIInterfaceOrientationMaskPortrait;
}

#pragma mark - Layout

- (void)viewDidLayoutSubviews {
	[super viewDidLayoutSubviews];

	CGRect bounds = self.view.bounds;
	CGFloat width = bounds.size.width;
	CGFloat height = bounds.size.height;

	CGFloat barHeight = kRLBottomBarHeight;
	_previewContainer.frame = CGRectMake(0.0f, 0.0f, width, height - barHeight);
	_topBar.frame = CGRectMake(0.0f, 0.0f, width, 92.0f);

	[CATransaction begin];
	[CATransaction setDisableActions:YES];
	_previewLayer.frame = _previewContainer.bounds;
	_topGradient.frame = _topBar.bounds;
	[CATransaction commit];

	_gridView.frame = _previewContainer.bounds;
	_detectOverlay.frame = _previewContainer.bounds;

	_flashButton.frame = CGRectMake(12.0f, kRLTopRowY, 32.0f, 32.0f);
	_filtersButton.frame = CGRectMake(width - 12.0f - 32.0f, kRLTopRowY, 32.0f, 32.0f);
	_hdrButton.frame = CGRectMake(CGRectGetMinX(_filtersButton.frame) - 6.0f - 48.0f, kRLTopRowY + 2.0f, 48.0f, 28.0f);
	_chevronButton.frame = CGRectMake((width - 44.0f) / 2.0f, kRLTopRowY - 2.0f, 44.0f, 28.0f);

	_bottomBar.frame = CGRectMake(0.0f, height - barHeight, width, barHeight);
	_modeDial.frame = CGRectMake(0.0f, height - barHeight + 4.0f, width, 22.0f);

	CGFloat zoomWidth = 34.0f * 3.0f + 8.0f;
	_zoomPill.frame = CGRectMake(floorf((float)((width - zoomWidth) / 2.0f)),
								 height - barHeight - 30.0f,
								 zoomWidth, 26.0f);

	_shutterButton.frame = CGRectMake((width - kRLShutterSize) / 2.0f,
									  height - 8.0f - kRLShutterSize,
									  kRLShutterSize, kRLShutterSize);
	_thumbnailButton.frame = CGRectMake(14.0f, height - 62.0f, 38.0f, 38.0f);
	_flipButton.frame = CGRectMake(width - 14.0f - 38.0f, height - 62.0f, 38.0f, 38.0f);

	_countdownLabel.frame = _previewContainer.bounds;
	_flashView.frame = bounds;
	_optionsPanel.frame = CGRectMake(12.0f, 60.0f, width - 24.0f, 250.0f);
}

#pragma mark - Chrome

- (void)buildTopBarChrome {
	CGFloat width = [UIScreen mainScreen].bounds.size.width;

	_topBar = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, width, 92.0f)];
	_topBar.userInteractionEnabled = YES;
	_topBar.backgroundColor = [UIColor clearColor];
	_topGradient = [CAGradientLayer layer];
	_topGradient.frame = _topBar.bounds;
	_topGradient.colors = @[
		(id)[UIColor colorWithWhite:0.0f alpha:0.68f].CGColor,
		(id)[UIColor colorWithWhite:0.0f alpha:0.34f].CGColor,
		(id)[UIColor colorWithWhite:0.0f alpha:0.0f].CGColor
	];
	_topGradient.locations = @[@0.0, @0.45, @1.0];
	[_topBar.layer addSublayer:_topGradient];
	[self.view addSubview:_topBar];

	_flashButton = [RLPillButton buttonWithGlyph:@"bolt-off" diameter:17.0f style:RLPillStyleCircleFilled];
	[_flashButton addTarget:self action:@selector(toggleFlashOrTorch) forControlEvents:UIControlEventTouchUpInside];
	[_topBar addSubview:_flashButton];

	_chevronButton = [UIButton buttonWithType:UIButtonTypeCustom];
	[_chevronButton setImage:RLGlyph(@"chevron-up", CGSizeMake(26.0f, 12.0f), [UIColor colorWithWhite:1.0f alpha:0.9f])
					forState:UIControlStateNormal];
	[_chevronButton addTarget:self action:@selector(toggleOptions) forControlEvents:UIControlEventTouchUpInside];
	[_topBar addSubview:_chevronButton];

	_hdrButton = [RLPillButton buttonWithText:@"HDR" style:RLPillStyleCapsule];
	[_hdrButton addTarget:self action:@selector(toggleHDR) forControlEvents:UIControlEventTouchUpInside];
	[_topBar addSubview:_hdrButton];

	_filtersButton = [RLPillButton buttonWithGlyph:@"filters" diameter:19.0f style:RLPillStyleCircleOutline];
	[_filtersButton addTarget:self action:@selector(showFilters) forControlEvents:UIControlEventTouchUpInside];
	[_topBar addSubview:_filtersButton];
}

- (void)buildBottomBarChrome {
	_bottomBar = [[UIView alloc] initWithFrame:CGRectZero];
	_bottomBar.backgroundColor = [UIColor blackColor];
	[self.view addSubview:_bottomBar];

	_modeDial = [[RLModeDial alloc] initWithTitles:@[@"Video", @"Photo", @"Square", @"Pano", @"QR"]];
	_modeDial.selectedIndex = _mode;
	__weak RLScannerViewController *weakSelf = self;
	_modeDial.selectionHandler = ^(NSInteger index) {
		[weakSelf switchToMode:index];
	};
	[_bottomBar addSubview:_modeDial];

	_zoomPill = [[RLZoomPill alloc] initWithTitles:@[@"1x", @"2x", @"3x"]];
	_zoomPill.selectedIndex = _zoomPreset;
	_zoomPill.selectionHandler = ^(NSInteger index) {
		[weakSelf setZoomPreset:index];
	};
	[self.view addSubview:_zoomPill];

	_shutterButton = [[RLShutterButton alloc] initWithFrame:CGRectZero];
	[_shutterButton addTarget:self action:@selector(shutterTapped) forControlEvents:UIControlEventTouchUpInside];
	[self.view addSubview:_shutterButton];

	_thumbnailButton = [[RLThumbnailButton alloc] initWithFrame:CGRectZero];
	[_thumbnailButton addTarget:self action:@selector(thumbnailTapped) forControlEvents:UIControlEventTouchUpInside];
	[self.view addSubview:_thumbnailButton];

	_flipButton = [RLPillButton buttonWithGlyph:@"flip" diameter:21.0f style:RLPillStyleCircleFilled];
	_flipButton.frame = CGRectMake(0.0f, 0.0f, 38.0f, 38.0f);
	[_flipButton addTarget:self action:@selector(flipCamera) forControlEvents:UIControlEventTouchUpInside];
	[self.view addSubview:_flipButton];
}

- (void)buildOptionsPanel {
	_optionsPanel = [[RLPanelView alloc] initWithFrame:CGRectZero];
	_optionsPanel.alpha = 0.0f;
	_optionsPanel.hidden = YES;
	[self.view addSubview:_optionsPanel];

	_optionButtons = [[NSMutableArray alloc] init];

	NSArray *rowTitles = @[@"Grid", @"Timer", @"HDR", @"Sound", @"Auto-Open"];
	NSArray *rowOptions = @[
		@[@"Off", @"On"],
		@[@"Off", @"3s", @"10s"],
		@[@"Off", @"On"],
		@[@"Off", @"On"],
		@[@"Off", @"On"]
	];

	CGFloat rowHeight = 38.0f;
	CGFloat y = 8.0f;
	for (NSUInteger row = 0; row < [rowTitles count]; row++) {
		UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(14.0f, y, 92.0f, rowHeight)];
		title.text = [rowTitles objectAtIndex:row];
		title.font = RLFontRegular(14.0f);
		title.textColor = [UIColor colorWithWhite:1.0f alpha:0.82f];
		title.backgroundColor = [UIColor clearColor];
		[_optionsPanel addSubview:title];

		NSArray *options = [rowOptions objectAtIndex:row];
		CGFloat buttonWidth = (row == 1) ? 46.0f : 52.0f;
		CGFloat x = 106.0f;
		for (NSUInteger i = 0; i < [options count]; i++) {
			RLPillButton *button = [RLPillButton buttonWithText:[options objectAtIndex:i] style:RLPillStyleCapsule];
			button.frame = CGRectMake(x + (CGFloat)i * (buttonWidth + 6.0f), y + 7.0f, buttonWidth, 24.0f);
			button.tag = (NSInteger)(row * 10 + i);
			button.titleLabel.font = RLFontMedium(11.0f);
			[button addTarget:self action:@selector(optionTapped:) forControlEvents:UIControlEventTouchUpInside];
			[_optionsPanel addSubview:button];
			[_optionButtons addObject:button];
		}
		y += rowHeight;
	}

	RLPillButton *closeButton = [RLPillButton buttonWithText:@"Close Rollie" style:RLPillStyleCapsule];
	closeButton.frame = CGRectMake(106.0f, y + 4.0f, 116.0f, 26.0f);
	closeButton.tag = 50;
	closeButton.titleLabel.font = RLFontMedium(11.0f);
	[closeButton addTarget:self action:@selector(optionTapped:) forControlEvents:UIControlEventTouchUpInside];
	[_optionsPanel addSubview:closeButton];
	[_optionButtons addObject:closeButton];

	[self refreshOptionButtons];
}

- (void)refreshOptionButtons {
	RLSettings *settings = [RLSettings sharedSettings];
	NSInteger values[5] = {settings.grid ? 1 : 0,
						   settings.timerSeconds == 10 ? 2 : (settings.timerSeconds == 3 ? 1 : 0),
						   settings.hdrEnabled ? 1 : 0,
						   settings.scanSound ? 1 : 0,
						   settings.autoOpen ? 1 : 0};
	for (RLPillButton *button in _optionButtons) {
		NSInteger row = button.tag / 10;
		NSInteger index = button.tag % 10;
		button.active = (row < 5 && values[row] == index);
	}
	_hdrButton.active = settings.hdrEnabled;
	_gridView.hidden = !settings.grid;
}

#pragma mark - Session

- (AVCaptureDevice *)deviceAtPosition:(AVCaptureDevicePosition)position {
	NSArray *devices = [AVCaptureDevice devicesWithMediaType:AVMediaTypeVideo];
	for (AVCaptureDevice *device in devices) {
		if ([device position] == position) {
			return device;
		}
	}
	return nil;
}

- (void)buildSessionIfNeeded {
	if (_sessionBuilt) {
		return;
	}
	_sessionBuilt = YES;

	_session = [[AVCaptureSession alloc] init];
	_device = [self deviceAtPosition:_position];
	if (!_device) {
		_device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
	}

	NSError *error = nil;
	_input = [AVCaptureDeviceInput deviceInputWithDevice:_device error:&error];
	if (_input && [_session canAddInput:_input]) {
		[_session addInput:_input];
	} else {
		RLToast(@"No camera available");
		return;
	}

	_previewLayer.session = _session;
	[self configureOutputsForMode:_mode];
	[self updatePreviewMirroring];
	[self applyZoomPreset:_zoomPreset];
	[self applyStoredFlashMode];
}

- (void)configureOutputsForMode:(NSInteger)mode {
	if (!_session) {
		return;
	}
	@try {
		[_session beginConfiguration];

		NSString *preset = AVCaptureSessionPresetPhoto;
		if (mode == RLCameraModeVideo) {
			preset = AVCaptureSessionPreset1280x720;
		} else if (mode == RLCameraModeQR) {
			preset = AVCaptureSessionPreset640x480;
		}
		if ([_session canSetSessionPreset:preset]) {
			_session.sessionPreset = preset;
		}

		for (AVCaptureOutput *output in [[_session outputs] copy]) {
			[_session removeOutput:output];
		}
		_metadataOutput = nil;
		_stillOutput = nil;
		_movieOutput = nil;
		_videoOutput = nil;

		if (mode == RLCameraModeVideo) {
			_movieOutput = [[AVCaptureMovieFileOutput alloc] init];
			_movieOutput.minFreeDiskSpaceLimit = 30 * 1024 * 1024;
			if ([_session canAddOutput:_movieOutput]) {
				[_session addOutput:_movieOutput];
			}
		} else {
			_stillOutput = [[AVCaptureStillImageOutput alloc] init];
			_stillOutput.outputSettings = @{AVVideoCodecKey: AVVideoCodecJPEG};
			if ([_session canAddOutput:_stillOutput]) {
				[_session addOutput:_stillOutput];
			}
		}

		if (mode == RLCameraModeQR) {
			_metadataOutput = [[AVCaptureMetadataOutput alloc] init];
			BOOL usable = NO;
			if ([_session canAddOutput:_metadataOutput]) {
				[_session addOutput:_metadataOutput];
				[_metadataOutput setMetadataObjectsDelegate:self queue:dispatch_get_main_queue()];

				NSArray *wanted = @[
					AVMetadataObjectTypeQRCode,
					AVMetadataObjectTypeEAN13Code,
					AVMetadataObjectTypeEAN8Code,
					AVMetadataObjectTypeUPCECode,
					AVMetadataObjectTypeCode39Code,
					AVMetadataObjectTypeCode93Code,
					AVMetadataObjectTypeCode128Code,
					AVMetadataObjectTypePDF417Code
				];
				NSMutableArray *supported = [NSMutableArray array];
				for (NSString *type in wanted) {
					if ([_metadataOutput.availableMetadataObjectTypes containsObject:type]) {
						[supported addObject:type];
					}
				}
				if ([supported count]) {
					_metadataOutput.metadataObjectTypes = supported;
					usable = YES;
				}
			}

			/* If this device / OS can't report machine readable objects we
			   decode frames ourselves with CoreImage instead. */
			if (!usable) {
				if (_metadataOutput) {
					[_session removeOutput:_metadataOutput];
					_metadataOutput = nil;
				}
				if (RLQRDetectorType()) {
					[self installFallbackVideoOutput];
				}
			}
		}

		[_session commitConfiguration];
	} @catch (NSException *exception) {
		RLToast(@"Camera could not be configured");
	}
}

- (void)installFallbackVideoOutput {
	_videoOutput = [[AVCaptureVideoDataOutput alloc] init];
	_videoOutput.alwaysDiscardsLateVideoFrames = YES;
	_videoOutput.videoSettings = @{(id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA)};
	[_videoOutput setSampleBufferDelegate:self queue:dispatch_get_main_queue()];
	if ([_session canAddOutput:_videoOutput]) {
		[_session addOutput:_videoOutput];
	} else {
		_videoOutput = nil;
	}
}

- (void)startSession {
	if (!_session || [_session isRunning]) {
		return;
	}
	dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
		[self->_session startRunning];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
			if (![self->_session isRunning]) {
				RLToast(@"Camera is busy \u2013 close other camera apps");
			}
		});
	});
}

- (void)stopSession {
	if (_session && [_session isRunning]) {
		dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
			[self->_session stopRunning];
		});
	}
}

- (void)applicationDidBecomeActive {
	if (self.view.window && !_recording) {
		[self startSession];
	}
}

- (void)sessionRuntimeError:(NSNotification *)notification {
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		if (self.view.window) {
			[self startSession];
		}
	});
}

- (void)updatePreviewMirroring {
	AVCaptureConnection *connection = _previewLayer.connection;
	if ([connection respondsToSelector:@selector(setVideoMirrored:)] &&
		[connection isVideoMirroringSupported]) {
		connection.automaticallyAdjustsVideoMirroring = NO;
		connection.videoMirrored = (_position == AVCaptureDevicePositionFront);
	}
	if ([connection respondsToSelector:@selector(setVideoOrientation:)]) {
		connection.videoOrientation = AVCaptureVideoOrientationPortrait;
	}
}

#pragma mark - Mode handling

- (void)switchToMode:(NSInteger)mode {
	if (mode == _mode) {
		return;
	}
	if (_recording) {
		[_movieOutput stopRecording];
	}
	_mode = mode;
	[[RLSettings sharedSettings] setMode:mode];
	[[RLSettings sharedSettings] persist];

	_shutterButton.videoMode = (mode == RLCameraModeVideo);
	[self configureOutputsForMode:mode];
	[self applyStoredFlashMode];
	[self updateFlashAppearance];

	if (mode == RLCameraModePanorama) {
		RLToast(@"Panorama isn't part of Rollie \u2013 the stock Camera app does that");
	}
}

#pragma mark - Flash / torch

- (void)toggleFlashOrTorch {
	if (_mode == RLCameraModeQR || _mode == RLCameraModeVideo) {
		[self toggleTorch];
		return;
	}
	RLSettings *settings = [RLSettings sharedSettings];
	NSInteger next = (settings.flashSetting + 1) % 3;
	settings.flashSetting = next;

	if ([_device isFlashModeSupported:AVCaptureFlashModeOn]) {
		AVCaptureFlashMode mode = AVCaptureFlashModeOff;
		if (next == RLFlashSettingAuto) {
			mode = AVCaptureFlashModeAuto;
		} else if (next == RLFlashSettingOn) {
			mode = AVCaptureFlashModeOn;
		}
		NSError *error = nil;
		if ([_device lockForConfiguration:&error]) {
			[_device setFlashMode:mode];
			[_device unlockForConfiguration];
		}
	} else if (_position == AVCaptureDevicePositionFront) {
		RLToast(@"The front camera has no flash");
	}

	[self updateFlashAppearance];
	[settings persist];
}

- (void)toggleTorch {
	RLSettings *settings = [RLSettings sharedSettings];
	BOOL next = !settings.torch;
	if (![_device hasTorch] || ![_device isTorchModeSupported:AVCaptureTorchModeOn]) {
		RLToast(@"No torch on this camera");
		return;
	}
	NSError *error = nil;
	if ([_device lockForConfiguration:&error]) {
		[_device setTorchMode:(next ? AVCaptureTorchModeOn : AVCaptureTorchModeOff)];
		[_device unlockForConfiguration];
	}
	settings.torch = next;
	[settings persist];
	[self updateFlashAppearance];
}

- (void)updateFlashAppearance {
	RLSettings *settings = [RLSettings sharedSettings];
	NSString *glyph = @"bolt-off";
	BOOL active = NO;

	if (_mode == RLCameraModeQR || _mode == RLCameraModeVideo) {
		glyph = settings.torch ? @"bolt" : @"bolt-off";
		active = settings.torch;
	} else {
		if (settings.flashSetting == RLFlashSettingOn) {
			glyph = @"bolt";
			active = YES;
		} else if (settings.flashSetting == RLFlashSettingAuto) {
			glyph = @"bolt-auto";
			active = NO;
		}
	}
	[_flashButton setGlyphName:glyph active:active];
}

- (void)updateHDRAppearance {
	_hdrButton.active = [[RLSettings sharedSettings] hdrEnabled];
}

- (void)toggleHDR {
	RLSettings *settings = [RLSettings sharedSettings];
	settings.hdrEnabled = !settings.hdrEnabled;
	[settings persist];
	[self updateHDRAppearance];
	[self refreshOptionButtons];
	RLToast(settings.hdrEnabled ? @"HDR tone mapping on" : @"HDR off");
}

#pragma mark - Zoom

- (void)setZoomPreset:(NSInteger)preset {
	_zoomPreset = MAX(0, MIN(2, preset));
	[[RLSettings sharedSettings] setZoomPreset:_zoomPreset];
	[[RLSettings sharedSettings] persist];
	[self applyZoomPreset:_zoomPreset];
}

- (void)applyZoomPreset:(NSInteger)preset {
	if (!_device) {
		return;
	}
	CGFloat factor = 1.0f;
	if (preset == 1) {
		factor = 2.0f;
	} else if (preset == 2) {
		factor = 3.0f;
	}

	NSError *error = nil;
	if ([_device lockForConfiguration:&error]) {
		@try {
			CGFloat maximum = 1.0f;
			if ([_device respondsToSelector:@selector(activeFormat)]) {
				maximum = [[_device activeFormat] videoMaxZoomFactor];
			}
			if (maximum > 1.0f) {
				CGFloat clamped = MIN(factor, maximum);
				if (clamped <= 1.001f) {
					[_device setVideoZoomFactor:1.0f];
				} else if ([_device respondsToSelector:@selector(rampToVideoZoomFactor:withRate:)]) {
					[_device rampToVideoZoomFactor:clamped withRate:12.0f];
				} else {
					[_device setVideoZoomFactor:clamped];
				}
			}
		} @catch (NSException *exception) {
		}
		[_device unlockForConfiguration];
	}
}

#pragma mark - Options panel

- (void)toggleOptions {
	BOOL showing = !_optionsPanel.hidden;
	if (showing) {
		[UIView animateWithDuration:0.2 animations:^{
			self->_optionsPanel.alpha = 0.0f;
		} completion:^(BOOL finished) {
			self->_optionsPanel.hidden = YES;
		}];
		[_chevronButton setImage:RLGlyph(@"chevron-up", CGSizeMake(26.0f, 12.0f), [UIColor colorWithWhite:1.0f alpha:0.9f])
						forState:UIControlStateNormal];
		return;
	}
	[self refreshOptionButtons];
	_optionsPanel.hidden = NO;
	[UIView animateWithDuration:0.2 animations:^{
		self->_optionsPanel.alpha = 1.0f;
	}];
	[_chevronButton setImage:RLGlyph(@"chevron-down", CGSizeMake(26.0f, 12.0f), [UIColor colorWithWhite:1.0f alpha:0.9f])
					forState:UIControlStateNormal];
}

- (void)optionTapped:(RLPillButton *)button {
	NSInteger row = button.tag / 10;
	NSInteger index = button.tag % 10;
	RLSettings *settings = [RLSettings sharedSettings];

	switch (row) {
		case 0:
			settings.grid = (index == 1);
			break;
		case 1:
			settings.timerSeconds = (index == 2) ? 10 : ((index == 1) ? 3 : 0);
			break;
		case 2:
			settings.hdrEnabled = (index == 1);
			break;
		case 3:
			settings.scanSound = (index == 1);
			break;
		case 4:
			settings.autoOpen = (index == 1);
			break;
		case 5:
			[self closeScanner];
			return;
		default:
			break;
	}
	[settings persist];
	[self refreshOptionButtons];
}

- (void)showFilters {
	UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Filters"
													message:@"Filters are applied to photos you take with Rollie."
												   delegate:self
										  cancelButtonTitle:@"None"
										  otherButtonTitles:@"Mono", @"Noir", @"Fade", @"Chrome", @"Instant", nil];
	alert.tag = 991;
	[alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
	if (alertView.tag != 991) {
		return;
	}
	NSArray *names = @[@"", @"CIPhotoEffectMono", @"CIPhotoEffectNoir", @"CIPhotoEffectFade", @"CIPhotoEffectChrome", @"CIPhotoEffectInstant"];
	NSString *name = nil;
	if (buttonIndex > 0 && buttonIndex < (NSInteger)[names count]) {
		name = [names objectAtIndex:(NSUInteger)buttonIndex];
	}
	[RLSettings sharedSettings].filterName = name;
	[[RLSettings sharedSettings] persist];
	_filtersButton.active = [name length] > 0;
	RLToast([name length] ? [NSString stringWithFormat:@"Filter: %@", [name stringByReplacingOccurrencesOfString:@"CIPhotoEffect" withString:@""]]
						  : @"Filter off");
}

#pragma mark - Shutter

- (void)shutterTapped {
	if (_mode == RLCameraModeVideo) {
		[self toggleRecording];
		return;
	}
	if (_mode == RLCameraModePanorama) {
		RLToast(@"Pano needs the stock Camera app");
		return;
	}

	NSInteger timer = [[RLSettings sharedSettings] timerSeconds];
	if (timer > 0) {
		[self runCountdownFrom:timer completion:^{
			[self captureStill];
		}];
	} else {
		[self captureStill];
	}
}

- (void)runCountdownFrom:(NSInteger)seconds completion:(void (^)(void))completion {
	_countdownLabel.hidden = NO;
	_countdownLabel.text = [NSString stringWithFormat:@"%ld", (long)seconds];
	_countdownLabel.transform = CGAffineTransformMakeScale(1.3f, 1.3f);
	[UIView animateWithDuration:0.2 animations:^{
		self->_countdownLabel.transform = CGAffineTransformIdentity;
	}];

	__block NSInteger remaining = seconds;
	__weak RLScannerViewController *weakSelf = self;
	__block __weak void (^weakTick)(void);
	void (^tick)(void);
	weakTick = tick = ^{
		RLScannerViewController *strongSelf = weakSelf;
		if (!strongSelf) {
			return;
		}
		remaining--;
		if (remaining <= 0) {
			strongSelf->_countdownLabel.hidden = YES;
			if (completion) {
				completion();
			}
			return;
		}
		strongSelf->_countdownLabel.text = [NSString stringWithFormat:@"%ld", (long)remaining];
		strongSelf->_countdownLabel.transform = CGAffineTransformMakeScale(1.35f, 1.35f);
		[UIView animateWithDuration:0.2 animations:^{
			strongSelf->_countdownLabel.transform = CGAffineTransformIdentity;
		}];
		void (^next)(void) = weakTick;
		if (next) {
			dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), next);
		}
	};
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), tick);
}

- (void)flashScreen {
	_flashView.alpha = 0.85f;
	[UIView animateWithDuration:0.28 animations:^{
		self->_flashView.alpha = 0.0f;
	}];
}

- (void)captureOutput:(AVCaptureOutput *)captureOutput
didOutputMetadataObjects:(NSArray *)metadataObjects
	   fromConnection:(AVCaptureConnection *)connection {
	if (_scanPaused || _resultPresented || _mode != RLCameraModeQR) {
		return;
	}
	for (AVMetadataObject *object in metadataObjects) {
		if (![object isKindOfClass:[AVMetadataMachineReadableCodeObject class]]) {
			continue;
		}
		AVMetadataMachineReadableCodeObject *code = (AVMetadataMachineReadableCodeObject *)object;
		NSString *payload = [code stringValue];
		if (![payload length]) {
			continue;
		}

		AVMetadataObject *transformed = [_previewLayer transformedMetadataObjectForMetadataObject:object];
		CGRect rect = CGRectZero;
		if (transformed) {
			rect = [transformed bounds];
			/* The metadata rect is in capture-device space; the preview layer
			   already converted it for us, but it can be mirrored/rotated. */
			rect = CGRectStandardize(rect);
		}

		_lastSeenPayload = payload;
		_lastSeenTime = CACurrentMediaTime();

		if (![self shouldAcceptPayload:payload]) {
			continue;
		}
		[self showDetectionRect:rect payload:payload];
		[self handlePayload:payload];
		return;
	}
}

- (void)captureOutput:(AVCaptureOutput *)captureOutput
didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer
	   fromConnection:(AVCaptureConnection *)connection {
	/* Fallback path: only used if this device/library can't report machine
	   readable metadata objects directly. Throttled to ~2 fps. */
	if (_mode != RLCameraModeQR || _scanPaused || _resultPresented || !_fallbackDetector) {
		return;
	}
	CFTimeInterval now = CACurrentMediaTime();
	if (now - _lastFallbackScan < 0.5) {
		return;
	}
	_lastFallbackScan = now;

	CVPixelBufferRef pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
	if (!pixelBuffer) {
		return;
	}
	CIImage *image = [CIImage imageWithCVPixelBuffer:pixelBuffer];
	Class qrFeatureClass = RLQRCodeFeatureClass();
	if (!qrFeatureClass) {
		return;
	}
	NSArray *features = [_fallbackDetector featuresInImage:image];
	for (CIFeature *feature in features) {
		if (![feature isKindOfClass:qrFeatureClass]) {
			continue;
		}
		CIQRCodeFeature *code = (CIQRCodeFeature *)feature;
		NSString *payload = [code messageString];
		if (![payload length] || ![self shouldAcceptPayload:payload]) {
			continue;
		}
		[self handlePayload:payload];
		return;
	}
}

- (BOOL)shouldAcceptPayload:(NSString *)payload {
	CFTimeInterval now = CACurrentMediaTime();
	if ([payload isEqualToString:_lastPayload] && (now - _lastPayloadTime) < kRLRescanCooldown) {
		return NO;
	}
	return YES;
}

#pragma mark - Capture

- (void)captureStill {
	if (!_stillOutput || !_session || ![_session isRunning]) {
		RLToast(@"Camera isn't ready yet");
		return;
	}

	AVCaptureConnection *connection = [_stillOutput connectionWithMediaType:AVMediaTypeVideo];
	if ([connection isVideoOrientationSupported]) {
		connection.videoOrientation = AVCaptureVideoOrientationPortrait;
	}
	if ([connection isVideoMirroringSupported]) {
		connection.automaticallyAdjustsVideoMirroring = NO;
		connection.videoMirrored = (_position == AVCaptureDevicePositionFront);
	}

	BOOL qrMode = (_mode == RLCameraModeQR);
	BOOL square = (_mode == RLCameraModeSquare);

	[_stillOutput captureStillImageAsynchronouslyFromConnection:connection
											  completionHandler:^(CMSampleBufferRef imageDataSampleBuffer, NSError *error) {
		if (!imageDataSampleBuffer) {
			dispatch_async(dispatch_get_main_queue(), ^{
				RLToast(@"Couldn't capture that frame");
			});
			return;
		}
		NSData *jpeg = [AVCaptureStillImageOutput jpegStillImageNSDataRepresentation:imageDataSampleBuffer];
		UIImage *image = [UIImage imageWithData:jpeg];
		if (!image) {
			return;
		}

		if (qrMode) {
			NSString *recent = nil;
			if ([self->_lastSeenPayload length] &&
				(CACurrentMediaTime() - self->_lastSeenTime) < 2.5) {
				recent = self->_lastSeenPayload;
			}
			NSString *payload = [recent length] ? recent : [self decodeQRFromImage:image];
			BOOL canDecodeStills = (RLQRDetectorType() != nil);
			dispatch_async(dispatch_get_main_queue(), ^{
				[self flashScreen];
				if ([payload length]) {
					[self handlePayload:payload];
				} else if (canDecodeStills) {
					RLToast(@"No code in this frame");
				} else {
					RLToast(@"Line the code up inside the frame");
				}
			});
			return;
		}

		UIImage *processed = [self processedImageFromImage:image square:square];
		[self playShutterSound];
		UIImageWriteToSavedPhotosAlbum(processed, self, @selector(image:didFinishSavingWithError:contextInfo:), NULL);
		dispatch_async(dispatch_get_main_queue(), ^{
			[self flashScreen];
			self->_lastCapture = processed;
			[self->_thumbnailButton setThumbnail:processed];
		});
	}];
}

- (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo {
	if (error) {
		RLToast(@"Couldn't save to Camera Roll");
	}
}

- (void)playShutterSound {
	if (![[RLSettings sharedSettings] scanSound]) {
		return;
	}
	AudioServicesPlaySystemSound(1108);
}

- (UIImage *)processedImageFromImage:(UIImage *)image square:(BOOL)square {
	CIImage *ciImage = [CIImage imageWithCGImage:image.CGImage];
	if (!ciImage) {
		return image;
	}

	NSString *filterName = [[RLSettings sharedSettings] filterName];
	BOOL changed = NO;
	if ([[RLSettings sharedSettings] hdrEnabled]) {
		CIFilter *shadows = [CIFilter filterWithName:@"CIHighlightShadowAdjust"];
		if (shadows) {
			[shadows setValue:ciImage forKey:kCIInputImageKey];
			[shadows setValue:@(0.75f) forKey:@"inputShadowAmount"];
			[shadows setValue:@(1.0f) forKey:@"inputHighlightAmount"];
			if ([shadows outputImage]) {
				ciImage = [shadows outputImage];
				changed = YES;
			}
		}
	}
	if ([filterName length]) {
		CIFilter *filter = [CIFilter filterWithName:filterName];
		if (filter) {
			[filter setValue:ciImage forKey:kCIInputImageKey];
			if ([filter outputImage]) {
				ciImage = [filter outputImage];
				changed = YES;
			}
		}
	}

	UIImage *result = image;
	if (changed) {
		CIContext *context = [CIContext contextWithOptions:nil];
		CGImageRef cgImage = [context createCGImage:ciImage fromRect:[ciImage extent]];
		if (cgImage) {
			result = [UIImage imageWithCGImage:cgImage scale:image.scale orientation:image.imageOrientation];
			CGImageRelease(cgImage);
		}
	}

	if (square) {
		CGFloat side = MIN(result.size.width, result.size.height);
		CGRect cropRect = CGRectMake((result.size.width - side) / 2.0f,
									 (result.size.height - side) / 2.0f,
									 side, side);
		CGImageRef cropped = CGImageCreateWithImageInRect(result.CGImage, cropRect);
		if (cropped) {
			result = [UIImage imageWithCGImage:cropped scale:result.scale orientation:result.imageOrientation];
			CGImageRelease(cropped);
		}
	}
	return result;
}

- (NSString *)decodeQRFromImage:(UIImage *)image {
	NSString *type = RLQRDetectorType();
	if (!type) {
		/* iOS 7: no CoreImage QR detector. Live metadata scanning is the
		   supported path there. */
		return nil;
	}
	CIDetector *detector = _fallbackDetector;
	if (!detector) {
		detector = [CIDetector detectorOfType:type
									  context:nil
									  options:@{CIDetectorAccuracy: CIDetectorAccuracyHigh}];
	}
	CIImage *ciImage = [CIImage imageWithCGImage:image.CGImage];
	NSArray *features = [detector featuresInImage:ciImage];
	Class qrFeatureClass = RLQRCodeFeatureClass();
	for (CIFeature *feature in features) {
		if (qrFeatureClass && [feature isKindOfClass:qrFeatureClass]) {
			NSString *message = [(CIQRCodeFeature *)feature messageString];
			if ([message length]) {
				return message;
			}
		}
	}
	return nil;
}

#pragma mark - Video

- (void)toggleRecording {
	if (!_movieOutput) {
		RLToast(@"Video isn't available right now");
		return;
	}
	if (_recording) {
		[_movieOutput stopRecording];
		return;
	}

	AVCaptureConnection *connection = [_movieOutput connectionWithMediaType:AVMediaTypeVideo];
	if ([connection isVideoOrientationSupported]) {
		connection.videoOrientation = AVCaptureVideoOrientationPortrait;
	}

	NSString *name = [NSString stringWithFormat:@"Rollie-%@.mov", @([[NSDate date] timeIntervalSince1970])];
	NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:name];
	[[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
	[_movieOutput startRecordingToOutputFileURL:[NSURL fileURLWithPath:path] recordingDelegate:self];
	_recording = YES;
	_shutterButton.recording = YES;
}

- (void)captureOutput:(AVCaptureFileOutput *)captureOutput
didFinishRecordingToOutputFileAtURL:(NSURL *)outputFileURL
	  fromConnections:(NSArray *)connections
				error:(NSError *)error {
	_recording = NO;
	_shutterButton.recording = NO;

	if (error && ![error.userInfo[AVErrorRecordingSuccessfullyFinishedKey] boolValue]) {
		RLToast(@"Recording failed");
		return;
	}

	ALAssetsLibrary *library = [[ALAssetsLibrary alloc] init];
	[library writeVideoAtPathToSavedPhotosAlbum:outputFileURL completionBlock:^(NSURL *assetURL, NSError *saveError) {
		dispatch_async(dispatch_get_main_queue(), ^{
			RLToast(saveError ? @"Couldn't save the video" : @"Video saved to Camera Roll");
			[[NSFileManager defaultManager] removeItemAtURL:outputFileURL error:NULL];
		});
	}];
}

#pragma mark - Camera flip

- (void)flipCamera {
	AVCaptureDevicePosition target = (_position == AVCaptureDevicePositionBack)
		? AVCaptureDevicePositionFront
		: AVCaptureDevicePositionBack;
	AVCaptureDevice *device = [self deviceAtPosition:target];
	if (!device) {
		RLToast(@"That camera isn't available");
		return;
	}

	NSError *error = nil;
	AVCaptureDeviceInput *input = [AVCaptureDeviceInput deviceInputWithDevice:device error:&error];
	if (!input) {
		RLToast(@"Couldn't switch cameras");
		return;
	}

	[_session beginConfiguration];
	[_session removeInput:_input];
	if ([_session canAddInput:input]) {
		[_session addInput:input];
		_input = input;
		_device = device;
		_position = target;
	} else {
		[_session addInput:_input];
	}
	[_session commitConfiguration];

	[self updatePreviewMirroring];
	[self applyZoomPreset:_zoomPreset];
	[self applyStoredFlashMode];
	[self updateFlashAppearance];
}

#pragma mark - Detection overlay

- (void)showDetectionRect:(CGRect)rect payload:(NSString *)payload {
	if (CGRectIsEmpty(rect) || rect.size.width < 4.0f) {
		rect = CGRectMake(_detectOverlay.bounds.size.width / 2.0f - 60.0f,
						  _detectOverlay.bounds.size.height / 2.0f - 60.0f,
						  120.0f, 120.0f);
	}

	UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, -6.0f, -6.0f) cornerRadius:10.0f];
	_detectShape.path = path.CGPath;
	_detectShape.opacity = 0.0f;

	[CATransaction begin];
	[CATransaction setAnimationDuration:0.18];
	_detectShape.opacity = 1.0f;
	[CATransaction commit];

	CGFloat width = MIN(_previewContainer.bounds.size.width - 24.0f, 280.0f);
	CGSize textSize = [[RLShortenText(payload, 90) copy] boundingRectWithSize:CGSizeMake(width - 24.0f, 44.0f)
																	 options:NSStringDrawingUsesLineFragmentOrigin
																  attributes:@{NSFontAttributeName: _payloadChip.font}
																	 context:nil].size;

	CGFloat chipWidth = MIN(width, ceilf((float)textSize.width) + 24.0f);
	CGFloat chipHeight = MAX(28.0f, ceilf((float)textSize.height) + 14.0f);
	CGFloat chipY = CGRectGetMinY(rect) - chipHeight - 12.0f;
	if (chipY < 60.0f) {
		chipY = CGRectGetMaxY(rect) + 12.0f;
	}
	chipY = MAX(60.0f, MIN(_previewContainer.bounds.size.height - chipHeight - 8.0f, chipY));

	_payloadChip.text = RLShortenText(payload, 90);
	_payloadChip.frame = CGRectMake(floorf((float)((_previewContainer.bounds.size.width - chipWidth) / 2.0f)),
									chipY, chipWidth, chipHeight);
	_payloadChip.alpha = 1.0f;

	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hideDetection) object:nil];
	[self performSelector:@selector(hideDetection) withObject:nil afterDelay:2.5];
}

- (void)hideDetection {
	[UIView animateWithDuration:0.3 animations:^{
		self->_payloadChip.alpha = 0.0f;
	}];
	[CATransaction begin];
	[CATransaction setAnimationDuration:0.3];
	_detectShape.opacity = 0.0f;
	[CATransaction commit];
}

#pragma mark - Payload handling

- (void)handlePayload:(NSString *)payload {
	_lastPayload = payload;
	_lastPayloadTime = CACurrentMediaTime();

	RLLink *link = [RLLink linkWithPayload:payload];

	if ([[RLSettings sharedSettings] saveHistory]) {
		[[RLHistoryStore sharedStore] addPayload:payload kindTitle:link.kindTitle];
	}

	if ([[RLSettings sharedSettings] scanSound]) {
		AudioServicesPlaySystemSound(1057);
	}
	if ([[RLSettings sharedSettings] vibrate]) {
		AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
	}

	if ([[RLSettings sharedSettings] autoOpen] && [link.openURLString length]) {
		NSURL *url = [NSURL URLWithString:link.openURLString];
		if (url && [[UIApplication sharedApplication] canOpenURL:url]) {
			[[UIApplication sharedApplication] openURL:url];
			return;
		}
	}

	[self presentResultForLink:link];
}

- (void)presentResultForLink:(RLLink *)link {
	if (_resultPresented) {
		return;
	}
	if (self.presentedViewController) {
		/* Something of ours is already on screen (share sheet, alert...).
		   Don't swallow the event; let the next frame try again. */
		_lastPayloadTime = CACurrentMediaTime();
		return;
	}
	_resultPresented = YES;

	__weak RLScannerViewController *weakSelf = self;
	RLResultViewController *controller = [[RLResultViewController alloc] initWithLink:link];
	UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
	navigation.modalPresentationStyle = UIModalPresentationFullScreen;
	controller.onFinish = ^{
		RLScannerViewController *strongSelf = weakSelf;
		if (!strongSelf) {
			return;
		}
		strongSelf->_resultPresented = NO;
		strongSelf->_lastPayloadTime = CACurrentMediaTime();
		[strongSelf startSession];
	};
	[self presentViewController:navigation animated:YES completion:nil];
}

#pragma mark - Focus / flash state

- (void)applyStoredFlashMode {
	if (!_device) {
		return;
	}
	RLSettings *settings = [RLSettings sharedSettings];

	if (_mode == RLCameraModeQR || _mode == RLCameraModeVideo) {
		if (![_device hasTorch] || ![_device isTorchModeSupported:AVCaptureTorchModeOn]) {
			return;
		}
		NSError *error = nil;
		if ([_device lockForConfiguration:&error]) {
			[_device setTorchMode:(settings.torch ? AVCaptureTorchModeOn : AVCaptureTorchModeOff)];
			[_device unlockForConfiguration];
		}
		return;
	}

	if (![_device isFlashModeSupported:AVCaptureFlashModeOn]) {
		return;
	}
	AVCaptureFlashMode mode = AVCaptureFlashModeOff;
	if (settings.flashSetting == RLFlashSettingAuto) {
		mode = AVCaptureFlashModeAuto;
	} else if (settings.flashSetting == RLFlashSettingOn) {
		mode = AVCaptureFlashModeOn;
	}
	NSError *error = nil;
	if ([_device lockForConfiguration:&error]) {
		[_device setFlashMode:mode];
		[_device unlockForConfiguration];
	}
}

- (void)handleTapToFocus:(UITapGestureRecognizer *)recognizer {
	if (recognizer.state != UIGestureRecognizerStateEnded || !_device) {
		return;
	}
	CGPoint point = [recognizer locationInView:_previewContainer];
	CGPoint devicePoint = point;
	if ([_previewLayer respondsToSelector:@selector(captureDevicePointOfInterestForPoint:)]) {
		devicePoint = [_previewLayer captureDevicePointOfInterestForPoint:point];
	}

	NSError *error = nil;
	if ([_device lockForConfiguration:&error]) {
		if ([_device isFocusPointOfInterestSupported] && [_device isFocusModeSupported:AVCaptureFocusModeAutoFocus]) {
			[_device setFocusPointOfInterest:devicePoint];
			[_device setFocusMode:AVCaptureFocusModeAutoFocus];
		}
		if ([_device isExposurePointOfInterestSupported] && [_device isExposureModeSupported:AVCaptureExposureModeAutoExpose]) {
			[_device setExposurePointOfInterest:devicePoint];
			[_device setExposureMode:AVCaptureExposureModeAutoExpose];
		}
		[_device unlockForConfiguration];
	}

	/* A quiet focus square, the way the stock camera shows it. */
	CGFloat side = 74.0f;
	UIView *square = [[UIView alloc] initWithFrame:CGRectMake(point.x - side / 2.0f, point.y - side / 2.0f, side, side)];
	square.backgroundColor = [UIColor clearColor];
	square.layer.borderColor = [RLAccentYellow() colorWithAlphaComponent:0.9f].CGColor;
	square.layer.borderWidth = 1.5f;
	square.alpha = 0.0f;
	[_previewContainer addSubview:square];

	[UIView animateWithDuration:0.12 animations:^{
		square.alpha = 1.0f;
	} completion:^(BOOL finished) {
		[UIView animateWithDuration:0.35 delay:0.45 options:0 animations:^{
			square.alpha = 0.0f;
		} completion:^(BOOL done) {
			[square removeFromSuperview];
		}];
	}];
}

#pragma mark - Dismissal

- (void)handlePanToClose:(UIPanGestureRecognizer *)recognizer {
	CGPoint translation = [recognizer translationInView:self.view];

	if (recognizer.state == UIGestureRecognizerStateChanged) {
		if (translation.y > 0.0f) {
			self.view.transform = CGAffineTransformMakeTranslation(0.0f, translation.y);
			self.view.alpha = MAX(0.35f, 1.0f - translation.y / 420.0f);
		}
		return;
	}

	if (recognizer.state == UIGestureRecognizerStateEnded ||
		recognizer.state == UIGestureRecognizerStateCancelled) {
		if (translation.y > 90.0f) {
			[self closeScanner];
		} else {
			[UIView animateWithDuration:0.2 animations:^{
				self.view.transform = CGAffineTransformIdentity;
				self.view.alpha = 1.0f;
			}];
		}
	}
}

- (void)closeScanner {
	[self stopSession];
	if (_recording) {
		[_movieOutput stopRecording];
	}
	[self dismissViewControllerAnimated:YES completion:^{
		if (self.dismissHandler) {
			self.dismissHandler();
		}
	}];
}

#pragma mark - Thumbnail

- (void)thumbnailTapped {
	NSURL *photos = [NSURL URLWithString:@"photos-redirect://"];
	if ([[UIApplication sharedApplication] canOpenURL:photos]) {
		[[UIApplication sharedApplication] openURL:photos];
		return;
	}
	NSURL *plain = [NSURL URLWithString:@"photos://"];
	if ([[UIApplication sharedApplication] canOpenURL:plain]) {
		[[UIApplication sharedApplication] openURL:plain];
		return;
	}
	RLToast(@"Open Photos to see your captures");
}

@end
