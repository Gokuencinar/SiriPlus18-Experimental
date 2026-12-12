#import "SP18Settings.h"
#import <CoreFoundation/CoreFoundation.h>

NSString *const SP18Domain = @"com.gokuencinar.siriplus18";
NSString *const SP18Changed = @"com.gokuencinar.siriplus18/changed";

NSDictionary *SP18ReadSettings(void) {
    CFPreferencesAppSynchronize((__bridge CFStringRef)SP18Domain);
    NSArray *keys = @[@"enabled", @"localTest", @"workflowTest", @"directInterruption", @"diagnosticNonce", @"webAccountNonce", @"provider", @"apiKey", @"model", @"baseURL", @"instructions"];
    NSDictionary *stored = CFBridgingRelease(CFPreferencesCopyMultiple((__bridge CFArrayRef)keys,
        (__bridge CFStringRef)SP18Domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    NSMutableDictionary *settings = [@{@"enabled":@NO, @"localTest":@NO, @"workflowTest":@NO, @"directInterruption":@YES, @"diagnosticNonce":@"", @"webAccountNonce":@"", @"provider":@"chatgpt-account",
        @"apiKey":@"", @"model":@"", @"baseURL":@"https://api.openai.com/v1",
        @"instructions":@"Responde en el idioma del usuario con texto sencillo y conciso."} mutableCopy];
    for (NSString *key in keys) {
        id value = stored[key];
        if ([key isEqualToString:@"enabled"] || [key isEqualToString:@"localTest"] || [key isEqualToString:@"workflowTest"] || [key isEqualToString:@"directInterruption"]) {
            if ([value isKindOfClass:NSNumber.class]) settings[key] = @([value boolValue]);
        } else if ([value isKindOfClass:NSString.class] && [value length] <= 8192) {
            settings[key] = value;
        }
    }
    if (![@[@"chatgpt-account",@"openai",@"gemini"] containsObject:settings[@"provider"]]) settings[@"provider"] = @"chatgpt-account";
    return settings;
}

void SP18WriteSetting(NSString *key, id value) {
    CFPreferencesSetValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value,
        (__bridge CFStringRef)SP18Domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize((__bridge CFStringRef)SP18Domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)SP18Changed, NULL, NULL, true);
}
