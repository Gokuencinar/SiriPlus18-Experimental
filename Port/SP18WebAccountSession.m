#import "SP18WebAccountSession.h"
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#include <fcntl.h>
#include <unistd.h>

@class SP18WebAccountSession;
@interface SP18AccountBrowser : UIViewController <WKNavigationDelegate,WKUIDelegate>
@property(nonatomic,strong) WKWebView *webView;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,weak) SP18WebAccountSession *owner;
@property(nonatomic) BOOL popup;
@end
@interface SP18WebAccountSession ()
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic) BOOL returnToSettings;
@property(nonatomic) NSUInteger transition;
@property(nonatomic,strong) SP18AccountBrowser *browser;
@property(nonatomic,weak) UIWindow *previousKeyWindow;
- (void)closeAccount;
- (void)minimizeAccount;
- (void)newTemporaryPage;
- (void)record:(NSDictionary *)report;
@end

@implementation SP18AccountBrowser
- (void)viewDidLoad {
    [super viewDidLoad];self.title=nil;self.view.backgroundColor=UIColor.systemBackgroundColor;
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Ocultar" style:UIBarButtonItemStylePlain target:self action:@selector(minimize:)];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:self.popup?@"Atrás":@"Cerrar" style:UIBarButtonItemStylePlain target:self action:@selector(close:)];
    if(!self.popup)self.navigationItem.rightBarButtonItems=@[
        self.navigationItem.rightBarButtonItem,
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"info.circle"] style:UIBarButtonItemStylePlain target:self action:@selector(inspect:)],
        [[UIBarButtonItem alloc] initWithTitle:@"Temporal" style:UIBarButtonItemStylePlain target:self action:@selector(fresh:)]];
    if(!self.popup)self.navigationItem.rightBarButtonItems[1].accessibilityLabel=@"Estado";
    self.status=[UILabel new];self.status.text=@"Cambia de app con el selector y vuelve a Ajustes para continuar.";self.status.numberOfLines=0;self.status.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.status.translatesAutoresizingMaskIntoConstraints=NO;self.webView.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:self.status];[self.view addSubview:self.webView];
    [NSLayoutConstraint activateConstraints:@[
        [self.status.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [self.status.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [self.status.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [self.webView.topAnchor constraintEqualToAnchor:self.status.bottomAnchor constant:8],
        [self.webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.webView.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]]];
}
- (void)minimize:(__unused id)sender { [self.owner minimizeAccount]; }
- (void)close:(__unused id)sender { if(self.popup)[self.navigationController popViewControllerAnimated:YES];else[self.owner closeAccount]; }
- (void)inspect:(__unused id)sender { [self.owner inspectState]; }
- (void)fresh:(__unused id)sender { [self.owner newTemporaryPage]; }
- (void)webView:(WKWebView *)webView didFinishNavigation:(__unused WKNavigation *)navigation {
    self.status.text=[NSString stringWithFormat:@"%@ · Puedes cambiar de app y volver a Ajustes para continuar.",webView.URL.host?:@"Cargando"];
    if(!self.popup)[self.owner inspectState];
}
- (void)webView:(__unused WKWebView *)view didFailProvisionalNavigation:(__unused WKNavigation *)navigation withError:(NSError *)error {
    self.status.text=[NSString stringWithFormat:@"No se pudo cargar la página (%ld).",(long)error.code];
    [self.owner record:@{@"event":@"navigation-failed",@"code":@(error.code),@"domain":error.domain}];
}
- (void)webViewWebContentProcessDidTerminate:(__unused WKWebView *)webView {
    self.status.text=@"La página se ha detenido. Pulsa Temporal para volver a cargarla.";
    [self.owner record:@{@"event":@"web-content-terminated"}];
}
- (void)webView:(__unused WKWebView *)view decidePolicyForNavigationAction:(WKNavigationAction *)action decisionHandler:(void (^)(WKNavigationActionPolicy))handler {
    NSString *scheme=action.request.URL.scheme.lowercaseString;
    handler([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"about"]?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);
}
- (WKWebView *)webView:(__unused WKWebView *)view createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration forNavigationAction:(WKNavigationAction *)action windowFeatures:(__unused WKWindowFeatures *)features {
    if(action.targetFrame)return nil;
    SP18AccountBrowser *popup=[SP18AccountBrowser new];popup.owner=self.owner;popup.popup=YES;
    popup.webView=[[WKWebView alloc] initWithFrame:CGRectZero configuration:configuration];
    popup.webView.navigationDelegate=popup;popup.webView.UIDelegate=popup;
    [self.navigationController pushViewController:popup animated:YES];return popup.webView;
}
- (void)webViewDidClose:(__unused WKWebView *)webView { if(self.popup)[self.navigationController popViewControllerAnimated:YES]; }
- (void)webView:(__unused WKWebView *)view requestMediaCapturePermissionForOrigin:(__unused WKSecurityOrigin *)origin initiatedByFrame:(__unused WKFrameInfo *)frame type:(__unused WKMediaCaptureType)type decisionHandler:(void (^)(WKPermissionDecision))handler API_AVAILABLE(ios(15.0)) { handler(WKPermissionDecisionDeny); }
@end

@implementation SP18WebAccountSession
+ (instancetype)sharedSession { static SP18WebAccountSession *session;static dispatch_once_t once;dispatch_once(&once,^{session=[self new];});return session; }
- (WKWebViewConfiguration *)newConfiguration {
    if(@available(iOS 17.0,*)) {
        WKWebViewConfiguration *config=[WKWebViewConfiguration new];
        NSUUID *profile=[[NSUUID alloc] initWithUUIDString:@"F77520A6-E3CC-45CC-B36A-4E2F3D0C21F8"];
        config.websiteDataStore=[WKWebsiteDataStore dataStoreForIdentifier:profile];
        config.mediaTypesRequiringUserActionForPlayback=WKAudiovisualMediaTypeAll;
        return config;
    }
    return nil;
}
- (BOOL)managingAccount { return self.window && (!self.window.hidden || self.returnToSettings); }
+ (NSURLRequest *)temporaryRequest {
    return [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://chatgpt.com/?temporary-chat=true"]];
}
- (void)record:(NSDictionary *)report {
    // Only bounded status/control metadata. No cookies, credentials, HTML,
    // history titles, prompts, answers, URL queries or conversation identifiers.
    NSData *data=[NSJSONSerialization dataWithJSONObject:report options:0 error:NULL];
    if(!data || data.length>32768)return;
    int fd=open("/var/mobile/Library/Logs/SiriPlus18Web.json",O_WRONLY|O_CREAT|O_TRUNC|O_NOFOLLOW,0600);
    if(fd>=0){write(fd,data.bytes,data.length);close(fd);}
}
- (void)showAccount {
    NSAssert(NSThread.isMainThread,@"Main queue required");
    @try {
        if(!self.browser) {
            WKWebViewConfiguration *config=[self newConfiguration];
            if(!config){ [self record:@{@"event":@"isolated-store-unavailable"}];return; }
            self.browser=[SP18AccountBrowser new];self.browser.owner=self;
            self.browser.webView=[[WKWebView alloc] initWithFrame:CGRectZero configuration:config];
            self.browser.webView.navigationDelegate=self.browser;self.browser.webView.UIDelegate=self.browser;
            UIWindowScene *scene=nil;
            for(UIScene *candidate in UIApplication.sharedApplication.connectedScenes) {
                if(![candidate isKindOfClass:UIWindowScene.class] || candidate.activationState!=UISceneActivationStateForegroundActive)continue;
                scene=(UIWindowScene *)candidate;
                for(UIWindow *window in scene.windows)if(window.isKeyWindow){self.previousKeyWindow=window;break;}
                if(self.previousKeyWindow)break;
            }
            if(scene)self.window=[[UIWindow alloc] initWithWindowScene:scene];else self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
            // Leave the home indicator and its gesture region to iOS.
            CGRect frame=scene?scene.coordinateSpace.bounds:UIScreen.mainScreen.bounds;
            frame.size.height-=MAX(28.0,self.previousKeyWindow.safeAreaInsets.bottom);
            self.window.frame=frame;self.window.windowLevel=UIWindowLevelAlert+1;
            self.window.rootViewController=[[UINavigationController alloc] initWithRootViewController:self.browser];
            [self newTemporaryPage];
        }
        self.returnToSettings=NO;
        self.transition++;
        UIWindow *current=self.window.windowScene.keyWindow;
        if(current && current!=self.window)self.previousKeyWindow=current;
        self.window.hidden=NO;[self.window makeKeyAndVisible];
        [self record:@{@"event":@"account-window-shown"}];
    } @catch(__unused NSException *exception) { [self record:@{@"event":@"account-window-unavailable"}]; }
}
- (void)closeAccount {
    self.transition++;
    self.returnToSettings=NO;
    if(!self.window || self.window.hidden)return;
    [self.window endEditing:YES];
    BOOL wasKey=self.window.isKeyWindow;
    self.window.hidden=YES;
    if(wasKey)[self.previousKeyWindow makeKeyWindow];
    [self record:@{@"event":@"account-hidden"}];
}
- (void)minimizeAccount {
    [self closeAccount];
    // The Settings row can also reopen the same page without a scene change.
}
- (void)settingsDidChange:(NSString *)event {
    if(!self.window)return;
    if([event isEqualToString:@"settings-inactive"]) {
        self.transition++;
        if(self.window.hidden)return;
        [self closeAccount];
        self.returnToSettings=YES;
        [self record:@{@"event":@"settings-suspended"}];
    } else if([event isEqualToString:@"settings-active"] && self.returnToSettings) {
        NSUInteger transition=++self.transition;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,300*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            if(!self.returnToSettings || transition!=self.transition)return;
            [self showAccount];
            if(!self.window.hidden)[self record:@{@"event":@"settings-resumed"}];
        });
    }
}
- (void)newTemporaryPage { [self.browser.webView loadRequest:[SP18WebAccountSession temporaryRequest]]; }
- (void)inspectState {
    if(!self.browser.webView)return;
    // Report control types and counts only on the home page.
    NSString *script=@"(()=>{const u=new URL(location.href);const r={host:u.hostname,pathKind:u.pathname==='/'?'home':u.pathname.startsWith('/c/')?'conversation':'other'};if(u.origin!=='https://chatgpt.com'||u.pathname!=='/')return r;const main=document.querySelector('main');r.main=!!main;const editor=main?.querySelector('#prompt-textarea,textarea,[contenteditable=true][role=textbox]');r.editor=editor?{tag:editor.tagName,id:editor.id,editable:editor.getAttribute('contenteditable')}:null;r.messages=main?.querySelectorAll('[data-message-author-role]').length??0;r.temporaryHeading=[...(main?.querySelectorAll('h1,h2')??[])].some(e=>/^(temporary chat|chat temporal)$/i.test(e.textContent.trim()));r.controls=[...document.querySelectorAll('button')].filter(e=>{const t=e.getAttribute('data-testid')||'';const a=e.getAttribute('aria-label')||'';return /temporary|temporal|send-button|login-button|signup-button|composer-submit/i.test(t)||/^(temporary chat|chat temporal|turn (on|off) temporary chat|activar chat temporal|desactivar chat temporal)$/i.test(a)}).slice(0,20).map(e=>({testid:e.getAttribute('data-testid'),label:e.getAttribute('aria-label'),pressed:e.getAttribute('aria-pressed'),state:e.getAttribute('data-state'),disabled:e.disabled}));return r})()";
    NSString *status=[NSString stringWithFormat:
        @"(()=>{const r=%@;if(!r.main)return r;"
         "const main=document.querySelector('main');"
         "const count=s=>Math.min(10,main.querySelectorAll(s).length);"
         "r.articles=count('article');r.markdown=count('.markdown');"
         "r.author=count('[data-message-author-role=assistant]');r.user=count('[data-message-author-role=user]');"
         "r.section=count('section');r.turn=count('[data-testid^=conversation-turn-]');"
         "r.copy=count('button[aria-label=Copiar],button[aria-label=Copy]');"
         "r.header=[...document.querySelectorAll('header *,h1,h2')].some(e=>/^(temporary chat|chat temporal)$/i.test(e.innerText?.trim()));"
         "return r})()",script];
    __weak SP18WebAccountSession *weakSelf=self;
    [self.browser.webView evaluateJavaScript:status completionHandler:^(id result,NSError *error){
        SP18WebAccountSession *strongSelf=weakSelf;if(!strongSelf)return;
        if(error){[strongSelf record:@{@"event":@"page-inspection-unavailable",@"code":@(error.code)}];return;}
        if([result isKindOfClass:NSDictionary.class]){
            [strongSelf record:@{@"event":@"page-controls",@"controls":result}];
            if([result[@"main"] boolValue] && [result[@"editor"] isKindOfClass:NSDictionary.class])
                strongSelf.browser.status.text=([result[@"temporaryHeading"] boolValue] || [result[@"header"] boolValue])?@"Chat temporal visible. Pulsa Cerrar para usar Siri.":@"Pulsa Temporal para iniciar un chat temporal.";
        }
    }];
}
@end
