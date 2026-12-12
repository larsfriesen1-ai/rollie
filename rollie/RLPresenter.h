//
//  RLPresenter.h
//  Rollie
//
//  Injects the QR button into the stock Camera chrome and presents the
//  Rollie scanner.
//

#import <UIKit/UIKit.h>

@interface RLPresenter : NSObject

+ (instancetype)shared;

/* Idempotent: safe to call from every -viewDidAppear: in the Camera app. */
- (void)attachToWindow:(UIWindow *)window;

- (void)presentScanner;

@end
