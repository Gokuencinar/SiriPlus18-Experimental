#import <Foundation/Foundation.h>
@class WKWebViewConfiguration;
@interface SP18WebAccountSession : NSObject
+ (instancetype)sharedSession;
- (WKWebViewConfiguration *)newConfiguration;
- (BOOL)managingAccount;
+ (NSURLRequest *)temporaryRequest;
- (void)showAccount;
- (void)settingsDidChange:(NSString *)event;
- (void)inspectState;
@end
