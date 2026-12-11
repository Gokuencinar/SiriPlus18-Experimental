#import <Foundation/Foundation.h>

typedef void (^SP18Completion)(NSString *text, NSError *error);
@interface SP18Client : NSObject <NSURLSessionTaskDelegate>
@property(nonatomic,copy) void (^eventHandler)(NSString *event);
- (void)request:(NSString *)prompt settings:(NSDictionary *)settings completion:(SP18Completion)completion;
- (void)cancel;
- (void)reset;
@end
