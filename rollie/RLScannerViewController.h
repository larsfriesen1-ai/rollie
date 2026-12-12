//
//  RLScannerViewController.h
//  Rollie
//
//  A full-screen camera that is laid out to look like the stock iOS 7
//  Camera app, plus live QR / barcode decoding.
//

#import <UIKit/UIKit.h>

@interface RLScannerViewController : UIViewController

/* RLCameraMode to start in (usually RLCameraModeQR). */
- (instancetype)initWithInitialMode:(NSInteger)mode;

/* Called when the scanner closes so the host can restore its chrome. */
@property (nonatomic, copy) void (^dismissHandler)(void);

@end
