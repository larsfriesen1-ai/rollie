//
//  Tweak.xm
//  Rollie
//
//  Loads only inside the stock Camera app (com.apple.camera). We deliberately
//  hook nothing but two classes that are guaranteed to exist, so the tweak
//  can't break the camera on any iOS 7 build.
//

#import <UIKit/UIKit.h>
#import "RLPresenter.h"

static void RLRollieAttach(UIWindow *window) {
	@try {
		[[RLPresenter shared] attachToWindow:window];
	} @catch (NSException *exception) {
	}
}

%hook UIWindow

- (void)makeKeyAndVisible {
	%orig;
	RLRollieAttach(self);
}

- (void)becomeKeyWindow {
	%orig;
	RLRollieAttach(self);
}

%end

%hook UIViewController

- (void)viewDidAppear:(BOOL)animated {
	%orig;
	RLRollieAttach(self.view.window);
}

%end

%ctor {
	%init;

	/* The camera's window already exists by the time the view appears, but
	   a delayed sweep covers the case where the tweak loads mid-session. */
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		RLRollieAttach([UIApplication sharedApplication].keyWindow);
	});
}
