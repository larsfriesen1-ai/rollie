//
//  RLHistoryStore.m
//

#import "RLHistoryStore.h"

static NSString *const kRLHistoryPath = @"/var/mobile/Library/Rollie/history.plist";
static const NSUInteger kRLHistoryLimit = 200;

@implementation RLHistoryEntry

- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
	self = [super init];
	if (self) {
		_payload = [[dictionary objectForKey:@"Payload"] copy];
		_kindTitle = [[dictionary objectForKey:@"Kind"] copy];
		id stamp = [dictionary objectForKey:@"Date"];
		_date = [stamp isKindOfClass:[NSDate class]] ? stamp : [NSDate date];
	}
	return self;
}

- (NSDictionary *)dictionaryRepresentation {
	return @{
		@"Payload": self.payload ? self.payload : @"",
		@"Kind": self.kindTitle ? self.kindTitle : @"",
		@"Date": self.date ? self.date : [NSDate date]
	};
}

@end

@implementation RLHistoryStore {
	NSMutableArray *_cache;
}

+ (instancetype)sharedStore {
	static RLHistoryStore *store = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		store = [[RLHistoryStore alloc] init];
	});
	return store;
}

- (instancetype)init {
	self = [super init];
	if (self) {
		_cache = [[NSMutableArray alloc] init];
		[self reload];
	}
	return self;
}

- (void)reload {
	[_cache removeAllObjects];
	NSArray *disk = [NSArray arrayWithContentsOfFile:kRLHistoryPath];
	if (![disk isKindOfClass:[NSArray class]]) {
		return;
	}
	for (id item in disk) {
		if ([item isKindOfClass:[NSDictionary class]]) {
			RLHistoryEntry *entry = [[RLHistoryEntry alloc] initWithDictionary:item];
			if ([entry.payload length]) {
				[_cache addObject:entry];
			}
		}
	}
}

- (NSArray *)entries {
	return [NSArray arrayWithArray:_cache];
}

- (void)addPayload:(NSString *)payload kindTitle:(NSString *)kindTitle {
	if (![payload length]) {
		return;
	}
	/* Don't stack up identical scans. */
	if ([_cache count]) {
		RLHistoryEntry *newest = [_cache objectAtIndex:0];
		if ([newest.payload isEqualToString:payload]) {
			newest.date = [NSDate date];
			[self persist];
			return;
		}
	}

	RLHistoryEntry *entry = [[RLHistoryEntry alloc] init];
	entry.payload = payload;
	entry.kindTitle = kindTitle;
	entry.date = [NSDate date];
	[_cache insertObject:entry atIndex:0];

	while ([_cache count] > kRLHistoryLimit) {
		[_cache removeLastObject];
	}
	[self persist];
}

- (void)clear {
	[_cache removeAllObjects];
	[self persist];
}

- (void)persist {
	NSString *directory = [kRLHistoryPath stringByDeletingLastPathComponent];
	[[NSFileManager defaultManager] createDirectoryAtPath:directory
							  withIntermediateDirectories:YES
											   attributes:nil
													error:NULL];

	NSMutableArray *serialized = [NSMutableArray arrayWithCapacity:[_cache count]];
	for (RLHistoryEntry *entry in _cache) {
		[serialized addObject:[entry dictionaryRepresentation]];
	}
	[serialized writeToFile:kRLHistoryPath atomically:YES];
}

@end
