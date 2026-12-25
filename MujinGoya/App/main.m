// MUJIN GOYA | iPhone and iPad, iOS 17+
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>

static NSString *const Scheme = @"mujingoya";
static NSString *const Host = @"localhost";
static NSString *const Start = @"mujingoya://localhost/index.html";

// Store screenshots: launched with -MGShot <stage>. The driver script exists only in simulator builds.
static NSString *shotStage(void) {
    return [[NSUserDefaults standardUserDefaults] stringForKey:@"MGShot"];
}
static BOOL localURL(NSURL *url) {
    return [url.scheme isEqualToString:Scheme] && [url.host isEqualToString:Host] && !url.port && !url.user && !url.password;
}

typedef void (^MGReply)(id, NSString *);
@interface MGBridge : NSObject <WKURLSchemeHandler, WKScriptMessageHandlerWithReply>
@property(nonatomic,weak) UIViewController *host;
@property(nonatomic,strong) NSOperationQueue *files;
@property(nonatomic,strong) NSURL *game;
@property(nonatomic,strong) NSURL *folder;
@property(nonatomic,strong) NSURL *save;
@end

@implementation MGBridge
- (instancetype)init {
    self = [super init];
    if (self) {
        self.files = [NSOperationQueue new];
        self.files.maxConcurrentOperationCount = 1;
        self.game = [[NSBundle mainBundle].resourceURL URLByAppendingPathComponent:@"Game"];
        NSURL *support = [[[NSFileManager defaultManager] URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask] firstObject];
        self.folder = [support URLByAppendingPathComponent:@"MujinGoya"];
        self.save = [self.folder URLByAppendingPathComponent:@"save.json"];
    }
    return self;
}
+ (NSDictionary *)copyAt:(NSURL *)file {
    NSData *data = [NSData dataWithContentsOfURL:file];
    id all = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    return [all isKindOfClass:[NSDictionary class]] ? all : nil;
}
// Runs before the page: puts the copy back if WebKit has lost its storage, then mirrors every save.
- (NSString *)keeper {
    NSDictionary *all = shotStage() ? nil : [MGBridge copyAt:self.save];
    NSData *json = [NSJSONSerialization dataWithJSONObject:all ?: @{} options:0 error:NULL];
    NSString *text = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
    BOOL small = [NSProcessInfo processInfo].physicalMemory < 3500000000ULL; // 3GB: iPhone SE 2, XR, 11 ...
    return [NSString stringWithFormat:@"window.LOWMEM=%d;(()=>{const B=%@,P=Storage.prototype,s=P.setItem,r=P.removeItem,"
        "post=(k,v)=>window.webkit.messageHandlers.mg.postMessage({op:'store',key:k,text:v}).catch(()=>{});"
        "try{if(!localStorage.getItem('mg-ok')){for(const k in B)s.call(localStorage,k,B[k]);s.call(localStorage,'mg-ok','1')}}catch(e){}"
        "P.setItem=function(k,v){s.call(this,k,v);if(this===localStorage&&String(k).startsWith('mujingoya'))post(String(k),String(v))};"
        "P.removeItem=function(k){r.call(this,k);if(this===localStorage&&String(k).startsWith('mujingoya'))post(String(k),null)}})()", small, text];
}
// The app never starts a network server. Only the bundled game files are readable.
- (void)webView:(WKWebView *)view startURLSchemeTask:(id<WKURLSchemeTask>)task {
    NSURL *url = task.request.URL;
    NSString *path = url.path;
    if ([path hasPrefix:@"/"]) path = [path substringFromIndex:1];
    NSDictionary *mimes = @{@"html":@"text/html", @"webp":@"image/webp", @"json":@"application/json", @"glb":@"model/gltf-binary", @"txt":@"text/plain"};
    NSString *type = mimes[path.pathExtension];
    NSData *body = nil;
    if (localURL(url) && type && [task.request.HTTPMethod isEqualToString:@"GET"] &&
        [path isEqualToString:path.lastPathComponent] && ![path hasPrefix:@"."]) {
        body = [NSData dataWithContentsOfURL:[self.game URLByAppendingPathComponent:path] options:NSDataReadingMappedIfSafe error:NULL];
    }
    if (!body) {
        [task didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorFileDoesNotExist userInfo:nil]];
        return;
    }
    // fetch() needs a status code, so answer as HTTP.
    NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{
        @"Content-Type": [type hasPrefix:@"text/"] ? [type stringByAppendingString:@"; charset=utf-8"] : type,
        @"Content-Length": [NSString stringWithFormat:@"%lu", (unsigned long)body.length]}];
    [task didReceiveResponse:response];
    [task didReceiveData:body];
    [task didFinish];
}
- (void)webView:(WKWebView *)view stopURLSchemeTask:(id<WKURLSchemeTask>)task {
    // Local files are delivered synchronously.
}
- (void)userContentController:(WKUserContentController *)controller didReceiveScriptMessage:(WKScriptMessage *)message replyHandler:(MGReply)reply {
    if (!message.frameInfo.isMainFrame || !localURL(message.frameInfo.request.URL) || ![message.body isKindOfClass:[NSDictionary class]]) {
        reply(nil, @"origin"); return;
    }
    NSDictionary *request = message.body;
    NSString *op = request[@"op"];
    if (![op isKindOfClass:[NSString class]]) { reply(nil, @"operation"); return; }
#if TARGET_OS_SIMULATOR
    if ([op isEqualToString:@"log"]) {
        NSURL *docs = [[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
        [[NSString stringWithFormat:@"%@", request[@"text"]] writeToURL:[docs URLByAppendingPathComponent:@"log.txt"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        reply(@"ok", nil); return;
    }
#endif
    BOOL shooting = shotStage() != nil;
    // Leaving the app right after a save must not cut the copy short.
    UIApplication *app = [UIApplication sharedApplication];
    __block UIBackgroundTaskIdentifier work = [app beginBackgroundTaskWithExpirationHandler:^{
        [app endBackgroundTask:work]; work = UIBackgroundTaskInvalid;
    }];
    [self.files addOperationWithBlock:^{
        @autoreleasepool {
            NSString *result = nil;
            if (shooting) {
                result = @"";
            } else if ([op isEqualToString:@"store"]) {
                // A copy of the save outside WebKit's own storage. No text means the key was removed.
                NSString *key = request[@"key"], *text = request[@"text"];
                if ([key isKindOfClass:[NSString class]] && [key hasPrefix:@"mujingoya"]) {
                    NSMutableDictionary *all = [[MGBridge copyAt:self.save] mutableCopy] ?: [NSMutableDictionary new];
                    if ([text isKindOfClass:[NSString class]]) all[key] = text; else [all removeObjectForKey:key];
                    NSData *json = [NSJSONSerialization dataWithJSONObject:all options:0 error:NULL];
                    if (json && [[NSFileManager defaultManager] createDirectoryAtURL:self.folder withIntermediateDirectories:YES attributes:nil error:NULL] &&
                        [json writeToURL:self.save atomically:YES]) result = @"ok";
                }
            }
            [[NSOperationQueue mainQueue] addOperationWithBlock:^{
                reply(result, result ? nil : @"storage");
                if (work != UIBackgroundTaskInvalid) { [app endBackgroundTask:work]; work = UIBackgroundTaskInvalid; }
            }];
        }
    }];
}
@end

@interface MGController : UIViewController <WKNavigationDelegate, WKUIDelegate>
@property(nonatomic,strong) WKWebView *web;
@property(nonatomic) BOOL died;
@end
@implementation MGController
- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }
- (void)viewDidLoad {
    [super viewDidLoad];
    UIColor *night = [UIColor colorWithRed:.055 green:.071 blue:.078 alpha:1];
    self.view.backgroundColor = night;
    MGBridge *bridge = [MGBridge new]; bridge.host = self;
    WKWebViewConfiguration *config = [WKWebViewConfiguration new];
    config.allowsInlineMediaPlayback = YES;
    config.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    [config setURLSchemeHandler:bridge forURLScheme:Scheme];
    [config.userContentController addScriptMessageHandlerWithReply:bridge contentWorld:[WKContentWorld pageWorld] name:@"mg"];
    [config.userContentController addUserScript:[[WKUserScript alloc] initWithSource:[bridge keeper] injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES]];
    WKWebView *web = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:config];
    self.web = web;
    web.opaque = NO; web.backgroundColor = night;
    web.scrollView.backgroundColor = night;
    web.scrollView.bounces = NO;
    web.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    web.scrollView.pinchGestureRecognizer.enabled = NO;
    web.allowsBackForwardNavigationGestures = NO;
    web.allowsLinkPreview = NO;
    web.UIDelegate = self; web.navigationDelegate = self;
    [self.view addSubview:web];
    [self boot];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.web.frame = self.view.safeAreaLayoutGuide.layoutFrame;
#if TARGET_OS_SIMULATOR
    // The simulator cannot be turned on its side, so iPad store pictures use the 13-inch landscape size directly.
    if (shotStage() && self.traitCollection.userInterfaceIdiom == UIUserInterfaceIdiomPad) self.web.frame = CGRectMake(0, 0, 1376, 1032);
#endif
}
static BOOL japanese(void) { return [[NSBundle mainBundle].preferredLocalizations.firstObject hasPrefix:@"ja"]; }
- (void)boot { [self.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:Start]]]; }
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)view { self.died = YES; [self boot]; }
- (void)webView:(WKWebView *)view decidePolicyForNavigationAction:(WKNavigationAction *)act decisionHandler:(void (^)(WKNavigationActionPolicy))complete {
    NSURL *url = act.request.URL;
    if (localURL(url) && [url.path isEqualToString:@"/index.html"]) { complete(WKNavigationActionPolicyAllow); return; }
    complete(WKNavigationActionPolicyCancel);
    if (act.navigationType == WKNavigationTypeLinkActivated && [url.scheme isEqualToString:@"https"])
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}
- (void)loadFailure:(NSError *)error {
    if (error.code == NSURLErrorCancelled || self.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:japanese() ? @"山奥の無人小屋" : @"The Unmanned Hut" message:japanese() ? @"ゲームの画面を開けませんでした。" : @"The game could not be opened." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:japanese() ? @"もう一度開く" : @"Try Again" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self boot]; }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)webView:(WKWebView *)view didFinishNavigation:(WKNavigation *)nav {
    // iOS stopped the page (usually memory): tell the title screen, which shows a small mark.
    if (self.died) { self.died = NO; [view evaluateJavaScript:@"(f=>f())(function f(){window.__died?window.__died('W'):setTimeout(f,300)})" completionHandler:nil]; }
    NSString *stage = shotStage();
    NSURL *file = [[NSBundle mainBundle] URLForResource:@"shotdriver" withExtension:@"js" subdirectory:@"Game"];
    NSString *driver = file ? [NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:NULL] : nil;
    if (!stage || !driver || [stage rangeOfCharacterFromSet:[[NSCharacterSet lowercaseLetterCharacterSet] invertedSet]].location != NSNotFound) return;
    [view evaluateJavaScript:[NSString stringWithFormat:@"window.__mgShot='%@';\n%@", stage, driver] completionHandler:nil];
#if TARGET_OS_SIMULATOR
    [self snap];
#endif
}
#if TARGET_OS_SIMULATOR
- (void)snap {
    [self.web evaluateJavaScript:@"window.SHOTOK===1" completionHandler:^(id value, NSError *error) {
        if (![value isEqual:@YES]) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self snap]; }); return; }
        [self.web takeSnapshotWithConfiguration:[WKSnapshotConfiguration new] completionHandler:^(UIImage *image, NSError *problem) {
            NSURL *folder = [[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
            [UIImagePNGRepresentation(image) writeToURL:[folder URLByAppendingPathComponent:@"shot.png"] atomically:YES];
        }];
    }];
}
#endif
- (void)webView:(WKWebView *)view didFailNavigation:(WKNavigation *)nav withError:(NSError *)error { [self loadFailure:error]; }
- (void)webView:(WKWebView *)view didFailProvisionalNavigation:(WKNavigation *)nav withError:(NSError *)error { [self loadFailure:error]; }
@end

@interface MGScene : NSObject <UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation MGScene
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UIWindow *window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    window.rootViewController = [MGController new]; self.window = window;
    [window makeKeyAndVisible];
}
@end
@interface MGApp : UIResponder <UIApplicationDelegate>
@end
@implementation MGApp
@end
int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([MGApp class])); }
}
