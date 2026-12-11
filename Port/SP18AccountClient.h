#import <Foundation/Foundation.h>
#import "SP18Client.h"

@interface SP18AccountClient : NSObject
@property(nonatomic,copy) void (^eventHandler)(NSString *event);
- (void)request:(NSString *)prompt fixture:(BOOL)fixture completion:(SP18Completion)completion;
- (void)cancel;
@end
