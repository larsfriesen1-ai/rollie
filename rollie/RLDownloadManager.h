//
//  RLDownloadManager.h
//  Rollie
//
//  Downloads anything a QR code points at into /var/mobile/Media/Rollie/
//  Downloads (falls back to the Camera app's Documents folder if the media
//  partition isn't writable).
//

#import <Foundation/Foundation.h>

@interface RLDownloadManager : NSObject

+ (instancetype)sharedManager;

/* Where downloads land. */
+ (NSString *)downloadsDirectory;

/* Interactive download: progress HUD + "Download complete" alert with a
   Share button so files can be handed to iFile / Filza. */
- (void)downloadURLString:(NSString *)urlString suggestedName:(NSString *)name;

/* Silent download; completion is called on the main thread. */
- (void)downloadURLString:(NSString *)urlString
			suggestedName:(NSString *)name
			   completion:(void (^)(NSString *path, NSError *error))completion;

/* Downloads an image and writes it to the Camera Roll. */
- (void)downloadImageAndSave:(NSString *)urlString;

@end
