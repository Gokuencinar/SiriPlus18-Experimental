#import <Foundation/Foundation.h>
@interface SP18TemporaryTurn : NSObject
@property(nonatomic,copy) void (^eventHandler)(NSString *);
- (void)start:(NSString *)question reply:(void (^)(NSString *))reply;
- (void)cancel;
@end
