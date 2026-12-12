//
//  RLChrome.h
//  Rollie
//
//  Hand-drawn reproductions of the stock iOS 7 camera controls:
//  the translucent pill buttons, the ring shutter, the yellow mode dial,
//  the zoom capsule, the corner thumbnail and the grid overlay.
//

#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, RLPillStyle) {
	/* Outlined capsule with text - the stock "HDR" button. */
	RLPillStyleCapsule = 0,
	/* Filled translucent circle with a glyph - the stock flash button. */
	RLPillStyleCircleFilled,
	/* Outlined circle with a glyph - the stock filters button. */
	RLPillStyleCircleOutline
};

@interface RLPillButton : UIButton

+ (instancetype)buttonWithText:(NSString *)text style:(RLPillStyle)style;
+ (instancetype)buttonWithGlyph:(NSString *)glyph diameter:(CGFloat)diameter style:(RLPillStyle)style;

@property (nonatomic, assign) RLPillStyle pillStyle;
@property (nonatomic, copy) NSString *glyphName;
@property (nonatomic, assign) CGFloat glyphDiameter;
@property (nonatomic, assign) BOOL active;   /* yellow accent */

- (void)setGlyphName:(NSString *)name active:(BOOL)active;

@end

@interface RLShutterButton : UIControl

@property (nonatomic, assign) BOOL videoMode;
@property (nonatomic, assign) BOOL recording;

@end

@interface RLModeDial : UIView

@property (nonatomic, copy) NSArray *titles;
@property (nonatomic, assign) NSInteger selectedIndex;
@property (nonatomic, copy) void (^selectionHandler)(NSInteger index);

- (instancetype)initWithTitles:(NSArray *)titles;
- (void)selectIndex:(NSInteger)index animated:(BOOL)animated;

@end

@interface RLZoomPill : UIView

@property (nonatomic, copy) NSArray *titles;
@property (nonatomic, assign) NSInteger selectedIndex;
@property (nonatomic, copy) void (^selectionHandler)(NSInteger index);

- (instancetype)initWithTitles:(NSArray *)titles;

@end

@interface RLThumbnailButton : UIControl

- (void)setThumbnail:(UIImage *)image;

@end

@interface RLGridOverlayView : UIView
@end

@interface RLPanelView : UIView
@end
