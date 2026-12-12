//
//  RLTheme.m
//

#import "RLTheme.h"
#import <math.h>

UIColor *RLColorRGBA(CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
	return [UIColor colorWithRed:(r / 255.0f) green:(g / 255.0f) blue:(b / 255.0f) alpha:a];
}

UIColor *RLAccentYellow(void) {
	return RLColorRGBA(255.0f, 214.0f, 10.0f, 1.0f);
}

UIColor *RLSystemBlue(void) {
	return RLColorRGBA(0.0f, 122.0f, 255.0f, 1.0f);
}

UIColor *RLControlFill(void) {
	return RLColorRGBA(0.0f, 0.0f, 0.0f, 0.30f);
}

UIColor *RLControlBorder(void) {
	return RLColorRGBA(255.0f, 255.0f, 255.0f, 0.30f);
}

UIFont *RLFontRegular(CGFloat size) {
	UIFont *font = [UIFont fontWithName:@"HelveticaNeue" size:size];
	return font ? font : [UIFont systemFontOfSize:size];
}

UIFont *RLFontMedium(CGFloat size) {
	UIFont *font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:size];
	return font ? font : [UIFont boldSystemFontOfSize:size];
}

UIFont *RLFontBold(CGFloat size) {
	UIFont *font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:size];
	return font ? font : [UIFont boldSystemFontOfSize:size];
}

NSString *RLShortenText(NSString *text, NSUInteger maxLength) {
	if (!text) {
		return @"";
	}
	NSString *flat = [text stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
	flat = [flat stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
	flat = [flat stringByReplacingOccurrencesOfString:@"\t" withString:@" "];
	while ([flat rangeOfString:@"  "].location != NSNotFound) {
		flat = [flat stringByReplacingOccurrencesOfString:@"  " withString:@" "];
	}
	if ([flat length] <= maxLength) {
		return flat;
	}
	return [[flat substringToIndex:maxLength] stringByAppendingString:@"\u2026"];
}

NSString *RLFileNameFromURL(NSURL *url, NSString *fallback) {
	NSString *name = [[url path] lastPathComponent];
	if (![name length]) {
		name = [url host];
	}
	if (![name length]) {
		name = fallback ? fallback : @"download";
	}
	return [name stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] ?: name;
}

void RLDrawCapsule(CGRect rect, CGFloat radius, UIColor *fill, UIColor *border, CGFloat borderWidth) {
	UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius];
	if (fill) {
		[fill setFill];
		[path fill];
	}
	if (border && borderWidth > 0.0f) {
		[border setStroke];
		[path setLineWidth:borderWidth];
		[path stroke];
	}
}

/* ----------------------------------------------------------------------- */
#pragma mark - Glyph drawing

static CGPoint RLPt(CGSize size, CGFloat x, CGFloat y) {
	return CGPointMake(x * size.width, y * size.height);
}

static UIBezierPath *RLPolygon(CGSize size, const CGFloat *coords, NSUInteger count) {
	UIBezierPath *path = [UIBezierPath bezierPath];
	for (NSUInteger i = 0; i < count; i++) {
		CGPoint point = RLPt(size, coords[i * 2], coords[i * 2 + 1]);
		if (i == 0) {
			[path moveToPoint:point];
		} else {
			[path addLineToPoint:point];
		}
	}
	[path closePath];
	return path;
}

static UIBezierPath *RLLine(CGSize size, const CGFloat *coords, NSUInteger count) {
	UIBezierPath *path = [UIBezierPath bezierPath];
	for (NSUInteger i = 0; i < count; i++) {
		CGPoint point = RLPt(size, coords[i * 2], coords[i * 2 + 1]);
		if (i == 0) {
			[path moveToPoint:point];
		} else {
			[path addLineToPoint:point];
		}
	}
	[path setLineCapStyle:kCGLineCapRound];
	[path setLineJoinStyle:kCGLineJoinRound];
	return path;
}

static void RLDrawArrowHead(CGSize size, CGPoint tip, CGPoint from, CGFloat length, UIColor *color) {
	CGFloat dx = tip.x - from.x;
	CGFloat dy = tip.y - from.y;
	CGFloat lengthOfVector = sqrtf((float)(dx * dx + dy * dy));
	if (lengthOfVector < 0.001f) {
		return;
	}
	dx /= lengthOfVector;
	dy /= lengthOfVector;
	CGPoint left = CGPointMake(tip.x - dx * length - dy * length * 0.75f,
							   tip.y - dy * length + dx * length * 0.75f);
	CGPoint right = CGPointMake(tip.x - dx * length + dy * length * 0.75f,
								tip.y - dy * length - dx * length * 0.75f);
	UIBezierPath *head = [UIBezierPath bezierPath];
	[head moveToPoint:tip];
	[head addLineToPoint:left];
	[head addLineToPoint:right];
	[head closePath];
	[color setFill];
	[head fill];
}

static void RLDrawBolt(CGSize size, UIColor *color, BOOL slashed) {
	static const CGFloat boltCoords[] = {
		0.56f, 0.02f,
		0.12f, 0.58f,
		0.44f, 0.58f,
		0.38f, 0.98f,
		0.88f, 0.40f,
		0.54f, 0.40f
	};
	UIBezierPath *bolt = RLPolygon(size, boltCoords, 6);
	[color setFill];
	[bolt fill];

	if (slashed) {
		UIBezierPath *slash = [UIBezierPath bezierPath];
		[slash moveToPoint:RLPt(size, 0.10f, 0.90f)];
		[slash addLineToPoint:RLPt(size, 0.90f, 0.10f)];
		[slash setLineCapStyle:kCGLineCapRound];
		[slash setLineWidth:size.width * 0.13f];
		[[UIColor colorWithWhite:0.0f alpha:0.55f] setStroke];
		[slash stroke];

		UIBezierPath *slash2 = [UIBezierPath bezierPath];
		[slash2 moveToPoint:RLPt(size, 0.10f, 0.90f)];
		[slash2 addLineToPoint:RLPt(size, 0.90f, 0.10f)];
		[slash2 setLineCapStyle:kCGLineCapRound];
		[slash2 setLineWidth:size.width * 0.07f];
		[color setStroke];
		[slash2 stroke];
	}
}

static void RLDrawGlyph(NSString *name, CGSize size, UIColor *color) {
	CGFloat width = size.width;
	CGFloat line = MAX(1.0f, width * 0.09f);

	if ([name isEqualToString:@"bolt"]) {
		RLDrawBolt(size, color, NO);
		return;
	}
	if ([name isEqualToString:@"bolt-off"]) {
		RLDrawBolt(size, [color colorWithAlphaComponent:0.55f], YES);
		return;
	}
	if ([name isEqualToString:@"bolt-auto"]) {
		RLDrawBolt(size, color, NO);
		UIBezierPath *dot = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(width * 0.72f, width * 0.72f, width * 0.24f, width * 0.24f)];
		[color setFill];
		[dot fill];
		return;
	}
	if ([name isEqualToString:@"chevron-up"] || [name isEqualToString:@"chevron-down"]) {
		CGFloat upCoords[] = {0.10f, 0.70f, 0.50f, 0.28f, 0.90f, 0.70f};
		CGFloat downCoords[] = {0.10f, 0.30f, 0.50f, 0.72f, 0.90f, 0.30f};
		const CGFloat *coords = [name isEqualToString:@"chevron-up"] ? upCoords : downCoords;
		UIBezierPath *path = RLLine(size, coords, 3);
		[path setLineWidth:line];
		[color setStroke];
		[path stroke];
		return;
	}
	if ([name isEqualToString:@"flip"]) {
		CGFloat radius = width * 0.30f;
		CGPoint center = CGPointMake(width * 0.5f, width * 0.52f);

		UIBezierPath *arc1 = [UIBezierPath bezierPathWithArcCenter:center
														   radius:radius
													   startAngle:M_PI * 0.92f
														 endAngle:M_PI * 0.30f
														clockwise:YES];
		[arc1 setLineWidth:line];
		[color setStroke];
		[arc1 stroke];

		UIBezierPath *arc2 = [UIBezierPath bezierPathWithArcCenter:center
														   radius:radius
													   startAngle:M_PI * 1.92f
														 endAngle:M_PI * 1.30f
														clockwise:YES];
		[arc2 setLineWidth:line];
		[arc2 stroke];

		CGPoint tip1 = CGPointMake(center.x + radius * cosf((float)(M_PI * 0.30f)),
								   center.y + radius * sinf((float)(M_PI * 0.30f)));
		CGPoint from1 = CGPointMake(center.x + radius * cosf((float)(M_PI * 0.42f)),
									center.y + radius * sinf((float)(M_PI * 0.42f)));
		RLDrawArrowHead(size, tip1, from1, width * 0.24f, color);

		CGPoint tip2 = CGPointMake(center.x + radius * cosf((float)(M_PI * 1.30f)),
								   center.y + radius * sinf((float)(M_PI * 1.30f)));
		CGPoint from2 = CGPointMake(center.x + radius * cosf((float)(M_PI * 1.42f)),
									center.y + radius * sinf((float)(M_PI * 1.42f)));
		RLDrawArrowHead(size, tip2, from2, width * 0.24f, color);
		return;
	}
	if ([name isEqualToString:@"grid"]) {
		CGFloat thirds[] = {0.3333f, 0.6667f};
		for (NSUInteger i = 0; i < 2; i++) {
			UIBezierPath *v = [UIBezierPath bezierPath];
			[v moveToPoint:RLPt(size, thirds[i], 0.06f)];
			[v addLineToPoint:RLPt(size, thirds[i], 0.94f)];
			[v setLineWidth:MAX(1.0f, width * 0.06f)];
			[color setStroke];
			[v stroke];

			UIBezierPath *h = [UIBezierPath bezierPath];
			[h moveToPoint:RLPt(size, 0.06f, thirds[i])];
			[h addLineToPoint:RLPt(size, 0.94f, thirds[i])];
			[h setLineWidth:MAX(1.0f, width * 0.06f)];
			[h stroke];
		}
		return;
	}
	if ([name isEqualToString:@"timer"] || [name isEqualToString:@"history"]) {
		UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(width * 0.08f, width * 0.10f, width * 0.84f, width * 0.84f)];
		[circle setLineWidth:line];
		[color setStroke];
		[circle stroke];

		CGFloat hands[] = {0.50f, 0.52f, 0.50f, 0.26f};
		UIBezierPath *h1 = RLLine(size, hands, 2);
		[h1 setLineWidth:line];
		[h1 stroke];

		CGFloat hands2[] = {0.50f, 0.52f, 0.72f, 0.62f};
		UIBezierPath *h2 = RLLine(size, hands2, 2);
		[h2 setLineWidth:line];
		[h2 stroke];
		return;
	}
	if ([name isEqualToString:@"qr"]) {
		CGFloat stroke = MAX(1.2f, width * 0.10f);
		[color setStroke];
		[color setFill];

		CGRect finders[3] = {
			CGRectMake(width * 0.04f, width * 0.04f, width * 0.38f, width * 0.38f),
			CGRectMake(width * 0.58f, width * 0.04f, width * 0.38f, width * 0.38f),
			CGRectMake(width * 0.04f, width * 0.58f, width * 0.38f, width * 0.38f)
		};
		for (NSUInteger i = 0; i < 3; i++) {
			UIBezierPath *outer = [UIBezierPath bezierPathWithRoundedRect:finders[i] cornerRadius:width * 0.06f];
			[outer setLineWidth:stroke];
			[outer stroke];

			CGRect innerRect = CGRectInset(finders[i], width * 0.13f, width * 0.13f);
			UIBezierPath *inner = [UIBezierPath bezierPathWithRoundedRect:innerRect cornerRadius:width * 0.03f];
			[inner fill];
		}

		CGFloat dots[] = {
			0.58f, 0.58f, 0.16f, 0.16f,
			0.80f, 0.58f, 0.16f, 0.16f,
			0.58f, 0.80f, 0.16f, 0.16f,
			0.80f, 0.80f, 0.16f, 0.16f
		};
		for (NSUInteger i = 0; i < 4; i++) {
			CGRect dot = CGRectMake(width * dots[i * 4], width * dots[i * 4 + 1],
									width * dots[i * 4 + 2], width * dots[i * 4 + 3]);
			UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:dot cornerRadius:width * 0.03f];
			[path fill];
		}
		return;
	}
	if ([name isEqualToString:@"filters"]) {
		CGPoint centers[3] = {
			CGPointMake(width * 0.33f, width * 0.36f),
			CGPointMake(width * 0.67f, width * 0.36f),
			CGPointMake(width * 0.50f, width * 0.64f)
		};
		CGFloat radius = width * 0.25f;
		for (NSUInteger i = 0; i < 3; i++) {
			CGRect rect = CGRectMake(centers[i].x - radius, centers[i].y - radius, radius * 2.0f, radius * 2.0f);
			UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:rect];
			[[color colorWithAlphaComponent:0.22f] setFill];
			[circle fill];
			[color setStroke];
			[circle setLineWidth:MAX(1.0f, width * 0.055f)];
			[circle stroke];
		}
		return;
	}
	if ([name isEqualToString:@"download"]) {
		CGFloat arrow[] = {0.50f, 0.06f, 0.50f, 0.60f};
		UIBezierPath *shaft = RLLine(size, arrow, 2);
		[shaft setLineWidth:line];
		[color setStroke];
		[shaft stroke];

		CGFloat head[] = {0.24f, 0.38f, 0.50f, 0.64f, 0.76f, 0.38f};
		UIBezierPath *headPath = RLLine(size, head, 3);
		[headPath setLineWidth:line];
		[headPath stroke];

		CGFloat tray[] = {0.10f, 0.74f, 0.10f, 0.94f, 0.90f, 0.94f, 0.90f, 0.74f};
		UIBezierPath *trayPath = RLLine(size, tray, 4);
		[trayPath setLineWidth:line];
		[trayPath stroke];
		return;
	}
	if ([name isEqualToString:@"copy"]) {
		UIBezierPath *back = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(width * 0.10f, width * 0.06f, width * 0.60f, width * 0.60f) cornerRadius:width * 0.10f];
		[back setLineWidth:MAX(1.2f, width * 0.08f)];
		[color setStroke];
		[back stroke];

		UIBezierPath *front = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(width * 0.30f, width * 0.30f, width * 0.60f, width * 0.60f) cornerRadius:width * 0.10f];
		[front setLineWidth:MAX(1.2f, width * 0.08f)];
		[front stroke];
		return;
	}
	if ([name isEqualToString:@"share"]) {
		CGFloat shaft[] = {0.50f, 0.08f, 0.50f, 0.56f};
		UIBezierPath *line1 = RLLine(size, shaft, 2);
		[line1 setLineWidth:line];
		[color setStroke];
		[line1 stroke];

		CGFloat head[] = {0.30f, 0.28f, 0.50f, 0.08f, 0.70f, 0.28f};
		UIBezierPath *headPath = RLLine(size, head, 3);
		[headPath setLineWidth:line];
		[headPath stroke];

		UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(width * 0.12f, width * 0.40f, width * 0.76f, width * 0.54f) cornerRadius:width * 0.08f];
		[box setLineWidth:MAX(1.2f, width * 0.075f)];
		[box stroke];
		return;
	}
	if ([name isEqualToString:@"search"]) {
		UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(width * 0.08f, width * 0.08f, width * 0.62f, width * 0.62f)];
		[circle setLineWidth:line];
		[color setStroke];
		[circle stroke];

		CGFloat handle[] = {0.64f, 0.64f, 0.92f, 0.92f};
		UIBezierPath *handlePath = RLLine(size, handle, 2);
		[handlePath setLineWidth:line * 1.1f];
		[handlePath stroke];
		return;
	}
	if ([name isEqualToString:@"wifi"]) {
		for (NSUInteger i = 0; i < 3; i++) {
			CGFloat radius = width * (0.20f + 0.16f * (CGFloat)i);
			UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(width * 0.5f, width * 0.82f)
															  radius:radius
														  startAngle:M_PI * 1.25f
															endAngle:M_PI * 1.75f
														   clockwise:YES];
			[arc setLineWidth:MAX(1.2f, width * 0.085f)];
			[arc setLineCapStyle:kCGLineCapRound];
			[color setStroke];
			[arc stroke];
		}
		UIBezierPath *dot = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(width * 0.42f, width * 0.76f, width * 0.16f, width * 0.16f)];
		[color setFill];
		[dot fill];
		return;
	}
	if ([name isEqualToString:@"link"] || [name isEqualToString:@"package"]) {
		UIBezierPath *oval1 = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(width * 0.04f, width * 0.34f, width * 0.46f, width * 0.32f) cornerRadius:width * 0.16f];
		[oval1 setLineWidth:MAX(1.2f, width * 0.075f)];
		[color setStroke];
		[oval1 stroke];

		UIBezierPath *oval2 = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(width * 0.50f, width * 0.34f, width * 0.46f, width * 0.32f) cornerRadius:width * 0.16f];
		[oval2 setLineWidth:MAX(1.2f, width * 0.075f)];
		[oval2 stroke];

		CGFloat bridge[] = {0.36f, 0.50f, 0.64f, 0.50f};
		UIBezierPath *bridgePath = RLLine(size, bridge, 2);
		[bridgePath setLineWidth:MAX(1.2f, width * 0.075f)];
		[bridgePath stroke];
		return;
	}
	if ([name isEqualToString:@"check"]) {
		CGFloat pts[] = {0.12f, 0.52f, 0.40f, 0.80f, 0.88f, 0.22f};
		UIBezierPath *path = RLLine(size, pts, 3);
		[path setLineWidth:line * 1.2f];
		[color setStroke];
		[path stroke];
		return;
	}
	if ([name isEqualToString:@"close"]) {
		CGFloat a[] = {0.16f, 0.16f, 0.84f, 0.84f};
		UIBezierPath *p1 = RLLine(size, a, 2);
		[p1 setLineWidth:line];
		[color setStroke];
		[p1 stroke];

		CGFloat b[] = {0.84f, 0.16f, 0.16f, 0.84f};
		UIBezierPath *p2 = RLLine(size, b, 2);
		[p2 setLineWidth:line];
		[p2 stroke];
		return;
	}
	if ([name isEqualToString:@"stop"] || [name isEqualToString:@"record"]) {
		UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(width * 0.14f, width * 0.14f, width * 0.72f, width * 0.72f) cornerRadius:width * 0.18f];
		[color setFill];
		[path fill];
		return;
	}

	/* Fallback: a soft ring so nothing ever draws blank. */
	UIBezierPath *fallback = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(CGRectMake(0, 0, width, width), line, line)];
	[fallback setLineWidth:line];
	[color setStroke];
	[fallback stroke];
}

UIImage *RLGlyph(NSString *name, CGSize size, UIColor *color) {
	if (size.width <= 0.0f || size.height <= 0.0f) {
		return nil;
	}
	UIGraphicsBeginImageContextWithOptions(size, NO, 0.0f);
	CGContextRef context = UIGraphicsGetCurrentContext();
	CGContextSetAllowsAntialiasing(context, true);
	[[UIColor clearColor] setFill];
	UIRectFill(CGRectMake(0, 0, size.width, size.height));
	RLDrawGlyph(name, size, color ? color : [UIColor whiteColor]);
	UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return image;
}

/* ----------------------------------------------------------------------- */
#pragma mark - Toast

void RLToast(NSString *message) {
	if (![message length]) {
		return;
	}
	void (^show)(void) = ^{
		UIWindow *window = [UIApplication sharedApplication].keyWindow;
		if (!window) {
			return;
		}
		UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
		label.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.82f];
		label.textColor = [UIColor whiteColor];
		label.font = RLFontMedium(13.0f);
		label.textAlignment = NSTextAlignmentCenter;
		label.numberOfLines = 0;
		label.text = message;
		label.alpha = 0.0f;
		label.layer.cornerRadius = 13.0f;
		label.layer.masksToBounds = YES;

		CGFloat maxWidth = window.bounds.size.width - 48.0f;
		CGSize textSize = [message boundingRectWithSize:CGSizeMake(maxWidth - 28.0f, CGFLOAT_MAX)
											   options:NSStringDrawingUsesLineFragmentOrigin
											attributes:@{NSFontAttributeName: label.font}
											   context:nil].size;
		CGFloat width = ceilf((float)textSize.width) + 28.0f;
		CGFloat height = MAX(34.0f, ceilf((float)textSize.height) + 16.0f);
		label.frame = CGRectMake(floorf((float)((window.bounds.size.width - width) / 2.0f)),
								 window.bounds.size.height - height - 92.0f,
								 width,
								 height);
		[window addSubview:label];

		[UIView animateWithDuration:0.18 animations:^{
			label.alpha = 1.0f;
		} completion:^(BOOL finished) {
			[UIView animateWithDuration:0.25 delay:1.4 options:0 animations:^{
				label.alpha = 0.0f;
			} completion:^(BOOL done) {
				[label removeFromSuperview];
			}];
		}];
	};

	if ([NSThread isMainThread]) {
		show();
	} else {
		dispatch_async(dispatch_get_main_queue(), show);
	}
}
