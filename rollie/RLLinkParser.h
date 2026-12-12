//
//  RLLinkParser.h
//  Rollie
//
//  Turns a raw QR / barcode payload into a typed, actionable link:
//  websites, file downloads, Cydia packages, App Store links, Wi-Fi
//  credentials, contacts, phone numbers, SMS, e-mail, map coordinates,
//  one-time-password tokens, magnets and plain text.
//

#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, RLLinkKind) {
	RLLinkKindText = 0,
	RLLinkKindWeb,
	RLLinkKindFile,
	RLLinkKindEmail,
	RLLinkKindPhone,
	RLLinkKindSMS,
	RLLinkKindGeo,
	RLLinkKindWiFi,
	RLLinkKindContact,
	RLLinkKindCydia,
	RLLinkKindAppStore,
	RLLinkKindDeepLink,
	RLLinkKindProduct,
	RLLinkKindOTP,
	RLLinkKindMagnet
};

/* Action identifiers understood by RLResultViewController. */
extern NSString *const RLActionOpen;        /* open in the matching app   */
extern NSString *const RLActionCopy;        /* copy the payload           */
extern NSString *const RLActionShare;       /* share sheet                */
extern NSString *const RLActionDownload;    /* download to /var/mobile    */
extern NSString *const RLActionSearch;      /* search the web             */
extern NSString *const RLActionSavePhotos;  /* save image to Camera Roll  */
extern NSString *const RLActionCall;
extern NSString *const RLActionMessage;
extern NSString *const RLActionMail;
extern NSString *const RLActionMaps;
extern NSString *const RLActionWiFi;
extern NSString *const RLActionContact;
extern NSString *const RLActionOTP;

@interface RLAction : NSObject

@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *glyph;

+ (instancetype)actionWithIdentifier:(NSString *)identifier title:(NSString *)title glyph:(NSString *)glyph;

@end

@interface RLLink : NSObject

@property (nonatomic, copy) NSString *payload;
@property (nonatomic, copy) NSString *kindTitle;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, assign) RLLinkKind kind;
@property (nonatomic, assign) BOOL isDownload;
@property (nonatomic, copy) NSString *openURLString;
@property (nonatomic, copy) NSString *fileName;
@property (nonatomic, copy) NSString *wifiSSID;
@property (nonatomic, copy) NSString *wifiPassword;
@property (nonatomic, copy) NSString *wifiSecurity;
@property (nonatomic, strong) NSArray *actions;

+ (instancetype)linkWithPayload:(NSString *)payload;

/* Best-effort scheme prefix ("https", "cydia", ...) for the detail row. */
- (NSString *)schemeDescription;

@end
