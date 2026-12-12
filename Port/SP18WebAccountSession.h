#import <Foundation/Foundation.h>
@interface SP18WebAccountSession : NSObject
+ (instancetype)sharedSession;
- (void)showAccount;
- (void)settingsDidChange:(NSString *)event;
- (void)inspectState;
@end
