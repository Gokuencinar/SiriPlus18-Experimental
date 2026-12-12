#import "SP18AccountClient.h"
#import "SP18TemporaryTurn.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <string.h>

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
@interface SP18AccountClient ()
@property(nonatomic,strong) SP18TemporaryTurn *turn;
@property(nonatomic,strong) WFWorkflowRunnerClient *executor;
@property(nonatomic,copy) SP18Completion completion;
@property(nonatomic) NSUInteger generation;
@end

static BOOL Matches(const char *className,const char *selector,const char *type) {
    Method m=class_getInstanceMethod(objc_getClass(className),sel_registerName(selector));
    return m && strcmp(method_getTypeEncoding(m),type)==0;
}
static id ReadObject(id object,const char *selector) {
    if (!object) return nil;
    Method m=class_getInstanceMethod(object_getClass(object),sel_registerName(selector));
    if (!m || strcmp(method_getTypeEncoding(m),"@16@0:8")!=0) return nil;
    return ((id(*)(id,SEL))objc_msgSend)(object,sel_registerName(selector));
}
static BOOL LoadWorkflow(void) {
    static dispatch_once_t once;
    static BOOL valid;
    dispatch_once(&once,^{
        for (NSString *name in @[@"WorkflowKit",@"ContentKit",@"ActionKit"]) {
            NSString *path=[NSString stringWithFormat:@"/System/Library/PrivateFrameworks/%@.framework/%@",name,name];
            if (!dlopen(path.fileSystemRepresentation,RTLD_LAZY)) return;
        }
        valid=Matches("WFShortcutsAppRunnerClient","initWithWorkflowData:runSource:","@32@0:8@16@24") &&
            Matches("WFWorkflowRunnerClient","setDelegate:","v24@0:8@16") &&
            Matches("WFWorkflowRunnerClient","setRunRequest:","v24@0:8@16") &&
            Matches("WFWorkflowRunnerClient","start","v16@0:8") &&
            Matches("WFWorkflowRunnerClient","stop","v16@0:8") &&
            Matches("WFWorkflowRunRequest","initWithInput:presentationMode:","@32@0:8@16Q24") &&
            Matches("WFWorkflowRunRequest","setOutputBehavior:","v24@0:8Q16") &&
            Matches("WFWorkflowRunRequest","setDonateInteraction:","v20@0:8B16");
    });
    return valid;
}
static BOOL DelegateMatches(void) {
    Protocol *protocol=objc_getProtocol("WFWorkflowRunnerClientDelegate");
    for (NSString *name in @[@"workflowRunnerClient:didFinishRunningWorkflowWithOutput:error:cancelled:",@"workflowRunnerClient:didFinishRunningWorkflowWithError:cancelled:",@"workflowRunnerClient:didStartRunningWorkflowWithProgress:"]) {
        SEL selector=NSSelectorFromString(name);
        struct objc_method_description desc=protocol_getMethodDescription(protocol,selector,NO,YES);
        Method own=class_getInstanceMethod(SP18AccountClient.class,selector);
        if (!desc.types || !own || strcmp(desc.types,method_getTypeEncoding(own))!=0) return NO;
    }
    return YES;
}

@implementation SP18AccountClient
- (void)event:(NSString *)event { if (self.eventHandler) self.eventHandler(event); }
- (void)cancel {
    NSAssert(NSThread.isMainThread,@"Main queue required");
    self.generation++;
    [self.turn cancel];self.turn=nil;
    WFWorkflowRunnerClient *executor=self.executor;
    self.executor=nil;self.completion=nil;
    if (executor) { executor.delegate=nil;[executor stop]; }
}
- (void)finish:(NSString *)answer code:(NSInteger)code {
    SP18Completion completion=self.completion;
    self.executor.delegate=nil;self.executor=nil;self.completion=nil;
    if (completion) completion(answer,code?[NSError errorWithDomain:@"SiriPlus18.Account" code:code userInfo:nil]:nil);
}
- (void)request:(NSString *)prompt fixture:(BOOL)fixture completion:(SP18Completion)completion {
    NSAssert(NSThread.isMainThread,@"Main queue required");
    [self cancel];self.completion=completion;
    if(!fixture) {
        self.turn=[SP18TemporaryTurn new];self.turn.eventHandler=self.eventHandler;
        __weak SP18AccountClient *owner=self;
        [self.turn start:prompt reply:^(NSString *answer){
            SP18AccountClient *client=owner;
            client.turn=nil;
            [client finish:answer code:0];
        }];
        return;
    }
    NSUInteger generation=self.generation;
    __weak SP18AccountClient *weakSelf=self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        BOOL valid=LoadWorkflow();
        dispatch_async(dispatch_get_main_queue(),^{
            SP18AccountClient *client=weakSelf;
            if (!client || client.generation!=generation) return;
            if (!valid || !DelegateMatches()) { [client event:@"workflow-abi-unavailable"];[client finish:nil code:78];return; }
            @try {
                NSString *identifier=@"is.workflow.actions.gettext";
                NSMutableDictionary *parameters=[@{@"WFTextActionText":@"Prueba de Atajos de SiriPlus 18 completada. Esta respuesta no utiliza inteligencia artificial."} mutableCopy];
                parameters[@"UUID"]=NSUUID.UUID.UUIDString;
                NSDictionary *document=@{@"WFWorkflowClientVersion":@"3612",@"WFWorkflowMinimumClientVersion":@900,
                    @"WFWorkflowMinimumClientVersionString":@"900",@"WFWorkflowName":@"SiriPlus18",
                    @"WFWorkflowInputContentItemClasses":@[],@"WFWorkflowTypes":@[],
                    @"WFWorkflowActions":@[@{@"WFWorkflowActionIdentifier":identifier,@"WFWorkflowActionParameters":parameters}]};
                NSData *data=[NSPropertyListSerialization dataWithPropertyList:document format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
                if (!data) { [client finish:nil code:70];return; }
                WFWorkflowRunnerClient *executor=[[(Class)NSClassFromString(@"WFShortcutsAppRunnerClient") alloc] initWithWorkflowData:data runSource:@0];
                WFWorkflowRunRequest *request=[[(Class)NSClassFromString(@"WFWorkflowRunRequest") alloc] initWithInput:nil presentationMode:0];
                if (!executor || !request) { [client finish:nil code:70];return; }
                // Last-action output, tested through the same ABI in the probe.
                request.outputBehavior=2;request.donateInteraction=NO;
                executor.runRequest=request;executor.delegate=client;client.executor=executor;
                [client event:@"workflow-text-data-created"];
                [executor start];
            } @catch (__unused NSException *exception) {
                [client event:@"workflow-exception"];[client cancel];
                completion(nil,[NSError errorWithDomain:@"SiriPlus18.Account" code:70 userInfo:nil]);
            }
        });
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,18*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        SP18AccountClient *client=weakSelf;
        if (!client || client.generation!=generation || !client.completion) return;
        [client event:@"workflow-timeout"];
        SP18Completion result=client.completion;[client cancel];
        result(nil,[NSError errorWithDomain:@"SiriPlus18.Account" code:75 userInfo:nil]);
    });
}
- (void)workflowRunnerClient:(__unused id)executor didStartRunningWorkflowWithProgress:(__unused NSProgress *)progress { [self event:@"workflow-started"]; }
- (void)handleResult:(id)output executor:(id)executor error:(NSError *)error cancelled:(BOOL)cancelled {
    dispatch_async(dispatch_get_main_queue(),^{
        if (executor!=self.executor || !self.completion) return;
        if (error || cancelled) {
            if ([error.domain isEqualToString:@"WFBackgroundShortcutRunnerErrorDomain"]) [self event:@"workflow-background-service-error"];
            else [self event:@"workflow-failed"];
            [self finish:nil code:error.code?:65];return;
        }
        id items=ReadObject(output,"items");NSMutableArray *strings=[NSMutableArray array];
        if ([items isKindOfClass:NSArray.class] && [items count]<=32) for (id item in items) {
            id value=ReadObject(item,"string");
            if ([value isKindOfClass:NSString.class] && [value length]<=24000) [strings addObject:value];
        }
        NSString *answer=[[strings componentsJoinedByString:@"\n"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        BOOL valid=answer.length && answer.length<=24000;
        [self event:valid?@"workflow-text-returned":@"workflow-output-empty"];
        [self finish:valid?answer:nil code:valid?0:66];
    });
}
- (void)workflowRunnerClient:(id)executor didFinishRunningWorkflowWithOutput:(id)output error:(NSError *)error cancelled:(BOOL)cancelled {
    [self handleResult:output executor:executor error:error cancelled:cancelled];
}
- (void)workflowRunnerClient:(id)executor didFinishRunningWorkflowWithError:(NSError *)error cancelled:(BOOL)cancelled {
    [self handleResult:nil executor:executor error:error cancelled:cancelled];
}
@end
