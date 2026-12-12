#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <mach-o/dyld.h>
#include <stdatomic.h>
#include <fcntl.h>
#include <unistd.h>
#include <string.h>
#import "SP18Client.h"
#import "SP18Settings.h"
#import "SP18ResponseText.h"
#import "SP18WebAccountSession.h"

static SP18Client *client;
static SP18Client *diagnosticClient;
static NSDictionary *settings;
static __weak id siriController;
static __weak id requestConnection;
static BOOL requestActive;
static BOOL responsePresented;
static NSString *responseText;
static NSUInteger generation;
static NSMutableArray<BOOL (^)(NSString *)> *pending;
static dispatch_queue_t logQueue;
static atomic_uint imageWorkPending;
static atomic_bool hooksReady;
static BOOL connectionInstalled,controllerInstalled;
static BOOL interruptionInstalled,interruptionUnavailable;
static BOOL responseSpeaking;
static BOOL continuousModeReported;
static BOOL DirectInterruption(void) {
    return interruptionInstalled && [settings[@"enabled"] boolValue] && [settings[@"directInterruption"] boolValue] &&
        ![settings[@"localTest"] boolValue] && [settings[@"provider"] isEqualToString:@"chatgpt-account"];
}

static void Event(NSString *event) {
    dispatch_async(logQueue, ^{
        static int fd = -1; static NSUInteger lines;
        if (lines >= 100) return;
        if (fd < 0) fd = open("/var/mobile/Library/Logs/SiriPlus18.jsonl", O_WRONLY|O_CREAT|O_TRUNC|O_NOFOLLOW,0600);
        if (fd < 0) return;
        NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"event":event,@"uptime":@(NSProcessInfo.processInfo.systemUptime)} options:0 error:NULL];
        if (data) { write(fd,data.bytes,data.length); write(fd,"\n",1); lines++; }
    });
}
static BOOL MethodMatches(const char *className,const char *selector,const char *encoding) {
    Class cls = objc_getClass(className);
    Method m = cls ? class_getInstanceMethod(cls,sel_registerName(selector)) : NULL;
    return m && strcmp(method_getTypeEncoding(m),encoding)==0;
}
static id Get(id object,const char *name) {
    if (!object) return nil;
    SEL selector = sel_registerName(name);
    if (![object respondsToSelector:selector]) return nil;
    Method m = class_getInstanceMethod(object_getClass(object),selector);
    const char *type = m ? method_getTypeEncoding(m) : NULL;
    if (!type || type[0]!='@' || method_getNumberOfArguments(m)!=2) return nil;
    return ((id(*)(id,SEL))objc_msgSend)(object,selector);
}
static void Set(id object,const char *name,id value) {
    ((void(*)(id,SEL,id))objc_msgSend)(object,sel_registerName(name),value);
}
static NSString *RecognizedText(id speech) {
    // Confirmed on the target: recognition -> phrases -> interpretations -> tokens.
    id phrases = Get(Get(speech,"recognition"),"phrases");
    if (![phrases isKindOfClass:NSArray.class] || [phrases count]>100) return nil;
    NSMutableArray *words = [NSMutableArray array];
    for (id phrase in phrases) {
        id interpretations = Get(phrase,"interpretations");
        id interpretation = [interpretations isKindOfClass:NSArray.class] ? [interpretations firstObject] : nil;
        id tokens = Get(interpretation,"tokens");
        if (![tokens isKindOfClass:NSArray.class] || [tokens count]>1000) return nil;
        for (id token in tokens) {
            id word = Get(token,"text");
            if ([word isKindOfClass:NSString.class] && [word length]) [words addObject:word];
        }
    }
    NSString *text = [words componentsJoinedByString:@" "];
    return text.length && text.length <=12000 ? text : nil;
}
static BOOL ReplaceViews(id command,NSString *text) {
    @try {
        if (!text.length) { Set(command,"setViews:",@[]); return YES; }
        id utterance = [[objc_getClass("SAUIAssistantUtteranceView") alloc] init];
        if (!utterance) return NO;
        Set(utterance,"setText:",text);
        Set(utterance,"setSpeakableText:",text);
        Set(command,"setViews:",@[utterance]);
        return YES;
    } @catch (__unused NSException *exception) { Event(@"response-mutation-failed"); return NO; }
}
static void Flush(BOOL replace) {
    NSArray *deliveries = [pending copy]; [pending removeAllObjects];
    for (BOOL (^deliver)(NSString *) in deliveries) {
        NSString *text = replace ? (responsePresented ? @"" : responseText) : nil;
        BOOL changed=deliver(text);
        if (replace && changed) responsePresented = YES;
    }
}
static void Cancel(void) {
    requestActive = NO; generation++;
    [client cancel];
    Flush(NO);
    responseText = nil; requestConnection = nil; responsePresented = NO;responseSpeaking=NO;
}
static void Supersede(void) {
    requestActive=NO;generation++;[client cancel];
    NSArray *deliveries=[pending copy];[pending removeAllObjects];
    // Retire the old native command once without replaying its spoken answer
    // over the new question. No callback is retained for reuse by a later turn.
    for(BOOL (^deliver)(NSString *) in deliveries)deliver(@"");
    responseText=nil;requestConnection=nil;responsePresented=NO;responseSpeaking=NO;
    Event(@"previous-turn-superseded");
}
static void Begin(id connection,NSString *prompt) {
    continuousModeReported=NO;
    if(requestActive && DirectInterruption())Supersede();else Cancel();
    if (![settings[@"enabled"] boolValue] || !siriController || !prompt.length) return;
    BOOL account=[settings[@"provider"] isEqualToString:@"chatgpt-account"];
    if (![settings[@"localTest"] boolValue] && !account && (![settings[@"apiKey"] length] || ![settings[@"model"] length])) {
        Event(@"provider-not-configured"); return;
    }
    requestActive = YES; requestConnection = connection;
    NSUInteger current = generation;
    if (account && ![settings[@"localTest"] boolValue]) {
        // Extend the current native turn before its watchdog expires. Let Siri
        // complete its normal request lifecycle when the held reply is delivered.
        @try {
            ((void(*)(id,SEL,id,double))objc_msgSend)(connection,
                sel_registerName("_extendRequestTimeoutForReason:durationInSeconds:"),@"SiriPlus18 provider wait",20.0);
            Event(@"native-deadline-extended");
        } @catch (__unused NSException *exception) { Event(@"native-deadline-extension-failed");Cancel();return; }
    }
    Event([settings[@"localTest"] boolValue] ? @"local-request-started" : account?@"account-request-started":@"api-request-started");
    [client request:prompt settings:settings completion:^(NSString *answer,NSError *error) {
        if (current!=generation || !requestActive || !siriController) return;
        if (error || !answer.length) { Event(@"provider-error-native-fallback"); Cancel(); return; }
        responseText = SP18ReadableResponse(answer);
        if (!responseText.length) { Event(@"response-empty-after-formatting");Cancel();return; }
        Event(@"answer-ready"); Flush(YES);
    }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(account?20:8)*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        if (current==generation && requestActive && !responsePresented) {
            Event(@"deadline-native-fallback"); Cancel();
        }
    });
}

%group SP18Connection
%hook AFConnection
- (void)_tellSpeechDelegateSpeechRecognized:(id)speech {
    %orig;
    if (!NSThread.isMainThread || ![settings[@"enabled"] boolValue]) return;
    @try {
        NSString *text = RecognizedText(speech);
        if (text) Begin(self,text); else Event(@"recognition-empty-native-fallback");
    } @catch (__unused NSException *exception) { Event(@"recognition-error-native-fallback"); }
}
- (void)_handleCommand:(id)command reply:(id)reply {
    if (NSThread.isMainThread && requestActive && requestConnection!=self &&
        [command isKindOfClass:objc_getClass("SAUIAddViews")]) Event(@"native-response-other-connection");
    if (!NSThread.isMainThread || !requestActive || requestConnection!=self ||
        ![command isKindOfClass:objc_getClass("SAUIAddViews")] || !reply) {
        %orig; return;
    }
    id savedReply = [reply copy];
    BOOL (^deliver)(NSString *) = ^BOOL(NSString *text) {
        BOOL changed=text && ReplaceViews(command,text);
        %orig(command,savedReply);
        if (changed && text.length) Event(@"replacement-delivered");
        return changed;
    };
    if (responseText) {
        if (deliver(responsePresented ? @"" : responseText)) responsePresented = YES;
        else Cancel();
    } else if (pending.count < 4) {
        [pending addObject:[deliver copy]]; Event(@"native-response-held");
    } else {
        Event(@"command-limit-native-fallback"); Cancel(); deliver(nil);
    }
}
%end
%end

%group SP18Interruption
%hook AFConnection
- (void)_tellSpeechDelegateRecordingDidDetectStartpoint {
    if(NSThread.isMainThread && DirectInterruption() && siriController && requestActive && requestConnection==self) {
        Event(@"user-speech-startpoint");
        if(responsePresented || responseSpeaking) {
            @try {
                ((void(*)(id,SEL,BOOL))objc_msgSend)(self,sel_registerName("stopAllAudioPlaybackRequests:"),YES);
                Event(@"response-playback-interrupted");
            } @catch(__unused NSException *exception) { Event(@"response-playback-interruption-failed"); }
        }
        Supersede();
    }
    %orig;
}
%end
%hook AFUISiriSession
- (BOOL)_isContinuousConversationAvailable {
    BOOL native=%orig;
    if(NSThread.isMainThread && DirectInterruption()) {
        if(!continuousModeReported) {
            continuousModeReported=YES;
            Event(native?@"continuous-conversation-native":@"continuous-conversation-enabled");
        }
        return YES;
    }
    return native;
}
- (void)notifyStateManagerSpeakingBegan {
    if(NSThread.isMainThread && DirectInterruption() && siriController && requestActive && Get(self,"_connection")==requestConnection && responseText.length) {
        responseSpeaking=YES;Event(@"response-speaking-began");
    }
    %orig;
}
- (void)notifyStateManagerSpeakingEnded {
    if(NSThread.isMainThread && siriController && Get(self,"_connection")==requestConnection) {
        responseSpeaking=NO;Event(@"response-speaking-ended");
    }
    %orig;
}
- (void)_startSpeechRequestWithSpeechRequestOptions:(id)options isInitialBringUp:(BOOL)initial completion:(id)completion {
    if(NSThread.isMainThread && DirectInterruption()) {
        if(MethodMatches("AFSpeechRequestOptions","bargeInOptions","Q16@0:8") && [options isKindOfClass:objc_getClass("AFSpeechRequestOptions")]) {
            unsigned long long value=((unsigned long long(*)(id,SEL))objc_msgSend)(options,sel_registerName("bargeInOptions"));
            if(value<256)Event([NSString stringWithFormat:@"native-speech-barge-in-%llu",value]);
        }
        Event(initial?@"native-initial-listening-request":@"native-followup-listening-request");
    }
    %orig;
}
%end
%end

%group SP18Controller
%hook AFUISiriViewController
- (void)viewDidAppear:(BOOL)animated { %orig; siriController = self;continuousModeReported=NO; Event(@"siri-appeared"); }
- (void)viewWillDisappear:(BOOL)animated {
    if (siriController==self) {
        Event(@"session-closed");
        Cancel();siriController = nil;
    }
    %orig;
}
%end
%end

static void Install(void) {
    if (!connectionInstalled && objc_getClass("AFConnection") && objc_getClass("SAUIAddViews")) {
        BOOL valid = MethodMatches("AFConnection","_tellSpeechDelegateSpeechRecognized:","v24@0:8@16") &&
            MethodMatches("AFConnection","_handleCommand:reply:","v32@0:8@16@?24") &&
            MethodMatches("AFConnection","_extendRequestTimeoutForReason:durationInSeconds:","v32@0:8@16d24") &&
            MethodMatches("SAUIAddViews","setViews:","v24@0:8@16") &&
            MethodMatches("SAUIAssistantUtteranceView","setText:","v24@0:8@16") &&
            MethodMatches("SAUIAssistantUtteranceView","setSpeakableText:","v24@0:8@16");
        if (valid) { %init(SP18Connection); connectionInstalled = YES; Event(@"connection-hooks-installed"); }
    }
    if (!controllerInstalled && objc_getClass("AFUISiriViewController") &&
        MethodMatches("AFUISiriViewController","viewDidAppear:","v20@0:8B16") &&
        MethodMatches("AFUISiriViewController","viewWillDisappear:","v20@0:8B16")) {
        %init(SP18Controller); controllerInstalled = YES; Event(@"controller-hooks-installed");
    }
    if(!interruptionInstalled && !interruptionUnavailable && objc_getClass("AFUISiriSession") && objc_getClass("AFConnection")) {
        BOOL valid=MethodMatches("AFUISiriSession","_isContinuousConversationAvailable","B16@0:8") &&
            MethodMatches("AFUISiriSession","notifyStateManagerSpeakingBegan","v16@0:8") &&
            MethodMatches("AFUISiriSession","notifyStateManagerSpeakingEnded","v16@0:8") &&
            MethodMatches("AFUISiriSession","_startSpeechRequestWithSpeechRequestOptions:isInitialBringUp:completion:","v36@0:8@16B24@?28") &&
            MethodMatches("AFUISiriSession","_connection","@16@0:8") &&
            MethodMatches("AFConnection","_tellSpeechDelegateRecordingDidDetectStartpoint","v16@0:8") &&
            MethodMatches("AFConnection","stopAllAudioPlaybackRequests:","v20@0:8B16");
        if(valid){ %init(SP18Interruption);interruptionInstalled=YES;Event(@"interruption-hooks-installed"); }
        else {interruptionUnavailable=YES;Event(@"interruption-hooks-unavailable");}
    }
    if (connectionInstalled && controllerInstalled && (interruptionInstalled || interruptionUnavailable)) atomic_store_explicit(&hooksReady,true,memory_order_release);
}
static void ImageAdded(__unused const struct mach_header *header,__unused intptr_t slide) {
    if (atomic_load_explicit(&hooksReady,memory_order_acquire) || atomic_exchange_explicit(&imageWorkPending,1,memory_order_relaxed)) return;
    dispatch_async(dispatch_get_main_queue(),^{Install(); atomic_store_explicit(&imageWorkPending,0,memory_order_relaxed);});
}
static void RunRequestedDiagnostic(void) {
    NSString *nonce=settings[@"diagnosticNonce"];
    if (!nonce.length) return;
    // Consume a one-shot request. Never run this diagnostic on process startup.
    CFPreferencesSetValue(CFSTR("diagnosticNonce"),NULL,(__bridge CFStringRef)SP18Domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
    CFPreferencesSynchronize((__bridge CFStringRef)SP18Domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
    [diagnosticClient cancel];
    Event(@"probe-request-started");
    [diagnosticClient request:@"Responde solo con el resultado de dos mas dos." settings:settings completion:^(NSString *answer,NSError *error) {
        if (error || !answer.length) { Event(@"probe-request-failed");return; }
        Event([answer isEqualToString:@"4"]?@"probe-answer-is-four":@"probe-answer-has-text");
    }];
}
static void AccountScene(__unused CFNotificationCenterRef center,__unused void *observer,CFStringRef name,__unused const void *object,__unused CFDictionaryRef userInfo) {
    NSString *event=[(__bridge NSString *)name lastPathComponent];
    dispatch_async(dispatch_get_main_queue(),^{ [[SP18WebAccountSession sharedSession] settingsDidChange:event]; });
}
static void Reload(__unused CFNotificationCenterRef center,__unused void *observer,__unused CFStringRef name,__unused const void *object,__unused CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(),^{
        Cancel(); [client reset]; [diagnosticClient reset]; settings = SP18ReadSettings(); Event(@"settings-reloaded");
        if([settings[@"webAccountNonce"] length]) {
            CFPreferencesSetValue(CFSTR("webAccountNonce"),NULL,(__bridge CFStringRef)SP18Domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
            CFPreferencesSynchronize((__bridge CFStringRef)SP18Domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
            [[SP18WebAccountSession sharedSession] showAccount];
        }
        RunRequestedDiagnostic();
    });
}
%ctor {
    @autoreleasepool {
        // Settings can rebuild its navigation stack or be relaunched during
        // verification. Observe the app independently of the preference pane.
        if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.Preferences"]) {
            for(NSString *name in @[UIApplicationWillResignActiveNotification,UIApplicationDidBecomeActiveNotification,
                                   UISceneWillDeactivateNotification,UISceneDidActivateNotification]) {
                [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
                    if([note.object isKindOfClass:UIScene.class] && ![note.object isKindOfClass:UIWindowScene.class])return;
                    BOOL active=[note.name isEqualToString:UIApplicationDidBecomeActiveNotification] || [note.name isEqualToString:UISceneDidActivateNotification];
                    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                        active?CFSTR("com.gokuencinar.siriplus18/settings-active"):CFSTR("com.gokuencinar.siriplus18/settings-inactive"),
                        NULL,NULL,true);
                }];
            }
            return;
        }
        if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) return;
        logQueue = dispatch_queue_create("com.gokuencinar.siriplus18.log",DISPATCH_QUEUE_SERIAL);
        dispatch_async(dispatch_get_main_queue(),^{
            client = [SP18Client new]; client.eventHandler=^(NSString *event){Event(event);};
            diagnosticClient=[SP18Client new];diagnosticClient.eventHandler=^(NSString *event){Event([@"probe-" stringByAppendingString:event]);};
            pending = [NSMutableArray array]; settings = SP18ReadSettings();
            CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),NULL,Reload,
                (__bridge CFStringRef)SP18Changed,NULL,CFNotificationSuspensionBehaviorDeliverImmediately);
            for(NSString *suffix in @[@"settings-inactive",@"settings-active"]) {
                NSString *event=[SP18Domain stringByAppendingPathComponent:suffix];
                CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),NULL,AccountScene,
                    (__bridge CFStringRef)event,NULL,CFNotificationSuspensionBehaviorDeliverImmediately);
            }
            Install(); _dyld_register_func_for_add_image(ImageAdded); Event(@"loaded");
        });
    }
}
