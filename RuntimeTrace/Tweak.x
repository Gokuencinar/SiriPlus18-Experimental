#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <stdatomic.h>
#include <string.h>
#include <fcntl.h>
#include <sys/stat.h>

// Diagnostic only. No prompts, responses, keys, IDs or object descriptions.
// All original implementations are called exactly once with unchanged args.
static atomic_uint eventCount;
static atomic_uint imageWorkPending;
static atomic_bool allInstalled;
static BOOL connectionInstalled;
static BOOL controllerInstalled;
static BOOL observerInstalled;
static NSFileHandle *traceFile;
static NSUInteger lineCount;
static dispatch_queue_t traceQueue;
static const NSUInteger maxLines = 240;
typedef const char *(*BlockSignatureFunction)(void *);
static BlockSignatureFunction blockSignature;

static void Record(NSString *event, NSDictionary *fields) {
    if (!traceQueue) return;
    dispatch_async(traceQueue, ^{
        if (lineCount >= maxLines) return;
        NSMutableDictionary *entry = [fields mutableCopy] ?: [NSMutableDictionary dictionary];
        entry[@"event"] = event;
        entry[@"uptime"] = @(NSProcessInfo.processInfo.systemUptime);
        NSData *data = [NSJSONSerialization dataWithJSONObject:entry options:0 error:NULL];
        if (!data) return;
        if (!traceFile) {
            NSString *path = @"/var/mobile/Library/Logs/SiriPlus18Trace.jsonl";
            // RootHide's source-level resolver handles package paths. This log
            // is user data at its ordinary mobile path, not a package resource.
            int fd = open(path.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW, 0600);
            if (fd < 0) return;
            traceFile = [[NSFileHandle alloc] initWithFileDescriptor:fd closeOnDealloc:YES];
        }
        @try {
            [traceFile writeData:data];
            [traceFile writeData:[@"\n" dataUsingEncoding:NSUTF8StringEncoding]];
            lineCount++;
        } @catch (__unused NSException *exception) {
            traceFile = nil;
            lineCount = maxLines;
        }
    });
}

static NSString *ClassName(id object) {
    if (!object) return @"nil";
    const char *name = class_getName(object_getClass(object));
    return name ? [NSString stringWithUTF8String:name] : @"unknown";
}

static BOOL Matches(const char *className, const char *selector, const char *encoding) {
    Class cls = objc_getClass(className);
    Method method = cls ? class_getInstanceMethod(cls, sel_registerName(selector)) : NULL;
    const char *actual = method ? method_getTypeEncoding(method) : NULL;
    Record(@"method", @{@"class":@(className), @"selector":@(selector),
                       @"encoding":actual ? @(actual) : @"missing"});
    return actual && strcmp(actual, encoding) == 0;
}

static id ObjectGetter(id object, const char *name) {
    if (!object) return nil;
    SEL selector = sel_registerName(name);
    // AceObject lazily resolves some property accessors. Resolve on the actual
    // object before checking its encoding; do not assume an ivar layout.
    if (![object respondsToSelector:selector]) return nil;
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    const char *encoding = method ? method_getTypeEncoding(method) : NULL;
    if (!encoding || method_getNumberOfArguments(method) != 2 || encoding[0] != '@') return nil;
    Record(@"property", @{@"class":ClassName(object), @"selector":@(name), @"encoding":@(encoding)});
    return ((id (*)(id, SEL))objc_msgSend)(object, selector);
}

static id FirstObject(id object) {
    return [object isKindOfClass:NSArray.class] ? [object firstObject] : nil;
}

static void RecognitionMetadata(id speech) {
    id recognition = ObjectGetter(speech, "recognition");
    id interpretation = FirstObject(ObjectGetter(recognition, "interpretations"));
    id phrase = FirstObject(ObjectGetter(interpretation, "phrases"));
    id token = FirstObject(ObjectGetter(phrase, "tokens"));
    if (token) {
        // Inspect the getter; never read the token's text value.
        Method method = class_getInstanceMethod(object_getClass(token), @selector(text));
        const char *encoding = method ? method_getTypeEncoding(method) : NULL;
        Record(@"token", @{@"class":ClassName(token), @"textEncoding":encoding ? @(encoding) : @"missing"});
    }
}

static BOOL AdmitEvent(void) {
    return atomic_fetch_add_explicit(&eventCount, 1, memory_order_relaxed) < 48;
}

%group SP18Connection
%hook AFConnection
- (void)_tellSpeechDelegateSpeechRecognized:(id)speech {
    %orig;
    if (AdmitEvent()) {
        Record(@"speech-final", @{@"class":ClassName(speech), @"mainThread":@(NSThread.isMainThread)});
        @try {
            RecognitionMetadata(speech);
        } @catch (__unused NSException *exception) {
            Record(@"recognition-metadata-unavailable", @{});
        }
    }
}
- (void)_handleCommand:(id)command reply:(id)reply {
    if (AdmitEvent()) {
        const char *signature = NULL;
        if (blockSignature && reply && [ClassName(reply) containsString:@"Block"])
            signature = blockSignature((__bridge void *)reply);
        Record(@"command", @{@"class":ClassName(command), @"replyClass":ClassName(reply),
                            @"replySignature":signature ? @(signature) : @"unavailable",
                            @"mainThread":@(NSThread.isMainThread)});
    }
    %orig;
}
- (void)_invokeRequestTimeoutForReason:(id)reason {
    if (AdmitEvent()) Record(@"timeout", @{@"reasonClass":ClassName(reason)});
    %orig;
}
%end
%end

%group SP18Controller
%hook AFUISiriViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (AdmitEvent()) Record(@"siri-appeared", @{@"animated":@(animated)});
}
- (void)viewWillDisappear:(BOOL)animated {
    if (AdmitEvent()) Record(@"siri-disappearing", @{@"animated":@(animated)});
    %orig;
}
%end
%end

static void InstallWhenAvailable(void) {
    // Runs only on the main queue. A method's full type encoding must match
    // the metadata read from this iPhone's iOS 18.7.1 before installing hooks.
    if (!connectionInstalled && objc_getClass("AFConnection")) {
        BOOL valid = Matches("AFConnection", "_tellSpeechDelegateSpeechRecognized:", "v24@0:8@16");
        valid = Matches("AFConnection", "_handleCommand:reply:", "v32@0:8@16@?24") && valid;
        valid = Matches("AFConnection", "_invokeRequestTimeoutForReason:", "v24@0:8@16") && valid;
        if (valid) {
            %init(SP18Connection);
            connectionInstalled = YES;
            Record(@"connection-hooks-installed", @{});
        }
    }
    if (!controllerInstalled && objc_getClass("AFUISiriViewController")) {
        BOOL valid = Matches("AFUISiriViewController", "viewDidAppear:", "v20@0:8B16");
        valid = Matches("AFUISiriViewController", "viewWillDisappear:", "v20@0:8B16") && valid;
        if (valid) {
            %init(SP18Controller);
            controllerInstalled = YES;
            Record(@"controller-hooks-installed", @{});
        }
    }
    if (connectionInstalled && controllerInstalled)
        atomic_store_explicit(&allInstalled, true, memory_order_release);
}

static void ImageAdded(__unused const struct mach_header *header, __unused intptr_t slide) {
    if (atomic_load_explicit(&allInstalled, memory_order_acquire)) return;
    if (atomic_exchange_explicit(&imageWorkPending, 1, memory_order_relaxed)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        InstallWhenAvailable();
        atomic_store_explicit(&imageWorkPending, 0, memory_order_relaxed);
    });
}

%ctor {
    @autoreleasepool {
        if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) return;
        traceQueue = dispatch_queue_create("com.gokuencinar.siriplus18.trace", DISPATCH_QUEUE_SERIAL);
        BlockSignatureFunction candidate = (BlockSignatureFunction)dlsym(RTLD_DEFAULT, "_Block_signature");
        if (candidate) {
            void (^sample)(id) = ^(__unused id value) {};
            const char *signature = candidate((__bridge void *)sample);
            if (signature && strcmp(signature, "v16@?0@8") == 0) blockSignature = candidate;
        }
        Record(@"loaded", @{@"version":@"0.1.0", @"system":NSProcessInfo.processInfo.operatingSystemVersionString});
        Record(@"block-signature-reader", @{@"validated":@(blockSignature != NULL)});
        dispatch_async(dispatch_get_main_queue(), ^{
            InstallWhenAvailable();
            if (!observerInstalled) {
                observerInstalled = YES;
                _dyld_register_func_for_add_image(ImageAdded);
            }
        });
    }
}
