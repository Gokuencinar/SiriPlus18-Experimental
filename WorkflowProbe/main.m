#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

@interface WFActionRegistry : NSObject
+ (instancetype)sharedRegistry;
- (void)fill;
- (id)createActionWithIdentifier:(NSString *)identifier serializedParameters:(NSDictionary *)parameters;
@end
@interface WFWorkflow : NSObject
- (instancetype)initWithName:(NSString *)name description:(NSString *)description associatedAppBundleIdentifier:(NSString *)bundleID actions:(NSArray *)actions;
@end
@interface WFWorkflowController : NSObject
@property(nonatomic,strong) WFWorkflow *workflow;
@property(nonatomic,weak) id delegate;
@property(nonatomic,strong) id input;
- (void)run;
- (void)stop;
- (id)output;
@end
@interface WFContentCollection : NSObject
+ (instancetype)collectionWithItems:(NSArray *)items;
@end
@interface WFWorkflowRunnerClient : NSObject
@property(nonatomic,weak) id delegate;
@property(nonatomic,strong) id runRequest;
- (void)start;
- (void)stop;
@end
@interface WFShortcutsAppRunnerClient : WFWorkflowRunnerClient
- (instancetype)initWithWorkflowData:(NSData *)data runSource:(NSNumber *)source;
@end
@interface WFWorkflowRunRequest : NSObject
- (instancetype)initWithInput:(id)input presentationMode:(unsigned long long)mode;
@property(nonatomic) unsigned long long outputBehavior;
@property(nonatomic) BOOL donateInteraction;
@end
@interface SP18WorkflowObserver : NSObject
@property(atomic) BOOL finished;
@property(atomic) BOOL cancelled;
@property(atomic,strong) NSError *error;
@property(atomic,strong) id output;
@property(nonatomic,copy) void (^completion)(void);
@end
@implementation SP18WorkflowObserver
- (void)workflowRunnerClient:(__unused id)client didStartRunningWorkflowWithProgress:(__unused NSProgress *)progress { puts("RUNNER_STARTED"); }
- (void)workflowRunnerClient:(__unused id)client didFinishRunningWorkflowWithOutput:(id)output error:(NSError *)error cancelled:(BOOL)cancelled {
    self.output=output;self.error=error;self.cancelled=cancelled;self.finished=YES;
    if (self.completion) dispatch_async(dispatch_get_main_queue(),self.completion);
}
- (void)workflowRunnerClient:(__unused id)client didFinishRunningWorkflowWithError:(NSError *)error cancelled:(BOOL)cancelled {
    self.error=error;self.cancelled=cancelled;self.finished=YES;
    if (self.completion) dispatch_async(dispatch_get_main_queue(),self.completion);
}
- (void)workflowControllerWillRun:(__unused id)controller { puts("WORKFLOW_STARTED"); }
- (void)workflowController:(__unused id)controller didFinishRunningWithError:(NSError *)error cancelled:(BOOL)cancelled {
    self.error=error; self.cancelled=cancelled; self.finished=YES;
    if (self.completion) dispatch_async(dispatch_get_main_queue(),self.completion);
}
@end
static BOOL Check(const char *clsName,const char *selName,const char *expected,BOOL meta) {
    Class cls=objc_getClass(clsName);
    Method m=meta?class_getClassMethod(cls,sel_registerName(selName)):class_getInstanceMethod(cls,sel_registerName(selName));
    const char *actual=m?method_getTypeEncoding(m):NULL;
    printf("ABI\t%s\t%s\t%s\n",clsName,selName,actual?actual:"MISSING");
    return actual && strcmp(actual,expected)==0;
}
static id Get(id object,const char *name) {
    Method m=class_getInstanceMethod(object_getClass(object),sel_registerName(name));
    if (!m || strcmp(method_getTypeEncoding(m),"@16@0:8")!=0) return nil;
    return ((id(*)(id,SEL))objc_msgSend)(object,sel_registerName(name));
}
static int Test(BOOL chatGPT,BOOL runner) {
    BOOL valid=Check("WFActionRegistry","sharedRegistry","@16@0:8",YES) &&
      Check("WFActionRegistry","createActionWithIdentifier:serializedParameters:","@32@0:8@16@24",NO) &&
      Check("WFActionRegistry","fill","v16@0:8",NO) &&
      Check("WFWorkflow","initWithName:description:associatedAppBundleIdentifier:actions:","@48@0:8@16@24@32@40",NO) &&
      Check("WFWorkflowController","init","@16@0:8",NO) &&
      Check("WFWorkflowController","setWorkflow:","v24@0:8@16",NO) &&
      Check("WFWorkflowController","setDelegate:","v24@0:8@16",NO) &&
      Check("WFWorkflowController","setInput:","v24@0:8@16",NO) &&
      Check("WFContentCollection","collectionWithItems:","@24@0:8@16",YES) &&
      Check("WFWorkflowController","run","v16@0:8",NO) &&
      Check("WFWorkflowController","output","@16@0:8",NO);
    if (!valid) return 78;
    Protocol *protocol=objc_getProtocol("WFWorkflowControllerDelegate");
    SEL finish=@selector(workflowController:didFinishRunningWithError:cancelled:);
    struct objc_method_description desc=protocol_getMethodDescription(protocol,finish,NO,YES);
    if (!desc.types) desc=protocol_getMethodDescription(protocol,finish,YES,YES);
    const char *own=method_getTypeEncoding(class_getInstanceMethod(SP18WorkflowObserver.class,finish));
    printf("DELEGATE_ABI\t%s\n",desc.types?desc.types:"MISSING");
    if (!desc.types || strcmp(desc.types,own)!=0) return 78;
    @try {
        WFActionRegistry *registry=[(id)NSClassFromString(@"WFActionRegistry") sharedRegistry];
        [registry fill];
        id providers=Get(registry,"actionProvidersForLoading");
        if ([providers isKindOfClass:NSArray.class]) for (id provider in providers) printf("PROVIDER\t%s\n",class_getName(object_getClass(provider)));
        NSString *identifier=chatGPT?@"com.openai.chat.AskIntent":@"is.workflow.actions.gettext";
        NSDictionary *parameters=chatGPT?@{@"prompt":@"Responde solo con el resultado de dos mas dos.",@"newChat":@YES,@"continuous":@NO}:@{@"WFTextActionText":@"SiriPlus18 workflow fixture"};
        id action=nil;
        NSDate *loadDeadline=[NSDate dateWithTimeIntervalSinceNow:8];
        do {
            action=[registry createActionWithIdentifier:identifier serializedParameters:parameters];
            if (action && ![NSStringFromClass(object_getClass(action)) isEqualToString:@"WFMissingAction"]) break;
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        } while (loadDeadline.timeIntervalSinceNow>0);
        printf("ACTION\t%s\n",action?class_getName(object_getClass(action)):"MISSING");
        if (!action || [NSStringFromClass(object_getClass(action)) isEqualToString:@"WFMissingAction"]) return 69;
        WFWorkflow *workflow=[[(Class)NSClassFromString(@"WFWorkflow") alloc] initWithName:@"SiriPlus18 account test" description:@"Ephemeral user-authorized test" associatedAppBundleIdentifier:@"com.gokuencinar.siriplus18" actions:@[action]];
        id actions=Get(workflow,"actions");
        printf("WORKFLOW_CREATED\t%s\tactions=%lu\n",workflow?"YES":"NO",[actions isKindOfClass:NSArray.class]?(unsigned long)[actions count]:0);
        if (!workflow || ![actions isKindOfClass:NSArray.class] || [actions count]!=1) return 70;
        if (runner) {
            if (!Check("WFShortcutsAppRunnerClient","initWithWorkflowData:runSource:","@32@0:8@16@24",NO) ||
                !Check("WFWorkflowRunnerClient","setDelegate:","v24@0:8@16",NO) ||
                !Check("WFWorkflowRunnerClient","setRunRequest:","v24@0:8@16",NO) ||
                !Check("WFWorkflowRunRequest","initWithInput:presentationMode:","@32@0:8@16Q24",NO) ||
                !Check("WFWorkflowRunRequest","setOutputBehavior:","v24@0:8Q16",NO) ||
                !Check("WFWorkflowRunRequest","setDonateInteraction:","v20@0:8B16",NO) ||
                !Check("WFWorkflowRunnerClient","start","v16@0:8",NO) || !Check("WFWorkflowRunnerClient","stop","v16@0:8",NO)) return 78;
            Protocol *runnerProtocol=objc_getProtocol("WFWorkflowRunnerClientDelegate");
            for (NSString *name in @[@"workflowRunnerClient:didFinishRunningWorkflowWithOutput:error:cancelled:",@"workflowRunnerClient:didFinishRunningWorkflowWithError:cancelled:",@"workflowRunnerClient:didStartRunningWorkflowWithProgress:"]) {
                SEL selector=NSSelectorFromString(name);
                struct objc_method_description rd=protocol_getMethodDescription(runnerProtocol,selector,NO,YES);
                const char *ownType=method_getTypeEncoding(class_getInstanceMethod(SP18WorkflowObserver.class,selector));
                printf("RUNNER_DELEGATE_ABI\t%s\t%s\n",name.UTF8String,rd.types?rd.types:"MISSING");
                if (!rd.types || strcmp(rd.types,ownType)!=0) return 78;
            }
            puts("RUNNER_CREATING");
            NSMutableDictionary *serializedParameters=[parameters mutableCopy];
            serializedParameters[@"UUID"]=NSUUID.UUID.UUIDString;
            if (chatGPT) {
                serializedParameters[@"AppIntentDescriptor"]=@{@"AppIntentIdentifier":@"AskIntent",@"BundleIdentifier":@"com.openai.chat",@"TeamIdentifier":@"2DC432GLL2",@"Name":@"ChatGPT"};
                serializedParameters[@"ShowWhenRun"]=@NO;
            }
            NSDictionary *document=@{@"WFWorkflowClientVersion":@"3612",@"WFWorkflowMinimumClientVersion":@900,
                @"WFWorkflowMinimumClientVersionString":@"900",@"WFWorkflowName":@"SiriPlus18 fixture",
                @"WFWorkflowInputContentItemClasses":@[],@"WFWorkflowTypes":@[],
                @"WFWorkflowActions":@[@{@"WFWorkflowActionIdentifier":identifier,@"WFWorkflowActionParameters":serializedParameters}]};
            NSData *data=[NSPropertyListSerialization dataWithPropertyList:document format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
            if (!data) return 70;
            WFWorkflowRunnerClient *executor=[[(Class)NSClassFromString(@"WFShortcutsAppRunnerClient") alloc] initWithWorkflowData:data runSource:@0];
            if (!executor) return 70;
            WFWorkflowRunRequest *request=[[(Class)NSClassFromString(@"WFWorkflowRunRequest") alloc] initWithInput:nil presentationMode:0];
            if (!request) return 70;
            // Return the last action output; no interactive result presentation.
            request.outputBehavior=2;request.donateInteraction=NO;executor.runRequest=request;
            SP18WorkflowObserver *observer=[SP18WorkflowObserver new];executor.delegate=observer;
            __weak SP18WorkflowObserver *weakObserver=observer;
            observer.completion=^{
                SP18WorkflowObserver *result=weakObserver;
                printf("RUNNER_FINISHED\terrorDomain=%s\terrorCode=%ld\tcancelled=%d\n",result.error.domain.UTF8String?result.error.domain.UTF8String:"none",(long)result.error.code,result.cancelled);
                if (!chatGPT && result.error) {
                    NSString *detail=result.error.localizedDescription;
                    printf("FIXTURE_ERROR_DETAIL\t%s\n",[detail substringToIndex:MIN(detail.length,512)].UTF8String);
                    NSError *underlying=result.error.userInfo[NSUnderlyingErrorKey];
                    for (int n=0;n<3 && [underlying isKindOfClass:NSError.class];n++) {
                        printf("FIXTURE_UNDERLYING\t%s\t%ld\n",underlying.domain.UTF8String,(long)underlying.code);
                        underlying=underlying.userInfo[NSUnderlyingErrorKey];
                    }
                }
                if (!result || result.error || result.cancelled) exit(65);
                id items=Get(result.output,"items");NSMutableArray *strings=[NSMutableArray array];
                if ([items isKindOfClass:NSArray.class]) for (id item in items) {
                    id value=Get(item,"string");if ([value isKindOfClass:NSString.class]) [strings addObject:value];
                }
                NSString *text=[strings componentsJoinedByString:@"\n"];
                printf("OUTPUT\t%s\n",text.UTF8String);exit(text.length?0:66);
            };
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,25*NSEC_PER_SEC),dispatch_get_main_queue(),^{
                if (observer.finished) return;[executor stop];puts("RUNNER_TIMEOUT");exit(75);
            });
            puts("RUNNER_STARTING");[executor start];return -1;
        }
        WFWorkflowController *controller=[(Class)NSClassFromString(@"WFWorkflowController") new];
        SP18WorkflowObserver *observer=[SP18WorkflowObserver new];
        controller.delegate=observer;controller.workflow=workflow;
        controller.input=[(id)NSClassFromString(@"WFContentCollection") collectionWithItems:@[]];
        __weak SP18WorkflowObserver *weakObserver=observer;
        observer.completion=^{
            SP18WorkflowObserver *result=weakObserver;
            printf("FINISHED\terrorDomain=%s\terrorCode=%ld\tcancelled=%d\n",result.error.domain.UTF8String?result.error.domain.UTF8String:"none",(long)result.error.code,result.cancelled);
            if (!result || result.error || result.cancelled) exit(65);
            id output=[controller output];id items=Get(output,"items");
            NSMutableArray *strings=[NSMutableArray array];
            if ([items isKindOfClass:NSArray.class]) for (id item in items) {
                id value=Get(item,"string");if ([value isKindOfClass:NSString.class]) [strings addObject:value];
            }
            NSString *text=[strings componentsJoinedByString:@"\n"];
            printf("OUTPUT\t%s\n",text.UTF8String);
            exit(text.length?0:66);
        };
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20*NSEC_PER_SEC),dispatch_get_main_queue(),^{
            if (observer.finished) return;
            id current=Get(controller,"currentAction"), output=Get(controller,"output"), state=Get(controller,"currentState");
            printf("TIMEOUT_STATE\tcurrentAction=%s\toutput=%s\tstate=%s\n",current?class_getName(object_getClass(current)):"none",output?class_getName(object_getClass(output)):"none",state?class_getName(object_getClass(state)):"none");
            [controller stop];puts("WORKFLOW_TIMEOUT");exit(75);
        });
        [controller run];
        return -1;
    } @catch (NSException *exception) {
        printf("EXCEPTION\t%s\n",exception.name.UTF8String);
        // Only this synthetic text fixture may print bounded exception detail.
        if (!chatGPT) printf("FIXTURE_EXCEPTION_REASON\t%s\n",[exception.reason substringToIndex:MIN(exception.reason.length,512)].UTF8String);
        return 70;
    }
}

static void Dump(Class cls,BOOL meta) {
    if (!cls) return;
    unsigned int count = 0;
    Method *methods = class_copyMethodList(meta ? object_getClass(cls) : cls,&count);
    NSArray *needles = @[@"init",@"run",@"start",@"stop",@"output",@"finish",@"delegate",@"text",@"content",@"action",@"workflow",@"request",@"shortcut",@"shared",@"string",@"items"];
    for (unsigned int i=0;i<count;i++) {
        NSString *name = NSStringFromSelector(method_getName(methods[i]));
        BOOL include = [NSStringFromClass(cls) isEqualToString:@"WFActionRegistry"] || [NSStringFromClass(cls) isEqualToString:@"WFBundledActionProvider"];
        for (NSString *needle in needles) if ([name.lowercaseString containsString:needle]) {include=YES;break;}
        if (include) printf("%s\t%s\t%s\t%s\n",class_getName(cls),meta?"+":"-",name.UTF8String,method_getTypeEncoding(methods[i]));
    }
    free(methods);
}
int main(int argc,const char *argv[]) {
    @autoreleasepool {
        setbuf(stdout,NULL);
        if (argc==2 && (strcmp(argv[1],"--enable-siri-workflow-test")==0 || strcmp(argv[1],"--enable-siri-chatgpt")==0 || strcmp(argv[1],"--disable-siri")==0 || strcmp(argv[1],"--probe-siri-workflow")==0 || strcmp(argv[1],"--probe-siri-chatgpt")==0)) {
            if (getuid()!=501) { puts("Run configuration as mobile");return 77; }
            CFStringRef domain=CFSTR("com.gokuencinar.siriplus18");
            BOOL probe=strstr(argv[1],"--probe-")==argv[1];
            CFPreferencesSetValue(CFSTR("enabled"),(probe || strcmp(argv[1],"--disable-siri")==0)?kCFBooleanFalse:kCFBooleanTrue,domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
            CFPreferencesSetValue(CFSTR("localTest"),kCFBooleanFalse,domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
            CFPreferencesSetValue(CFSTR("workflowTest"),(strcmp(argv[1],"--enable-siri-workflow-test")==0 || strcmp(argv[1],"--probe-siri-workflow")==0)?kCFBooleanTrue:kCFBooleanFalse,domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
            CFPreferencesSetValue(CFSTR("diagnosticNonce"),probe?(__bridge CFStringRef)NSUUID.UUID.UUIDString:NULL,domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
            CFPreferencesSetValue(CFSTR("provider"),CFSTR("chatgpt-account"),domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
            Boolean ok=CFPreferencesSynchronize(domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
            CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),CFSTR("com.gokuencinar.siriplus18/changed"),NULL,NULL,true);
            printf("CONFIGURATION_SYNC=%d\n",ok);return ok?0:1;
        }
        NSArray *frameworks = @[@"WorkflowKit",@"ContentKit",@"ActionKit"];
        for (NSString *framework in frameworks) {
            NSString *path = [NSString stringWithFormat:@"/System/Library/PrivateFrameworks/%@.framework/%@",framework,framework];
            void *handle = dlopen(path.fileSystemRepresentation,RTLD_LAZY);
            printf("FRAMEWORK\t%s\t%s\n",framework.UTF8String,handle?"LOADED":"UNAVAILABLE");
        }
        if (argc==2 && (strcmp(argv[1],"--text-test")==0 || strcmp(argv[1],"--chatgpt-test")==0 || strcmp(argv[1],"--runner-text-test")==0 || strcmp(argv[1],"--runner-chatgpt-test")==0)) {
            int result=Test(strstr(argv[1],"chatgpt")!=NULL,strstr(argv[1],"runner")!=NULL);
            if (result==-1) dispatch_main();
            return result;
        }
        for (NSString *name in @[@"WFWorkflowController",@"WFWorkflowRunnerClient",@"WFShortcutsAppRunnerClient",@"WFWorkflowRunRequest",@"WFWorkflowRunningContext",@"WFWorkflow",@"WFActionRegistry",@"WFBundledActionProvider",@"WFAction",@"WFContentCollection",@"WFStringContentItem"]) {
            Class cls = NSClassFromString(name);
            printf("CLASS\t%s\t%s\n",name.UTF8String,cls?"PRESENT":"MISSING");
            Dump(cls,NO); Dump(cls,YES);
        }
    }
    return 0;
}
