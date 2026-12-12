//
//  RLChrome.m
//

#import "RLChrome.h"
#import "RLTheme.h"

#pragma mark - Pill button

@implementation RLPillButton {
	UILabel *_textLabel;
}

+ (instancetype)buttonWithText:(NSString *)text style:(RLPillStyle)style {
	RLPillButton *button = [RLPillButton buttonWithType:UIButtonTypeCustom];
	button.pillStyle = style;
	button.adjustsImageWhenHighlighted = NO;
	button.titleLabel.font = RLFontMedium(11.5f);
	[button setTitle:text forState:UIControlStateNormal];
	[button setTitleColor:[UIColor colorWithWhite:1.0f alpha:0.95f] forState:UIControlStateNormal];
	button.contentEdgeInsets = UIEdgeInsetsMake(0, 9, 0, 9);
	return button;
}

+ (instancetype)buttonWithGlyph:(NSString *)glyph diameter:(CGFloat)diameter style:(RLPillStyle)style {
	RLPillButton *button = [RLPillButton buttonWithType:UIButtonTypeCustom];
	button.pillStyle = style;
	button.glyphName = glyph;
	button.glyphDiameter = diameter;
	button.adjustsImageWhenHighlighted = NO;
	button.backgroundColor = [UIColor clearColor];
	return button;
}

- (void)setGlyphName:(NSString *)name active:(BOOL)active {
	self.glyphName = name;
	self.active = active;
	[self setNeedsDisplay];
}

- (void)setActive:(BOOL)active {
	_active = active;
	if (self.pillStyle == RLPillStyleCapsule) {
		UIColor *color = active ? RLAccentYellow() : [UIColor colorWithWhite:1.0f alpha:0.95f];
		[self setTitleColor:color forState:UIControlStateNormal];
	}
	[self setNeedsDisplay];
}

- (void)setHighlighted:(BOOL)highlighted {
	[super setHighlighted:highlighted];
	self.alpha = highlighted ? 0.55f : 1.0f;
}

- (void)drawRect:(CGRect)rect {
	CGRect bounds = self.bounds;
	CGFloat radius = MIN(bounds.size.width, bounds.size.height) / 2.0f;

	if (self.pillStyle == RLPillStyleCircleFilled) {
		UIColor *fill = self.active ? [RLAccentYellow() colorWithAlphaComponent:0.92f] : RLControlFill();
		RLDrawCapsule(bounds, radius, fill, nil, 0.0f);
	} else {
		UIColor *border = self.active ? RLAccentYellow() : [UIColor colorWithWhite:1.0f alpha:0.55f];
		RLDrawCapsule(CGRectInset(bounds, 0.5f, 0.5f), radius, nil, border, 1.0f);
	}

	if ([self.glyphName length]) {
		CGFloat diameter = self.glyphDiameter > 0.0f ? self.glyphDiameter : MIN(bounds.size.width, bounds.size.height) * 0.52f;
		UIColor *tint = self.active ? [UIColor blackColor] : [UIColor whiteColor];
		if (self.pillStyle != RLPillStyleCircleFilled && self.active) {
			tint = RLAccentYellow();
		}
		UIImage *image = RLGlyph(self.glyphName, CGSizeMake(diameter, diameter), tint);
		CGRect imageRect = CGRectMake((bounds.size.width - diameter) / 2.0f,
									  (bounds.size.height - diameter) / 2.0f,
									  diameter, diameter);
		[image drawInRect:imageRect];
	}
}

@end

#pragma mark - Shutter

@implementation RLShutterButton {
	BOOL _pressed;
}

- (instancetype)initWithFrame:(CGRect)frame {
	self = [super initWithFrame:frame];
	if (self) {
		self.backgroundColor = [UIColor clearColor];
		self.opaque = NO;
	}
	return self;
}

- (void)setVideoMode:(BOOL)videoMode {
	_videoMode = videoMode;
	[self setNeedsDisplay];
}

- (void)setRecording:(BOOL)recording {
	_recording = recording;
	[self setNeedsDisplay];
}

- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
	_pressed = YES;
	[self setNeedsDisplay];
	return [super beginTrackingWithTouch:touch withEvent:event];
}

- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
	_pressed = NO;
	[self setNeedsDisplay];
	BOOL inside = CGRectContainsPoint(self.bounds, [touch locationInView:self]);
	[super endTrackingWithTouch:touch withEvent:event];
	if (inside) {
		[self sendActionsForControlEvents:UIControlEventTouchUpInside];
	}
}

- (void)cancelTrackingWithEvent:(UIEvent *)event {
	_pressed = NO;
	[self setNeedsDisplay];
	[super cancelTrackingWithEvent:event];
}

- (void)drawRect:(CGRect)rect {
	CGRect bounds = self.bounds;
	CGFloat size = MIN(bounds.size.width, bounds.size.height);
	CGRect square = CGRectMake((bounds.size.width - size) / 2.0f, (bounds.size.height - size) / 2.0f, size, size);

	/* Outer ring. */
	CGFloat ringInset = 2.0f;
	UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(square, ringInset, ringInset)];
	[[UIColor colorWithWhite:1.0f alpha:0.92f] setStroke];
	[ring setLineWidth:3.0f];
	[ring stroke];

	UIColor *innerColor = [UIColor whiteColor];
	if (self.videoMode) {
		innerColor = RLColorRGBA(255.0f, 59.0f, 48.0f, 1.0f);
	}
	CGFloat inset = _pressed ? 12.0f : 7.0f;
	CGRect innerRect = CGRectInset(square, inset, inset);

	if (self.videoMode && self.recording) {
		CGFloat side = square.size.width * 0.42f;
		CGRect roundedRect = CGRectMake(CGRectGetMidX(square) - side / 2.0f,
										CGRectGetMidY(square) - side / 2.0f,
										side, side);
		UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:roundedRect cornerRadius:side * 0.16f];
		[innerColor setFill];
		[path fill];
	} else {
		UIBezierPath *inner = [UIBezierPath bezierPathWithOvalInRect:innerRect];
		[innerColor setFill];
		[inner fill];
	}
}

@end

#pragma mark - Mode dial

@implementation RLModeDial {
	NSMutableArray *_labels;
}

- (instancetype)initWithTitles:(NSArray *)titles {
	self = [super initWithFrame:CGRectZero];
	if (self) {
		self.backgroundColor = [UIColor clearColor];
		_labels = [[NSMutableArray alloc] init];
		self.titles = titles;
	}
	return self;
}

- (void)setTitles:(NSArray *)titles {
	_titles = [titles copy];
	for (UILabel *label in _labels) {
		[label removeFromSuperview];
	}
	[_labels removeAllObjects];

	NSInteger index = 0;
	for (NSString *title in _titles) {
		UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
		label.textAlignment = NSTextAlignmentCenter;
		label.font = RLFontMedium(12.5f);
		label.backgroundColor = [UIColor clearColor];
		NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
		style.alignment = NSTextAlignmentCenter;
		label.attributedText = [[NSAttributedString alloc] initWithString:[title uppercaseString]
															   attributes:@{
			NSFontAttributeName: RLFontMedium(12.5f),
			NSForegroundColorAttributeName: (index == _selectedIndex ? RLAccentYellow() : [UIColor colorWithWhite:1.0f alpha:0.92f]),
			NSKernAttributeName: @(0.8),
			NSParagraphStyleAttributeName: style
		}];
		[self addSubview:label];
		[_labels addObject:label];
		index++;
	}
	[self setNeedsLayout];
}

- (void)layoutSubviews {
	[super layoutSubviews];
	NSUInteger count = [_labels count];
	if (!count) {
		return;
	}
	CGFloat width = self.bounds.size.width / (CGFloat)count;
	for (NSUInteger i = 0; i < count; i++) {
		UILabel *label = [_labels objectAtIndex:i];
		label.frame = CGRectMake(width * (CGFloat)i, 0.0f, width, self.bounds.size.height);
	}
}

- (void)setSelectedIndex:(NSInteger)selectedIndex {
	[self selectIndex:selectedIndex animated:NO];
}

- (void)selectIndex:(NSInteger)index animated:(BOOL)animated {
	if ([_labels count] == 0) {
		return;
	}
	index = MAX(0, MIN((NSInteger)[_labels count] - 1, index));
	_selectedIndex = index;

	NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
	style.alignment = NSTextAlignmentCenter;

	void (^apply)(void) = ^{
		NSInteger i = 0;
		for (UILabel *label in _labels) {
			NSString *text = [[self.titles objectAtIndex:(NSUInteger)i] uppercaseString];
			label.attributedText = [[NSAttributedString alloc] initWithString:text
																  attributes:@{
				NSFontAttributeName: RLFontMedium(12.5f),
				NSForegroundColorAttributeName: (i == index ? RLAccentYellow() : [UIColor colorWithWhite:1.0f alpha:0.92f]),
				NSKernAttributeName: @(0.8),
				NSParagraphStyleAttributeName: style
			}];
			i++;
		}
	};

	if (animated) {
		[UIView transitionWithView:self duration:0.16 options:UIViewAnimationOptionTransitionCrossDissolve animations:apply completion:nil];
	} else {
		apply();
	}
}

- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
	NSUInteger count = [_labels count];
	if (!count) {
		return;
	}
	CGPoint point = [[touches anyObject] locationInView:self];
	CGFloat width = self.bounds.size.width / (CGFloat)count;
	NSInteger index = (NSInteger)floorf((float)(point.x / width));
	index = MAX(0, MIN((NSInteger)count - 1, index));
	if (index != _selectedIndex) {
		[self selectIndex:index animated:YES];
		if (self.selectionHandler) {
			self.selectionHandler(index);
		}
	}
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
}

- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event {
}

@end

#pragma mark - Zoom pill

@implementation RLZoomPill {
	NSMutableArray *_labels;
}

- (instancetype)initWithTitles:(NSArray *)titles {
	self = [super initWithFrame:CGRectZero];
	if (self) {
		self.backgroundColor = [UIColor clearColor];
		self.titles = titles;
	}
	return self;
}

- (void)setTitles:(NSArray *)titles {
	_titles = titles;
	for (UILabel *label in _labels) {
		[label removeFromSuperview];
	}
	_labels = [[NSMutableArray alloc] init];
	NSInteger index = 0;
	for (NSString *title in _titles) {
		UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
		label.text = title;
		label.textAlignment = NSTextAlignmentCenter;
		label.font = RLFontMedium(11.0f);
		label.textColor = (index == _selectedIndex) ? RLAccentYellow() : [UIColor colorWithWhite:1.0f alpha:0.9f];
		label.backgroundColor = [UIColor clearColor];
		[self addSubview:label];
		[_labels addObject:label];
		index++;
	}
	[self setNeedsLayout];
}

- (CGFloat)segmentWidth {
	return 34.0f;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat segment = [self segmentWidth];
	CGFloat height = self.bounds.size.height;
	for (NSUInteger i = 0; i < [_labels count]; i++) {
		UILabel *label = [_labels objectAtIndex:i];
		label.frame = CGRectMake(4.0f + segment * (CGFloat)i, 0.0f, segment, height);
	}
}

- (void)setSelectedIndex:(NSInteger)selectedIndex {
	_selectedIndex = MAX(0, MIN((NSInteger)[_labels count] - 1, selectedIndex));
	NSInteger i = 0;
	for (UILabel *label in _labels) {
		label.textColor = (i == selectedIndex) ? RLAccentYellow() : [UIColor colorWithWhite:1.0f alpha:0.9f];
		i++;
	}
	[self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
	CGRect bounds = self.bounds;
	RLDrawCapsule(bounds, bounds.size.height / 2.0f, [UIColor colorWithWhite:0.0f alpha:0.32f], nil, 0.0f);

	if (_selectedIndex >= 0 && _selectedIndex < (NSInteger)[_labels count]) {
		CGFloat segment = [self segmentWidth];
		CGFloat diameter = bounds.size.height - 6.0f;
		CGRect highlight = CGRectMake(4.0f + segment * (CGFloat)_selectedIndex + (segment - diameter) / 2.0f,
									  3.0f, diameter, diameter);
		UIBezierPath *path = [UIBezierPath bezierPathWithOvalInRect:highlight];
		[[UIColor colorWithWhite:0.0f alpha:0.45f] setFill];
		[path fill];
	}
}

- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
	if (![_labels count]) {
		return;
	}
	CGPoint point = [[touches anyObject] locationInView:self];
	CGFloat segment = [self segmentWidth];
	NSInteger index = (NSInteger)floorf((float)((point.x - 4.0f) / segment));
	index = MAX(0, MIN((NSInteger)[_labels count] - 1, index));
	if (index != _selectedIndex) {
		self.selectedIndex = index;
		if (self.selectionHandler) {
			self.selectionHandler(index);
		}
	}
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
}

@end

#pragma mark - Thumbnail

@implementation RLThumbnailButton {
	UIImageView *_imageView;
}

- (instancetype)initWithFrame:(CGRect)frame {
	self = [super initWithFrame:frame];
	if (self) {
		self.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.35f];
		self.layer.cornerRadius = 4.0f;
		self.layer.masksToBounds = YES;
		self.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.75f].CGColor;
		self.layer.borderWidth = 1.0f;

		_imageView = [[UIImageView alloc] initWithFrame:self.bounds];
		_imageView.contentMode = UIViewContentModeScaleAspectFill;
		_imageView.clipsToBounds = YES;
		_imageView.userInteractionEnabled = NO;
		[self addSubview:_imageView];
	}
	return self;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	_imageView.frame = self.bounds;
}

- (void)setThumbnail:(UIImage *)image {
	_imageView.image = image;
}

- (void)setHighlighted:(BOOL)highlighted {
	[super setHighlighted:highlighted];
	self.alpha = highlighted ? 0.6f : 1.0f;
}

@end

#pragma mark - Grid

@implementation RLGridOverlayView

- (instancetype)initWithFrame:(CGRect)frame {
	self = [super initWithFrame:frame];
	if (self) {
		self.backgroundColor = [UIColor clearColor];
		self.userInteractionEnabled = NO;
		self.opaque = NO;
	}
	return self;
}

- (void)drawRect:(CGRect)rect {
	CGRect bounds = self.bounds;
	[[UIColor colorWithWhite:1.0f alpha:0.35f] setStroke];
	UIBezierPath *path = [UIBezierPath bezierPath];
	CGFloat lineWidth = 0.5f / [UIScreen mainScreen].scale * 2.0f;

	CGFloat xs[2] = {bounds.size.width / 3.0f, bounds.size.width * 2.0f / 3.0f};
	for (NSUInteger i = 0; i < 2; i++) {
		[path moveToPoint:CGPointMake(xs[i], 0.0f)];
		[path addLineToPoint:CGPointMake(xs[i], bounds.size.height)];
	}
	CGFloat ys[2] = {bounds.size.height / 3.0f, bounds.size.height * 2.0f / 3.0f};
	for (NSUInteger i = 0; i < 2; i++) {
		[path moveToPoint:CGPointMake(0.0f, ys[i])];
		[path addLineToPoint:CGPointMake(bounds.size.width, ys[i])];
	}
	[path setLineWidth:lineWidth];
	[path stroke];
}

@end

#pragma mark - Panel

@implementation RLPanelView

- (instancetype)initWithFrame:(CGRect)frame {
	self = [super initWithFrame:frame];
	if (self) {
		self.backgroundColor = [UIColor colorWithWhite:0.06f alpha:0.90f];
		self.layer.cornerRadius = 12.0f;
		self.layer.masksToBounds = YES;
		self.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.10f].CGColor;
		self.layer.borderWidth = 0.5f;
	}
	return self;
}

@end
