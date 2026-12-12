//
//  RLResultViewController.h
//  Rollie
//

#import <UIKit/UIKit.h>
#import "RLLinkParser.h"

@interface RLResultViewController : UIViewController

- (instancetype)initWithLink:(RLLink *)link;

/* Called after the sheet closes so the scanner can resume. */
@property (nonatomic, copy) void (^onFinish)(void);

@end
