#import "SP18TemporaryTurn.h"
#import "SP18WebAccountSession.h"
#import <WebKit/WebKit.h>
#import "SP18TemporaryScript.h"

@interface SP18TemporaryTurn () <WKNavigationDelegate,WKUIDelegate>
@property(nonatomic,strong) WKWebView *view;
@property(nonatomic,copy) NSString *question;
@property(nonatomic,copy) NSString *phase;
@property(nonatomic,copy) NSString *lastEvent;
@property(nonatomic,copy) void (^reply)(NSString *);
@property(nonatomic) BOOL loaded;
@property(nonatomic) BOOL attempted;
@property(nonatomic) NSTimeInterval deadline;
@end

@implementation SP18TemporaryTurn
- (void)event:(NSString *)event {
    if([event isEqualToString:self.lastEvent])return;
    self.lastEvent=event;
    if(self.eventHandler)self.eventHandler(event);
}
- (void)cancel {
    self.reply=nil;
    self.question=nil;
    self.view.navigationDelegate=nil;
    self.view.UIDelegate=nil;
    [self.view stopLoading];
    [self.view removeFromSuperview];
    self.view=nil;
}
- (void)finish:(NSString *)answer {
    void (^reply)(NSString *)=self.reply;
    [self cancel];
    if(reply)reply(answer);
}
- (void)fail:(NSString *)event {
    if(!self.reply)return;
    [self event:event];
    [self finish:self.attempted ?
        @"No he podido confirmar la respuesta temporal. No repetiré la consulta." :
        @"No he podido verificar el chat temporal. Revisa la cuenta en Ajustes de SiriPlus. No he enviado la consulta."];
}
- (void)start:(NSString *)question reply:(void (^)(NSString *))reply {
    NSAssert(NSThread.isMainThread,@"Main queue required");
    self.reply=reply;
    self.question=[question stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    self.phase=@"prepare";
    self.deadline=NSProcessInfo.processInfo.systemUptime+18;
    SP18WebAccountSession *account=SP18WebAccountSession.sharedSession;
    if(account.managingAccount) {
        [self finish:@"Cierra la ventana de la cuenta en Ajustes de SiriPlus antes de preguntar."];
        return;
    }
    @try {
        WKWebViewConfiguration *config=[account newConfiguration];
        if(!config || !self.question.length){[self fail:@"temporary-configuration"];return;}
        // A separate view for each turn. No navigation of the login view or
        // previously opened chats, even when Siri interrupts an earlier turn.
        self.view=[[WKWebView alloc] initWithFrame:CGRectMake(0,0,375,720) configuration:config];
        self.view.navigationDelegate=self;
        self.view.UIDelegate=self;
        [self.view loadRequest:SP18WebAccountSession.temporaryRequest];
        [self event:@"temporary-loading"];
    } @catch(__unused NSException *exception){[self fail:@"temporary-unavailable"];return;}
    __weak SP18TemporaryTurn *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,18*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        [weakSelf fail:@"temporary-timeout"];
    });
}
- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)action decisionHandler:(void (^)(WKNavigationActionPolicy))handler {
    NSURL *url=action.request.URL;
    BOOL main=action.targetFrame.isMainFrame;
    BOOL permitted=webView==self.view && action.targetFrame && (!main ||
        (!self.loaded && [url.scheme isEqualToString:@"https"] && [url.host isEqualToString:@"chatgpt.com"] &&
         (!url.port || url.port.integerValue==443) && [url.path isEqualToString:@"/"]));
    handler(permitted?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);
    if(main && !permitted)[self fail:@"temporary-navigation-blocked"];
}
- (void)webView:(__unused WKWebView *)view requestMediaCapturePermissionForOrigin:(__unused WKSecurityOrigin *)origin initiatedByFrame:(__unused WKFrameInfo *)frame type:(__unused WKMediaCaptureType)type decisionHandler:(void (^)(WKPermissionDecision))handler API_AVAILABLE(ios(15.0)) { handler(WKPermissionDecisionDeny); }
- (void)webView:(WKWebView *)view didFinishNavigation:(__unused WKNavigation *)navigation {
    if(view!=self.view || self.loaded)return;
    self.loaded=YES;
    [self advance];
}
- (void)webView:(__unused WKWebView *)view didFailProvisionalNavigation:(__unused WKNavigation *)navigation withError:(__unused NSError *)error {
    [self fail:@"temporary-load-failed"];
}
- (void)webView:(__unused WKWebView *)view didFailNavigation:(__unused WKNavigation *)navigation withError:(__unused NSError *)error {
    [self fail:@"temporary-load-failed"];
}
- (void)webViewWebContentProcessDidTerminate:(__unused WKWebView *)view { [self fail:@"temporary-process-terminated"]; }
- (void)advance {
    if(!self.reply || !self.view)return;
    if(NSProcessInfo.processInfo.systemUptime>=self.deadline){[self fail:@"temporary-timeout"];return;}
    if(SP18WebAccountSession.sharedSession.managingAccount){[self fail:@"temporary-account-change"];return;}
    __weak SP18TemporaryTurn *weakSelf=self;
    NSDictionary *arguments=@{@"action":self.phase,@"prompt":[self.phase isEqualToString:@"prepare"]?@"":self.question};
    [self.view callAsyncJavaScript:SP18TemporaryScript arguments:arguments inFrame:nil inContentWorld:WKContentWorld.defaultClientWorld completionHandler:^(id value,NSError *error){
        SP18TemporaryTurn *turn=weakSelf;
        if(!turn.reply)return;
        if(error || ![value isKindOfClass:NSDictionary.class]){[turn fail:@"temporary-script-error"];return;}
        NSString *step=value[@"step"];
        NSString *reason=value[@"reason"];
        if([step isEqualToString:@"ready"]) {
            [turn event:@"temporary-confirmed"];turn.phase=@"fill";
        } else if([step isEqualToString:@"entered"]) {
            [turn event:@"temporary-entered"];turn.phase=@"submit";
        } else if([step isEqualToString:@"sent"]) {
            turn.attempted=YES;
            [turn event:@"temporary-submitted"];turn.phase=@"response";
        } else if([step isEqualToString:@"done"] && turn.attempted) {
            NSString *text=value[@"text"];
            if(![text isKindOfClass:NSString.class] || !text.length || text.length>24000){[turn fail:@"temporary-invalid-output"];return;}
            [turn event:@"temporary-response-confirmed"];[turn finish:text];return;
        } else if([step isEqualToString:@"waiting"]) {
            if([reason isKindOfClass:NSString.class])[turn event:[@"temporary-wait-" stringByAppendingString:reason]];
        } else {
            [turn fail:[@"temporary-blocked-" stringByAppendingString:[reason isKindOfClass:NSString.class]?reason:@"unknown"]];return;
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,220*NSEC_PER_MSEC),dispatch_get_main_queue(),^{ [weakSelf advance]; });
    }];
}
@end
