//
//  RLHistoryStore.h
//  Rollie
//

#import <Foundation/Foundation.h>

@interface RLHistoryEntry : NSObject

@property (nonatomic, copy) NSString *payload;
@property (nonatomic, copy) NSString *kindTitle;
@property (nonatomic, strong) NSDate *date;

@end

@interface RLHistoryStore : NSObject

+ (instancetype)sharedStore;

/* Newest first. */
- (NSArray *)entries;
- (void)addPayload:(NSString *)payload kindTitle:(NSString *)kindTitle;
- (void)clear;

@end
