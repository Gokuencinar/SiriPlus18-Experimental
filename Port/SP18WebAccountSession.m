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
@property(nonatomic,strong) UIWindow *resumeWindow;
@property(nonatomic,strong) SP18AccountBrowser *browser;
@property(nonatomic,weak) UIWindow *previousKeyWindow;
- (void)closeAccount;
- (void)minimizeAccount;
- (void)newTemporaryPage;
- (void)record:(NSDictionary *)report;
@end

@implementation SP18AccountBrowser
- (void)viewDidLoad {
    [super viewDidLoad];self.title=@"SiriPlus";self.view.backgroundColor=UIColor.systemBackgroundColor;
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Minimizar" style:UIBarButtonItemStylePlain target:self action:@selector(minimize:)];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:self.popup?@"Atrás":@"Cerrar" style:UIBarButtonItemStylePlain target:self action:@selector(close:)];
    if(!self.popup)self.navigationItem.rightBarButtonItems=@[
        self.navigationItem.rightBarButtonItem,
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"info.circle"] style:UIBarButtonItemStylePlain target:self action:@selector(inspect:)],
        [[UIBarButtonItem alloc] initWithTitle:@"Temporal" style:UIBarButtonItemStylePlain target:self action:@selector(fresh:)]];
    if(!self.popup)self.navigationItem.rightBarButtonItems[1].accessibilityLabel=@"Estado";
    self.status=[UILabel new];self.status.text=@"Para consultar un código, pulsa Minimizar y después Volver a SiriPlus.";self.status.numberOfLines=0;self.status.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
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
    self.status.text=[NSString stringWithFormat:@"%@ · Pulsa Minimizar para consultar el código en otra app.",webView.URL.host?:@"Cargando"];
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
            WKWebViewConfiguration *config=[WKWebViewConfiguration new];
            if(@available(iOS 17.0,*))config.websiteDataStore=[WKWebsiteDataStore dataStoreForIdentifier:[[NSUUID alloc] initWithUUIDString:@"F77520A6-E3CC-45CC-B36A-4E2F3D0C21F8"]];
            else { [self record:@{@"event":@"isolated-store-unavailable"}];return; }
            config.mediaTypesRequiringUserActionForPlayback=WKAudiovisualMediaTypeAll;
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
            self.window.frame=UIScreen.mainScreen.bounds;self.window.windowLevel=UIWindowLevelAlert+5000;
            self.window.rootViewController=[[UINavigationController alloc] initWithRootViewController:self.browser];
            [self newTemporaryPage];
        }
        self.resumeWindow.hidden=YES;self.resumeWindow=nil;
        UIWindow *current=self.window.windowScene.keyWindow;
        if(current && current!=self.window)self.previousKeyWindow=current;
        self.window.hidden=NO;[self.window makeKeyAndVisible];
        [self record:@{@"event":@"account-window-shown"}];
    } @catch(__unused NSException *exception) { [self record:@{@"event":@"account-window-unavailable"}]; }
}
- (void)closeAccount {
    self.resumeWindow.hidden=YES;self.resumeWindow=nil;
    [self.window endEditing:YES];
    self.window.hidden=YES;[self.previousKeyWindow makeKeyWindow];
}
- (void)minimizeAccount {
    // Keep the entire navigation stack alive, including provider popups.
    // Only the small return button occupies the screen while the user is away.
    CGRect bounds=self.window.bounds;
    CGFloat top=self.window.safeAreaInsets.top;
    UIWindowScene *scene=self.window.windowScene;
    [self closeAccount];
    CGRect frame=CGRectMake(CGRectGetWidth(bounds)-166,MAX(48,top)+56,158,44);
    UIWindow *pill=scene?[[UIWindow alloc] initWithWindowScene:scene]:[[UIWindow alloc] initWithFrame:frame];
    pill.windowLevel=self.window.windowLevel;
    pill.rootViewController=[UIViewController new];
    pill.frame=frame;
    UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:@"Volver a SiriPlus" forState:UIControlStateNormal];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    button.backgroundColor=UIColor.systemIndigoColor;
    button.layer.cornerRadius=20;
    button.frame=pill.bounds;
    button.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    [button addTarget:self action:@selector(showAccount) forControlEvents:UIControlEventTouchUpInside];
    [pill.rootViewController.view addSubview:button];
    self.resumeWindow=pill;
    pill.hidden=NO;
    [self record:@{@"event":@"account-minimized"}];
    __weak UIWindow *weakPill=pill;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,180*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        if(weakPill && self.resumeWindow==weakPill){self.resumeWindow.hidden=YES;self.resumeWindow=nil;}
    });
}
- (void)newTemporaryPage { [self.browser.webView loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"https://chatgpt.com/?temporary-chat=true"]]]; }
- (void)inspectState {
    if(!self.browser.webView)return;
    // Inspect only the empty home page, never a saved conversation or a login
    // form. Report static composer/privacy controls rather than page content.
    NSString *script=@"(()=>{const u=new URL(location.href);const r={host:u.hostname,pathKind:u.pathname==='/'?'home':u.pathname.startsWith('/c/')?'conversation':'other'};if(u.origin!=='https://chatgpt.com'||u.pathname!=='/')return r;const main=document.querySelector('main');r.main=!!main;const editor=main?.querySelector('#prompt-textarea,textarea,[contenteditable=true][role=textbox]');r.editor=editor?{tag:editor.tagName,id:editor.id,editable:editor.getAttribute('contenteditable')}:null;r.messages=main?.querySelectorAll('[data-message-author-role]').length??0;r.temporaryHeading=[...(main?.querySelectorAll('h1,h2')??[])].some(e=>/^(temporary chat|chat temporal)$/i.test(e.textContent.trim()));r.controls=[...document.querySelectorAll('button')].filter(e=>{const t=e.getAttribute('data-testid')||'';const a=e.getAttribute('aria-label')||'';return /temporary|temporal|send-button|login-button|signup-button|composer-submit/i.test(t)||/^(temporary chat|chat temporal|turn (on|off) temporary chat|activar chat temporal|desactivar chat temporal)$/i.test(a)}).slice(0,20).map(e=>({testid:e.getAttribute('data-testid'),label:e.getAttribute('aria-label'),pressed:e.getAttribute('aria-pressed'),state:e.getAttribute('data-state'),disabled:e.disabled}));return r})()";
    __weak SP18WebAccountSession *weakSelf=self;
    [self.browser.webView evaluateJavaScript:script completionHandler:^(id result,NSError *error){
        SP18WebAccountSession *strongSelf=weakSelf;if(!strongSelf)return;
        if(error){[strongSelf record:@{@"event":@"page-inspection-unavailable",@"code":@(error.code)}];return;}
        if([result isKindOfClass:NSDictionary.class]){
            [strongSelf record:@{@"event":@"page-controls",@"controls":result}];
            if([result[@"main"] boolValue] && [result[@"editor"] isKindOfClass:NSDictionary.class])
                strongSelf.browser.status.text=[result[@"temporaryHeading"] boolValue]?@"Chat temporal visible. Envío en preparación.":@"Pulsa Temporal para iniciar un chat temporal.";
        }
    }];
}
@end
