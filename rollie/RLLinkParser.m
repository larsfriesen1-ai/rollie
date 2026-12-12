//
//  RLLinkParser.m
//

#import "RLLinkParser.h"
#import "RLTheme.h"

NSString *const RLActionOpen = @"open";
NSString *const RLActionCopy = @"copy";
NSString *const RLActionShare = @"share";
NSString *const RLActionDownload = @"download";
NSString *const RLActionSearch = @"search";
NSString *const RLActionSavePhotos = @"savephotos";
NSString *const RLActionCall = @"call";
NSString *const RLActionMessage = @"message";
NSString *const RLActionMail = @"mail";
NSString *const RLActionMaps = @"maps";
NSString *const RLActionWiFi = @"wifi";
NSString *const RLActionContact = @"contact";
NSString *const RLActionOTP = @"otp";

@implementation RLAction

+ (instancetype)actionWithIdentifier:(NSString *)identifier title:(NSString *)title glyph:(NSString *)glyph {
	RLAction *action = [[RLAction alloc] init];
	action.identifier = identifier;
	action.title = title;
	action.glyph = glyph;
	return action;
}

@end

static NSString *RLTrim(NSString *string) {
	return [string stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSArray *RLDownloadExtensions(void) {
	static NSArray *extensions = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		extensions = @[
			@"zip", @"rar", @"7z", @"tar", @"gz", @"bz2", @"xz", @"deb", @"ipa", @"apk",
			@"dmg", @"ipsw", @"iso", @"pdf", @"doc", @"docx", @"xls", @"xlsx", @"ppt", @"pptx",
			@"txt", @"csv", @"rtf", @"epub", @"mobi", @"mp3", @"m4a", @"wav", @"aac", @"flac",
			@"mp4", @"mov", @"avi", @"mkv", @"webm", @"png", @"jpg", @"jpeg", @"gif", @"webp",
			@"heic", @"bmp", @"json", @"xml", @"plist", @"dylib", @"exe", @"msi", @"bin"
		];
	});
	return extensions;
}

@interface RLLink ()
+ (void)parseWiFiInto:(RLLink *)link payload:(NSString *)payload;
+ (NSString *)contactNameForPayload:(NSString *)payload;
+ (NSString *)otpNameForURL:(NSURL *)url;
+ (NSString *)queryValueForKey:(NSString *)key inURL:(NSURL *)url;
+ (NSString *)matmsgValue:(NSString *)key payload:(NSString *)payload;
+ (NSString *)readableURLString:(NSString *)string;
- (void)buildActions;
- (BOOL)isImageDownload;
@end

@implementation RLLink

+ (instancetype)linkWithPayload:(NSString *)rawPayload {
	RLLink *link = [[RLLink alloc] init];
	NSString *payload = RLTrim(rawPayload ? rawPayload : @"");
	link.payload = payload;

	NSString *lower = [payload lowercaseString];
	NSURL *url = nil;
	if ([payload length] && [payload rangeOfString:@" "].location == NSNotFound) {
		url = [NSURL URLWithString:payload];
	}
	if (!url && [payload length]) {
		NSString *escaped = [payload stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
		url = [NSURL URLWithString:escaped];
	}
	NSString *scheme = [[url scheme] lowercaseString];

	/* Wi-Fi ------------------------------------------------------------- */
	if ([lower hasPrefix:@"wifi:"]) {
		link.kind = RLLinkKindWiFi;
		link.kindTitle = @"Wi-Fi Network";
		[self parseWiFiInto:link payload:payload];
		[link buildActions];
		return link;
	}

	/* Contacts ---------------------------------------------------------- */
	if ([lower hasPrefix:@"begin:vcard"] || [lower hasPrefix:@"mecard:"]) {
		link.kind = RLLinkKindContact;
		link.kindTitle = @"Contact";
		link.title = [self contactNameForPayload:payload];
		link.subtitle = [RLShortenText(payload, 48) copy];
		[link buildActions];
		return link;
	}

	/* One-time passwords ------------------------------------------------ */
	if ([lower hasPrefix:@"otpauth://"]) {
		link.kind = RLLinkKindOTP;
		link.kindTitle = @"One-Time Password";
		link.title = [self otpNameForURL:url];
		link.subtitle = @"Authenticator token";
		link.openURLString = payload;
		[link buildActions];
		return link;
	}

	/* Magnets ----------------------------------------------------------- */
	if ([lower hasPrefix:@"magnet:?"]) {
		link.kind = RLLinkKindMagnet;
		link.kindTitle = @"Magnet Link";
		link.title = [self queryValueForKey:@"dn" inURL:url] ?: @"Magnet link";
		link.subtitle = @"BitTorrent";
		link.openURLString = payload;
		[link buildActions];
		return link;
	}

	/* Phone ------------------------------------------------------------- */
	if ([lower hasPrefix:@"tel:"] || [lower hasPrefix:@"telprompt:"]) {
		link.kind = RLLinkKindPhone;
		link.kindTitle = @"Phone Number";
		link.title = [payload substringFromIndex:4];
		link.subtitle = @"Tap to call";
		link.openURLString = [NSString stringWithFormat:@"tel://%@", link.title];
		[link buildActions];
		return link;
	}

	/* SMS --------------------------------------------------------------- */
	if ([lower hasPrefix:@"sms:"] || [lower hasPrefix:@"smsto:"]) {
		NSString *body = [payload substringFromIndex:[lower hasPrefix:@"sms:"] ? 4 : 6];
		link.kind = RLLinkKindSMS;
		link.kindTitle = @"Text Message";
		link.title = [body componentsSeparatedByString:@":"].firstObject;
		link.subtitle = @"Tap to message";
		link.openURLString = payload;
		[link buildActions];
		return link;
	}

	/* E-mail ------------------------------------------------------------ */
	if ([lower hasPrefix:@"mailto:"] || [lower hasPrefix:@"matmsg:"]) {
		link.kind = RLLinkKindEmail;
		link.kindTitle = @"E-mail";
		NSString *address = [payload substringFromIndex:7];
		if ([lower hasPrefix:@"matmsg:"]) {
			address = [self matmsgValue:@"TO" payload:payload] ?: @"";
			link.openURLString = [NSString stringWithFormat:@"mailto:%@", address];
		} else {
			link.openURLString = payload;
		}
		link.title = [address length] ? address : @"E-mail address";
		link.subtitle = @"Tap to compose";
		[link buildActions];
		return link;
	}

	/* Coordinates ------------------------------------------------------- */
	if ([lower hasPrefix:@"geo:"] || [lower hasPrefix:@"maps:"]) {
		link.kind = RLLinkKindGeo;
		link.kindTitle = @"Location";
		NSString *coords = [[payload componentsSeparatedByString:@":"] lastObject];
		link.title = coords;
		link.subtitle = @"Tap to open Maps";
		link.openURLString = [NSString stringWithFormat:@"http://maps.apple.com/?ll=%@", [coords stringByReplacingOccurrencesOfString:@"?q=" withString:@""]];
		[link buildActions];
		return link;
	}

	/* Cydia / package managers ------------------------------------------ */
	NSArray *packageSchemes = @[@"cydia", @"sileo", @"zbra", @"installer", @"apt"];
	BOOL isPackageScheme = scheme && [packageSchemes containsObject:scheme];
	BOOL isDebFile = [[[url path] pathExtension] caseInsensitiveCompare:@"deb"] == NSOrderedSame;
	if (isPackageScheme || isDebFile) {
		link.kind = RLLinkKindCydia;
		link.kindTitle = isDebFile ? @"Cydia Package" : @"Package Manager";
		link.isDownload = isDebFile && ![scheme isEqualToString:@"cydia"];
		link.title = isDebFile ? RLFileNameFromURL(url, @"package.deb") : payload;
		link.subtitle = isDebFile ? @"Debian package" : @"Opens your package manager";
		link.openURLString = payload;
		link.fileName = isDebFile ? RLFileNameFromURL(url, @"package.deb") : nil;
		[link buildActions];
		return link;
	}

	/* App Store --------------------------------------------------------- */
	NSArray *storeSchemes = @[@"itms-apps", @"itms", @"itms-services"];
	BOOL isStore = scheme && [storeSchemes containsObject:scheme];
	BOOL isStoreWeb = ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) &&
		([[url host] rangeOfString:@"itunes.apple.com"].location != NSNotFound ||
		 [[url host] rangeOfString:@"apps.apple.com"].location != NSNotFound);
	if (isStore || isStoreWeb) {
		link.kind = RLLinkKindAppStore;
		link.kindTitle = @"App Store";
		link.title = @"App Store link";
		link.subtitle = [url host] ? [url host] : @"Open in the App Store";
		link.openURLString = payload;
		[link buildActions];
		return link;
	}

	/* Plain web --------------------------------------------------------- */
	NSArray *webSchemes = @[@"http", @"https", @"ftp"];
	if (scheme && [webSchemes containsObject:scheme]) {
		NSString *extension = [[[url path] pathExtension] lowercaseString];
		BOOL download = [extension length] && [RLDownloadExtensions() containsObject:extension];
		link.kind = download ? RLLinkKindFile : RLLinkKindWeb;
		link.kindTitle = download ? @"File Download" : @"Website";
		link.isDownload = download;
		link.openURLString = payload;
		link.fileName = download ? RLFileNameFromURL(url, @"download") : nil;
		link.title = download ? link.fileName : ([url host] ? [url host] : @"Website");
		link.subtitle = [self readableURLString:payload];
		[link buildActions];
		return link;
	}

	if ([lower hasPrefix:@"file:"]) {
		link.kind = RLLinkKindFile;
		link.kindTitle = @"Local File";
		link.isDownload = NO;
		link.openURLString = payload;
		link.fileName = RLFileNameFromURL(url, @"file");
		link.title = link.fileName;
		link.subtitle = [url path];
		[link buildActions];
		return link;
	}

	/* Any other custom scheme ------------------------------------------- */
	if (scheme && [scheme length] > 1 && [payload rangeOfString:@"://"].location != NSNotFound) {
		link.kind = RLLinkKindDeepLink;
		link.kindTitle = @"App Link";
		link.title = [scheme uppercaseString];
		link.subtitle = [RLShortenText(payload, 60) copy];
		link.openURLString = payload;
		[link buildActions];
		return link;
	}

	/* Barcode / product number ------------------------------------------ */
	NSCharacterSet *nonDigits = [[NSCharacterSet decimalDigitCharacterSet] invertedSet];
	if ([payload length] >= 8 && [payload length] <= 14 && [payload rangeOfCharacterFromSet:nonDigits].location == NSNotFound) {
		link.kind = RLLinkKindProduct;
		link.kindTitle = @"Product Code";
		link.title = payload;
		link.subtitle = @"EAN / UPC barcode";
		[link buildActions];
		return link;
	}

	/* Anything else is text -------------------------------------------- */
	link.kind = RLLinkKindText;
	link.kindTitle = @"Text";
	link.title = [RLShortenText(payload, 40) copy];
	link.subtitle = [NSString stringWithFormat:@"%lu characters", (unsigned long)[payload length]];
	[link buildActions];
	return link;
}

#pragma mark - Parsing helpers

+ (void)parseWiFiInto:(RLLink *)link payload:(NSString *)payload {
	NSString *body = [payload substringFromIndex:5];
	NSMutableDictionary *fields = [NSMutableDictionary dictionary];

	/* WIFI:T:WPA;S:MyNet;P:secret;H:true;;  -- values may be escaped. */
	NSMutableString *current = [NSMutableString string];
	NSString *key = nil;
	BOOL escaping = NO;
	for (NSUInteger i = 0; i < [body length]; i++) {
		unichar c = [body characterAtIndex:i];
		if (escaping) {
			[current appendFormat:@"%C", c];
			escaping = NO;
			continue;
		}
		if (c == '\\') {
			escaping = YES;
			continue;
		}
		if (c == ':' && !key) {
			key = [current uppercaseString];
			[current setString:@""];
			continue;
		}
		if (c == ';') {
			if (key) {
				[fields setObject:[NSString stringWithString:current] forKey:key];
			}
			key = nil;
			[current setString:@""];
			continue;
		}
		[current appendFormat:@"%C", c];
	}
	if (key && [current length]) {
		[fields setObject:[NSString stringWithString:current] forKey:key];
	}

	NSString *ssid = [fields objectForKey:@"S"] ?: @"Hidden network";
	NSString *password = [fields objectForKey:@"P"] ?: @"";
	NSString *security = [fields objectForKey:@"T"] ?: @"";
	link.wifiSSID = ssid;
	link.wifiPassword = password;
	link.wifiSecurity = [security length] ? security : @"nopass";
	link.title = ssid;
	link.subtitle = [NSString stringWithFormat:@"%@%@", link.wifiSecurity,
					 [password length] ? @" \u00b7 password included" : @" \u00b7 open network"];
}

+ (NSString *)contactNameForPayload:(NSString *)payload {
	for (NSString *line in [payload componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
		NSString *upper = [line uppercaseString];
		if ([upper hasPrefix:@"FN:"] || [upper hasPrefix:@"N:"]) {
			NSString *value = [[line substringFromIndex:([upper hasPrefix:@"FN:"] ? 3 : 2)] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
			NSArray *parts = [value componentsSeparatedByString:@";"];
			NSMutableArray *pieces = [NSMutableArray array];
			for (NSString *part in parts) {
				if ([part length]) {
					[pieces addObject:part];
				}
			}
			if ([pieces count]) {
				return [pieces componentsJoinedByString:@" "];
			}
		}
	}
	return @"Contact card";
}

+ (NSString *)otpNameForURL:(NSURL *)url {
	NSString *label = [[url path] lastPathComponent];
	return [label length] ? [label stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] : @"One-time password";
}

+ (NSString *)queryValueForKey:(NSString *)key inURL:(NSURL *)url {
	NSString *query = [url query];
	if (![query length]) {
		return nil;
	}
	for (NSString *pair in [query componentsSeparatedByString:@"&"]) {
		NSArray *bits = [pair componentsSeparatedByString:@"="];
		if ([bits count] == 2 && [[[bits objectAtIndex:0] lowercaseString] isEqualToString:key]) {
			return [[bits objectAtIndex:1] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
		}
	}
	return nil;
}

+ (NSString *)matmsgValue:(NSString *)key payload:(NSString *)payload {
	NSString *upper = [payload uppercaseString];
	NSString *needle = [NSString stringWithFormat:@"%@:", key];
	NSRange range = [upper rangeOfString:needle];
	if (range.location == NSNotFound) {
		return nil;
	}
	NSString *rest = [payload substringFromIndex:NSMaxRange(range)];
	NSRange end = [rest rangeOfString:@";"];
	return end.location == NSNotFound ? rest : [rest substringToIndex:end.location];
}

+ (NSString *)readableURLString:(NSString *)string {
	NSString *readable = [string stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
	return readable ? readable : string;
}

#pragma mark - Actions

- (void)buildActions {
	NSMutableArray *actions = [NSMutableArray array];

	switch (self.kind) {
		case RLLinkKindWeb:
			[actions addObject:[RLAction actionWithIdentifier:RLActionOpen title:@"Open in Safari" glyph:@"link"]];
			[actions addObject:[RLAction actionWithIdentifier:RLActionDownload title:@"Download the Page" glyph:@"download"]];
			break;
		case RLLinkKindFile:
			[actions addObject:[RLAction actionWithIdentifier:RLActionDownload title:@"Download File" glyph:@"download"]];
			[actions addObject:[RLAction actionWithIdentifier:RLActionOpen title:@"Open in Safari" glyph:@"link"]];
			break;
		case RLLinkKindCydia:
			if (self.isDownload) {
				[actions addObject:[RLAction actionWithIdentifier:RLActionDownload title:@"Download .deb" glyph:@"download"]];
				[actions addObject:[RLAction actionWithIdentifier:RLActionOpen title:@"Open Link in Safari" glyph:@"link"]];
			} else {
				[actions addObject:[RLAction actionWithIdentifier:RLActionOpen title:@"Open in Cydia" glyph:@"package"]];
			}
			break;
		case RLLinkKindAppStore:
			[actions addObject:[RLAction actionWithIdentifier:RLActionOpen title:@"Open in App Store" glyph:@"package"]];
			break;
		case RLLinkKindEmail:
			[actions addObject:[RLAction actionWithIdentifier:RLActionMail title:@"Compose E-mail" glyph:@"link"]];
			break;
		case RLLinkKindPhone:
			[actions addObject:[RLAction actionWithIdentifier:RLActionCall title:@"Call Number" glyph:@"link"]];
			break;
		case RLLinkKindSMS:
			[actions addObject:[RLAction actionWithIdentifier:RLActionMessage title:@"Send Message" glyph:@"link"]];
			break;
		case RLLinkKindGeo:
			[actions addObject:[RLAction actionWithIdentifier:RLActionMaps title:@"Open in Maps" glyph:@"link"]];
			break;
		case RLLinkKindWiFi:
			[actions addObject:[RLAction actionWithIdentifier:RLActionWiFi title:@"Copy Password" glyph:@"wifi"]];
			break;
		case RLLinkKindContact:
			[actions addObject:[RLAction actionWithIdentifier:RLActionContact title:@"Copy Contact Card" glyph:@"copy"]];
			break;
		case RLLinkKindOTP:
			[actions addObject:[RLAction actionWithIdentifier:RLActionOTP title:@"Copy One-Time Code" glyph:@"copy"]];
			break;
		case RLLinkKindDeepLink:
		case RLLinkKindMagnet:
			[actions addObject:[RLAction actionWithIdentifier:RLActionOpen title:@"Open Link" glyph:@"link"]];
			break;
		case RLLinkKindProduct:
			[actions addObject:[RLAction actionWithIdentifier:RLActionSearch title:@"Search this Barcode" glyph:@"search"]];
			break;
		case RLLinkKindText:
		default:
			[actions addObject:[RLAction actionWithIdentifier:RLActionCopy title:@"Copy Text" glyph:@"copy"]];
			[actions addObject:[RLAction actionWithIdentifier:RLActionSearch title:@"Search the Web" glyph:@"search"]];
			break;
	}

	if (self.kind != RLLinkKindText && self.kind != RLLinkKindProduct) {
		[actions addObject:[RLAction actionWithIdentifier:RLActionCopy title:@"Copy" glyph:@"copy"]];
	}
	if (self.kind != RLLinkKindWiFi && self.kind != RLLinkKindOTP) {
		[actions addObject:[RLAction actionWithIdentifier:RLActionShare title:@"Share\u2026" glyph:@"share"]];
	}
	if ((self.kind == RLLinkKindFile || self.kind == RLLinkKindWeb) && [self isImageDownload]) {
		[actions addObject:[RLAction actionWithIdentifier:RLActionSavePhotos title:@"Save Image to Camera Roll" glyph:@"download"]];
	}

	self.actions = actions;
}

- (BOOL)isImageDownload {
	NSString *extension = [[self.fileName pathExtension] lowercaseString];
	if (![extension length]) {
		extension = [[[NSURL URLWithString:self.payload] path] pathExtension];
	}
	NSArray *imageExtensions = @[@"png", @"jpg", @"jpeg", @"gif", @"webp", @"bmp", @"heic"];
	return [[extension lowercaseString] length] && [imageExtensions containsObject:[extension lowercaseString]];
}

- (NSString *)schemeDescription {
	NSString *string = self.openURLString ? self.openURLString : self.payload;
	NSRange range = [string rangeOfString:@"://"];
	if (range.location != NSNotFound) {
		return [[string substringToIndex:range.location] lowercaseString];
	}
	NSRange colon = [string rangeOfString:@":"];
	if (colon.location != NSNotFound && colon.location < 12) {
		return [[string substringToIndex:colon.location] lowercaseString];
	}
	return @"text";
}

@end
