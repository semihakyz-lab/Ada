#ifndef APP_STORE
#define APP_STORE 0
#endif
#import <CoreAudio/CoreAudio.h>
#import <IOBluetooth/IOBluetooth.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import <Carbon/Carbon.h>
#import <ImageIO/ImageIO.h>

#include "Views.h"
#include "DropPanel.h"
#include "CaseScan.h"
extern void AdaInstall(void *, int32_t (*)(void *));
extern double AdaPlace(double,double,int32_t,int32_t,double *,double *);
extern void AdaCommand(const char *, const char *);
#if !APP_STORE
#include "ScreenLayer.inc"
#else
static int32_t AdaPin(void *object){return 0;}
#endif
@interface Island : NSPanel
@property(nonatomic) BOOL pinnedAtTop,editingInput;
@end
@implementation Island
- (NSRect)constrainFrameRect:(NSRect)frame toScreen:(NSScreen *)screen {
    if(self.pinnedAtTop)return frame;
    return [super constrainFrameRect:frame toScreen:screen];
}
- (BOOL)canBecomeKeyWindow { return self.editingInput; }
- (BOOL)performKeyEquivalent:(NSEvent *)e {
    if ((e.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask)==NSEventModifierFlagCommand) {
        SEL action = NSSelectorFromString(@{@"c":@"copy:",@"v":@"paste:",@"a":@"selectAll:",@"x":@"cut:",@"z":@"undo:"}[e.charactersIgnoringModifiers] ?: @"");
        if (action && [NSApp sendAction:action to:nil from:self]) return YES;
    }
    return [super performKeyEquivalent:e];
}
@end

static NSString *thumbnail(NSData *data) {
    CGImageSourceRef src=CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);
    if (!src) return @"";
    NSDictionary *options=@{(id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
       (id)kCGImageSourceCreateThumbnailWithTransform:@YES,(id)kCGImageSourceThumbnailMaxPixelSize:@320};
    CGImageRef img=CGImageSourceCreateThumbnailAtIndex(src,0,(__bridge CFDictionaryRef)options);
    CFRelease(src);
    if(!img) return @"";
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithCGImage:img];
    CGImageRelease(img);
    return [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] base64EncodedStringWithOptions:0];
}
@interface Ada : NSObject<NSApplicationDelegate,NSDraggingDestination,NSSharingServiceDelegate,WKScriptMessageHandler,NSWindowDelegate,WKNavigationDelegate> {
    Island *panel;
    WKWebView *web;
    NSMutableArray *items;
    NSInteger change,limit;
    BOOL expanded,paused,save,ready;
    NSString *path,*note,*notePath,*clipIssue,*fallbackName;
    BOOL lastMediaAllowed;
    NSInteger retryChange;
    int clipRetries;
    NSTimer *clipboardTimer,*noteTimer;
    NSOperationQueue *archiveQueue;
    NSUInteger archiveVersion;
    BOOL noteDirty;
    BOOL memoryNote,expire,vaultLocked;
    double noteTime;
    NSString *boardKeyLabel,*shotKeyLabel;
    IOBluetoothDevice *headset;
    IOBluetoothUserNotification *connectObserver,*disconnectObserver;
    NSDictionary *battery;
    BOOL reading,startedAudio,showingAudio;
    NSUInteger batteryAttempts,probeGeneration,reportTicks;
    NSTimer *deviceTimer,*probeTimer;
    BOOL probeBusy,caseBanner;
    NSDictionary *directSnapshot,*reportSnapshot;
    NSDate *lastReport;
#if !APP_STORE
    CaseScan *caseScan;
    NSUInteger scanEpoch;
    BOOL scanUnavailable;
#endif
    NSDate *lastBattery;
    NSUInteger audioGeneration;
    BOOL showingMedia;
    double hoverStart,lastInside,lastQuery;
    NSString *lyricPlayer; double lyricQuery;
    NSInteger pulseWidth;
    NSUInteger mediaEpoch,mediaBusy;
    dispatch_queue_t mediaQueue;
    NSArray *players;
    NSString *lastBrowser;
    NSVisualEffectView *blur;
    NSView *bridgeView,*cameraBox;
    AdaDropCard *surface;
    NSPanel *receiver;
    BOOL choosingFiles;
    NSSharingService *airService;
    BOOL dropActive; double releaseAt;
    NSMutableArray *handles,*shelf,*quick;
    NSArray *shortcuts;
    NSInteger lastDrag,cameraToken;
    AVCaptureSession *camera;
    dispatch_queue_t cameraQueue;
    EKEventStore *events;
    NSDate *eventStart;
    NSURL *joinURL,*tempDir,*shotURL;
    BOOL quickOCR,capturing,stickyShelf,wasMouseDown,nearby;
    NSPoint previousPoint;

    Island *wheel;
    WKWebView *wheelWeb;
    NSInteger wheelPage,wheelSession;
    BOOL wheelReady;
    NSTimer *wheelTimeout;
}
- (void)toggle;
- (void)takeShot;
- (void)openWheel:(NSInteger)page;
@end
extern int32_t AdaDeferQuit(void), AdaScreenAccess(void);
@implementation Ada
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
    return AdaDeferQuit() ? NSTerminateLater : NSTerminateNow;
}
#include "Privacy.inc"
#include "Bluetooth.inc"
#include "Media.inc"
#include "Modules.inc"
- (BOOL)restoreClip:(NSDictionary *)entry {
            NSDictionary *raw=entry[@"raw"];
            NSPasteboard *pb=NSPasteboard.generalPasteboard;
            NSMutableArray *objects=[NSMutableArray array];
            if(raw[@"files"]){
                for(NSString *file in raw[@"files"]){
                    if(![NSFileManager.defaultManager fileExistsAtPath:file]){[self send:@"Dosya bulunamadı"];return NO;}
                    [objects addObject:[NSURL fileURLWithPath:file]];
                }
            } else {
                NSPasteboardItem *obj=[NSPasteboardItem new];
                for(NSString *type in raw) [obj setData:raw[type] forType:type];
                [objects addObject:obj];
            }
            [pb clearContents]; BOOL ok=[pb writeObjects:objects];change=pb.changeCount;
    return ok;
}
#include "Wheel.inc"
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
    archiveQueue=[NSOperationQueue new];archiveQueue.maxConcurrentOperationCount=1;
    archiveQueue.qualityOfService=NSQualityOfServiceUtility;
    if(![prefs boolForKey:@"terms.v4.0"]){
        if(![NSProcessInfo.processInfo.arguments containsObject:@"--terms-4.0"]){
            NSURL *url=[NSBundle.mainBundle URLForResource:@"Sozlesme" withExtension:@"txt"];
            NSString *terms=url?[NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil]:nil;
            if(!terms.length){[NSApp terminate:nil];return;}
            NSString *receiptPath=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/AdaIsland/accepted-terms.txt"];
            NSString *receipt=[NSString stringWithContentsOfFile:receiptPath encoding:NSUTF8StringEncoding error:nil];
            if(![receipt isEqual:terms]){
            NSAlert *a=[NSAlert new];a.messageText=@"Ada · Kullanım ve gizlilik koşulları";
            a.informativeText=@"Kabul etmek isteğe bağlı izinleri açmaz.";
            NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(0,0,520,320)];
            scroll.hasVerticalScroller=YES;
            NSTextView *text=[[NSTextView alloc]initWithFrame:scroll.contentView.bounds];
            text.editable=NO;text.string=terms;text.font=[NSFont systemFontOfSize:13];
            text.verticallyResizable=YES;text.textContainer.widthTracksTextView=YES;
            scroll.documentView=text;a.accessoryView=scroll;
            [a addButtonWithTitle:@"Çık"];[a addButtonWithTitle:@"Kabul et ve devam et"];
            [NSApp activateIgnoringOtherApps:YES];
            if([a runModal]!=NSAlertSecondButtonReturn){[NSApp terminate:nil];return;}
            }
        }
        [prefs setBool:YES forKey:@"terms.v4.0"];
    }
    limit=MAX(5,MIN(50,[prefs integerForKey:@"limit"] ?: 10));
    save=[prefs boolForKey:@"save"];
    paused=![prefs boolForKey:@"clipboardOptIn"] || [prefs boolForKey:@"paused"];
    note=@"";
    NSString *folder=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"AdaIsland"];
    [NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil];
    path=[folder stringByAppendingPathComponent:@"history.aes"];
    notePath=[folder stringByAppendingPathComponent:@"note.aes"];
    memoryNote=[prefs boolForKey:@"memoryNote"];
    expire=[prefs boolForKey:@"expire"];
    noteTime=[prefs doubleForKey:@"noteTime"];
    items=[NSMutableArray array];
    [self restorePrivateData:NO];
    if(vaultLocked){items=[NSMutableArray array];note=@"";}
    [self expirePrivateData];
    [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *t){[self expirePrivateData];}];
    panel=[[Island alloc] initWithContentRect:NSMakeRect(0,0,198,36) styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    panel.opaque=NO; panel.backgroundColor=NSColor.clearColor; panel.hasShadow=NO;
    // One persistent window across Spaces. Never remove or recreate it on focus changes.
    panel.level=NSPopUpMenuWindowLevel+1; panel.hidesOnDeactivate=NO; panel.delegate=self;
    panel.animationBehavior=NSWindowAnimationBehaviorNone;
    panel.movable=NO; panel.canHide=NO; panel.excludedFromWindowsMenu=YES;
    NSWindowCollectionBehavior flags=NSWindowCollectionBehaviorCanJoinAllSpaces |
        NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorStationary |
        NSWindowCollectionBehaviorIgnoresCycle;
    if(@available(macOS 13.0,*))flags|=NSWindowCollectionBehaviorCanJoinAllApplications;
    panel.collectionBehavior=flags;
    NSEventMask clicks=NSEventMaskLeftMouseDown|NSEventMaskRightMouseDown|NSEventMaskOtherMouseDown;
    [NSEvent addGlobalMonitorForEventsMatchingMask:clicks handler:^(NSEvent *e){
        [self closeWheel];
        [self dismissOnOutsideClick];
    }];
    [NSEvent addLocalMonitorForEventsMatchingMask:clicks handler:^NSEvent *(NSEvent *e){
        if(e.window==self->wheel && self->wheel)return e;
        [self closeWheel];
        if(e.window!=self->panel)[self dismissOnOutsideClick];
        return e;
    }];
    WKWebViewConfiguration *cfg=[WKWebViewConfiguration new];
    cfg.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;
    [cfg.userContentController addScriptMessageHandler:self name:@"ada"];
    web=[[WKWebView alloc] initWithFrame:panel.contentView.bounds configuration:cfg];
    [web setValue:@NO forKey:@"drawsBackground"];
    web.underPageBackgroundColor=NSColor.clearColor;
    web.focusRingType=NSFocusRingTypeNone;
    web.navigationDelegate=self;
    blur=[[NSVisualEffectView alloc]initWithFrame:panel.contentView.bounds];
    blur.material=NSVisualEffectMaterialHUDWindow;blur.blendingMode=NSVisualEffectBlendingModeBehindWindow;
    blur.state=NSVisualEffectStateActive;blur.wantsLayer=YES;blur.layer.cornerRadius=30;blur.layer.masksToBounds=YES;
    blur.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    bridgeView=[[NSView alloc]initWithFrame:NSZeroRect];bridgeView.wantsLayer=YES;
    bridgeView.layer.backgroundColor=NSColor.blackColor.CGColor;
    [panel.contentView addSubview:bridgeView];[panel.contentView addSubview:blur];[panel.contentView addSubview:web];
    lastMediaAllowed=[prefs boolForKey:@"allowMedia"];
    [self startModules];
    [NSNotificationCenter.defaultCenter addObserverForName:NSUserDefaultsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
        if(!self->ready)return;
        BOOL allowed=[NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"];
        if(self->lastMediaAllowed!=allowed){
            if(!allowed){self->lyricPlayer=nil;[self emit:@"lrc" data:@{}];}
            self->lastMediaAllowed=allowed;self->mediaEpoch++;self->lastQuery=0;self->players=@[];
            [self send:@""];
            if(self->showingMedia)[self pushPlayers:@""];
        }
        if([NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"]){
            if(!self->startedAudio && CBManager.authorization==CBManagerAuthorizationAllowedAlways){[self startAudio];[self send:@""];}
            [self syncCaseWatch];
        }else if(self->startedAudio){
            [self->connectObserver unregister];self->connectObserver=nil;
            [self stopBatteryWatch];[self useDevice:nil];self->startedAudio=NO;[self send:@""];
        }
    }];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(nativeEvent:) name:@"AdaNative" object:nil];
    AdaInstall((__bridge void *)panel,AdaPin);
    [web loadHTMLString:[NSString stringWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"Ada" ofType:@"html"] encoding:NSUTF8StringEncoding error:nil] baseURL:nil];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(dismissWheel:) name:NSWorkspaceActiveSpaceDidChangeNotification object:nil];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(dismissWheel:) name:NSWorkspaceSessionDidResignActiveNotification object:nil];
    mediaQueue=dispatch_queue_create("local.ada.media",DISPATCH_QUEUE_SERIAL);

    [self syncCapture];
}
- (void)syncCapture {
    [clipboardTimer invalidate];clipboardTimer=nil;
    if(paused || vaultLocked)return;
    change=NSPasteboard.generalPasteboard.changeCount;
    clipboardTimer=[NSTimer scheduledTimerWithTimeInterval:0.30 repeats:YES block:^(NSTimer *timer){[self capture];}];
    clipboardTimer.tolerance=.04;
}
- (void)webView:(WKWebView *)view decidePolicyForNavigationAction:(WKNavigationAction *)action decisionHandler:(void (^)(WKNavigationActionPolicy))handler {
    BOOL allowed=!(view==wheelWeb?wheelReady:ready) && action.targetFrame.isMainFrame && [action.request.URL.scheme isEqual:@"about"];
    handler(allowed?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)view {
    if(view==wheelWeb){[self closeWheel];wheelReady=NO;wheel.contentView=nil;wheelWeb=nil;wheel=nil;return;}
    [self stopCamera];[self placeHandles:@[]];ready=NO;showingMedia=NO;mediaEpoch++;hoverStart=0;
    [view loadHTMLString:[NSString stringWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"Ada" ofType:@"html"] encoding:NSUTF8StringEncoding error:nil] baseURL:nil];
}
- (void)layout {
    NSString *shape=[NSUserDefaults.standardUserDefaults dictionaryForKey:@"style"][@"shape"]?:@"auto";
    CGFloat w=expanded?684:showingAudio?480:showingMedia?408:(pulseWidth ? pulseWidth:198),h=expanded?424:showingAudio?64:showingMedia?148:pulseWidth?54:36;
    double x=0,y=0;
    CGFloat cap=AdaPlace(w,h,showingAudio?1:0,[shape isEqual:@"auto"]?1:[shape isEqual:@"notch"]?2:0,&x,&y);
    BOOL notch=cap>0,dock=notch||[shape isEqual:@"notch"];
    panel.pinnedAtTop=dock;
    CGFloat ear=(dock&&!expanded)?10:0;
    NSRect pinned=NSMakeRect(x-ear,y,w+ear*2,h+cap);
    if(!NSEqualRects(panel.frame,pinned))[panel setFrame:pinned display:YES animate:NO];
    web.frame=NSMakeRect(ear,0,w,h);
    bridgeView.hidden=!ear;
    bridgeView.frame=NSMakeRect(0,h-10,w+ear*2,cap+10);
    if(ear){
        CGMutablePathRef path=CGPathCreateMutable();
        CGFloat top=cap+10;
        CGPathMoveToPoint(path,NULL,0,top);CGPathAddLineToPoint(path,NULL,w+20,top);
        CGPathAddQuadCurveToPoint(path,NULL,w+10,top,w+10,cap);
        CGPathAddLineToPoint(path,NULL,w+10,0);CGPathAddLineToPoint(path,NULL,10,0);
        CGPathAddLineToPoint(path,NULL,10,cap);CGPathAddQuadCurveToPoint(path,NULL,10,top,0,top);
        CAShapeLayer *mask=[CAShapeLayer layer];mask.path=path;bridgeView.layer.mask=mask;CGPathRelease(path);
    }
    blur.hidden=YES;
    AdaCommand("layout","");
    blur.layer.maskedCorners=dock?(kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner):(kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner|kCALayerMinXMaxYCorner|kCALayerMaxXMaxYCorner);
    blur.frame=web.frame;
    [self emit:@"notch" data:@(notch)];
}
- (void)applicationDidChangeScreenParameters:(NSNotification *)n { AdaCommand("screens","");[self layout]; }
- (void)toggle {
    [self closeWheel];
    if(expanded){AdaCommand("wake","0");[self stopCamera];[self placeHandles:@[]];stickyShelf=NO;[self finishDrop];}
    pulseWidth=0;showingMedia=NO;mediaEpoch++;hoverStart=0;lastBrowser=nil;players=@[];showingAudio=NO; expanded=!expanded;
    [self layout];
    if(expanded && !dropActive && !choosingFiles){ [panel orderFrontRegardless]; }
    else { panel.editingInput=NO; [panel makeFirstResponder:nil]; if(panel.isKeyWindow)[panel resignKeyWindow]; }
    [self send:@""];
    AdaCommand("sync","");
}
- (void)nativeEvent:(NSNotification *)event {
    if([event.object isEqual:@"enableBluetooth"]){
        if([NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"] &&
           CBManager.authorization==CBManagerAuthorizationNotDetermined)[self startAudio];
        return;
    }
    if([event.object isEqual:@"keyLabels"]){
        boardKeyLabel=event.userInfo[@"board"];shotKeyLabel=event.userInfo[@"shot"];
        if(ready){[self send:@""];[self emit:@"shotKey" data:shotKeyLabel];}
        return;
    }
    if([event.object isEqual:@"hotkey"]){
        if(!ready || NSApp.modalWindow)return;
        NSInteger index=[event.userInfo[@"id"] integerValue];
        if(index==1)[self toggle];
        if(index==2){[self closeWheel];[self takeShot];}
        if(index>=3 && index<=5)[self openWheel:index-3];
        return;
    }
    if([event.object isEqual:@"reposition"]){[self layout];return;}
    if([event.object isEqual:@"openBoard"]){[self showModule:@"board"];return;}
    if([event.object isEqual:@"collapse"]){if(expanded)[self toggle];}
    if([event.object isEqual:@"context"])[self emit:@"context" data:event.userInfo[@"page"]];
    if([event.object isEqual:@"assistantReply"] && expanded)[self emit:@"assistantReply" data:event.userInfo];
    if([event.object isEqual:@"cover"] && showingMedia)[self emit:@"cover" data:event.userInfo];
    if([event.object isEqual:@"extras"])[self emit:@"extras" data:event.userInfo];
    if([event.object isEqual:@"hint"])[self hint:event.userInfo[@"text"]];
}
- (void)dismissOnOutsideClick { if(!NSApp.modalWindow && expanded && !stickyShelf && !choosingFiles && !dropActive && !panel.ignoresMouseEvents) [self toggle]; }
- (void)send:(NSString *)notice {
    if(!ready) return;
    NSMutableArray *list=[NSMutableArray array];
    if(expanded && !paused && !vaultLocked) for(NSDictionary *entry in items){
        NSMutableDictionary *view=[entry mutableCopy]; [view removeObjectForKey:@"raw"];
        [list addObject:view];
    }
    NSDictionary *state=@{@"open":@(expanded),@"mediaAllowed":@([NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"]),@"audioAllowed":@([NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"] && CBManager.authorization==CBManagerAuthorizationAllowedAlways),@"clipIssue":clipIssue?:@"",@"limit":@(limit),@"count":@(paused || vaultLocked ? 0 : items.count),@"items":list,@"hot":@(boardKeyLabel.length>0),@"boardKey":boardKeyLabel?:@"",@"paused":@(paused),@"opted":@([NSUserDefaults.standardUserDefaults boolForKey:@"clipboardOptIn"]),@"save":@(save),@"locked":@(vaultLocked),@"expire":@(expire),@"memoryNote":@(memoryNote),@"store":@(APP_STORE),@"notice":notice,@"note":expanded?note:@""};
    NSData *json=[NSJSONSerialization dataWithJSONObject:state options:0 error:nil];
    if(json) [web evaluateJavaScript:[NSString stringWithFormat:@"receive(%@)",[[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding]] completionHandler:nil];
}
- (void)commit:(NSString *)notice {
    NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
    [prefs setInteger:limit forKey:@"limit"]; [prefs setBool:save forKey:@"save"]; [prefs setBool:paused forKey:@"paused"];
    if(!vaultLocked && save)[self queueHistory];
    [self send:notice];
}
- (void)capture {
    if(vaultLocked || paused || !ready) return;
    NSPasteboard *pb=NSPasteboard.generalPasteboard;
    if(pb.changeCount==change) return;
    change=pb.changeCount;
    if(retryChange!=change){retryChange=change;clipRetries=0;}
    clipIssue=nil;
    if(NSApp.modalWindow || [NSApp.keyWindow.firstResponder isKindOfClass:NSSecureTextField.class])return;
    if(privatePaste(pb))return;
    NSArray *files=[pb readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
    NSMutableDictionary *raw=[NSMutableDictionary dictionary];
    NSString *kind=@"",*label=@"",*image=@"";
    NSUInteger size=0;
    if(files.count) {
        NSArray *paths=[files valueForKey:@"path"];
        raw[@"files"]=paths; kind=@"file"; label=[[paths valueForKey:@"lastPathComponent"] componentsJoinedByString:@" · "];
        size=[label length]*4;
    } else {
        for(NSString *type in @[NSPasteboardTypePNG,NSPasteboardTypeTIFF,NSPasteboardTypePDF,NSPasteboardTypeString,NSPasteboardTypeURL,NSPasteboardTypeRTF,NSPasteboardTypeHTML]){
            if(![pb.types containsObject:type]) continue;
            if([type isEqual:NSPasteboardTypeTIFF] && raw[NSPasteboardTypePNG]) continue;
            NSData *data=[pb dataForType:type];
            if(!data.length) continue;
            size+=data.length;
            if(size>32*1024*1024){ [self send:@"32 MB sınırı"]; return; }
            raw[type]=data;
        }
        if(!raw.count){
            if(!pb.types.count && clipRetries++<2){change=-1;return;}
            clipIssue=pb.types.count?@"Bu pano biçimi okunamadı":@"Pano erişimini macOS ayarlarından kontrol et";
            if(expanded)[self send:clipIssue];
            return;
        }
        NSData *photo=raw[NSPasteboardTypePNG] ?: raw[NSPasteboardTypeTIFF];
        if(photo){kind=@"image"; image=thumbnail(photo); label=@"Görsel";}
        else if(raw[NSPasteboardTypePDF]){kind=@"pdf";label=@"PDF belgesi";image=thumbnail(raw[NSPasteboardTypePDF]);}
        else {
            label=[pb stringForType:NSPasteboardTypeString] ?: [pb stringForType:NSPasteboardTypeURL] ?: @"Biçimli metin";
            kind=([label.lowercaseString hasPrefix:@"https://"] || [label.lowercaseString hasPrefix:@"http://"])?@"link":@"text";
            if([label rangeOfString:@"^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{3})$" options:NSRegularExpressionSearch].location!=NSNotFound) kind=@"color";
        }
    }
    if(change!=pb.changeCount) return;
    if(label.length>4096) label=[label substringWithRange:[label rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,4096)]];
    NSMutableArray *next=[items mutableCopy];
    BOOL pinned=NO;
    for(NSDictionary *old in items) if([old[@"raw"] isEqual:raw]){
        pinned=[old[@"pin"] boolValue]; [next removeObject:old]; break;
    }
    while(next.count>=limit || [[next valueForKeyPath:@"@sum.size"] unsignedIntegerValue]+size>128*1024*1024){
        NSDictionary *victim=nil;
        for(NSDictionary *old in next.reverseObjectEnumerator) if(![old[@"pin"] boolValue]){victim=old;break;}
        if(!victim){[self send:@"Havuz dolu"];return;}
        [next removeObject:victim];
    }
    [next insertObject:@{@"id":NSUUID.UUID.UUIDString,@"kind":kind,@"label":label,@"image":image,@"raw":raw,@"pin":@(pinned),@"size":@(size),@"time":@(NSDate.date.timeIntervalSince1970*1000)} atIndex:0];
    items=next; [self commit:@"Kaydedildi"];
    if(!expanded)[self emit:@"savedKind" data:kind];
}
- (void)userContentController:(WKUserContentController *)controller didReceiveScriptMessage:(WKScriptMessage *)message {
    if(message.webView==wheelWeb && wheelWeb){[self wheelMessage:message.body];return;}
    NSDictionary *msg=message.body;
    NSString *action=msg[@"action"];
    id val=msg[@"value"];
    if([action isEqual:@"ready"]){ready=YES;[self layout];[panel orderFrontRegardless];[self send:@""];if([NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"] && CBManager.authorization==CBManagerAuthorizationAllowedAlways)[self startAudio];[self loadModules];AdaCommand("sync","");return;}
    if([action isEqual:@"module"]){
        NSString *name=val[@"name"];id value=val[@"value"];
        if([name isEqual:@"stay"])stickyShelf=expanded&&[value boolValue];
        [self module:name value:value];
        if([name isEqual:@"style"])[self layout];
        return;
    }
#if !APP_STORE
    if([action isEqual:@"lyrics"] && [val isKindOfClass:NSString.class]){[self pickLyrics:val];return;}
    if([action isEqual:@"lyricsOff"]){lyricPlayer=nil;return;}
#endif
    if([action isEqual:@"album"] && [val isKindOfClass:NSString.class]){AdaCommand("art",[val UTF8String]);return;}
    if([action isEqual:@"inputFocus"] && expanded){
        panel.editingInput=[val boolValue];
        if(panel.editingInput){[panel makeKeyWindow];[panel makeFirstResponder:web];}
        else if(panel.isKeyWindow)[panel resignKeyWindow];
        return;
    }
    if([action isEqual:@"pulse"]){
        NSInteger width=[val isKindOfClass:NSNumber.class]?[val integerValue]:0;
        if(!width || (!expanded && !showingMedia && !showingAudio && (width==284 || width==344))){
            pulseWidth=width;[self layout];
        }
        return;
    }
    if([action isEqual:@"mediaSize"]){
        if(!expanded && !showingAudio){showingMedia=[val boolValue];[self layout];}
        return;
    }
    if([action isEqual:@"mediaAccess"] && showingMedia){
#if !APP_STORE
        NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
        if(![d boolForKey:@"allowMedia"]){
            [d setBool:YES forKey:@"allowMedia"];
        }
#endif
        lastQuery=0;[self send:@""];return;
    }
    if([action isEqual:@"mediaCommand"]){[self mediaCommand:val];return;}
    if([action isEqual:@"wide"]){
        if(![val boolValue])caseBanner=NO;
        showingMedia=NO;mediaEpoch++;hoverStart=0;
        if(!expanded){showingAudio=[val boolValue] && (headset!=nil || fallbackName.length || caseBanner);[self layout];AdaCommand("wake",showingAudio?"1":"0");}
        return;
    }
    if([action isEqual:@"caseWatch"] && expanded && startedAudio){
#if !APP_STORE
        NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
        BOOL active=[d boolForKey:@"nearbyCase"];
        if(!active && !permit(@"Yakındaki kutular taransın mı?",@"Ada çalışırken yakındaki Bluetooth yayınları sürekli dinlenir. Uyumlu kutuların yaklaşık pili gösterilir. Başkasının kutusu da görünebilir. Kimlik ve yayınlar kaydedilmez. Tarama güç tüketimini artırabilir. Kulaklık bölümünden kapatabilirsin."))return;
        [d setBool:!active forKey:@"nearbyCase"];[self syncCaseWatch];
#endif
        return;
    }
    if([action isEqual:@"refreshAudio"] && expanded){
        if(![NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"]){
            if(CBManager.authorization==CBManagerAuthorizationNotDetermined && !permit(@"Bluetooth bağlantısı izlensin mi?",@"Kulaklık bağlantısı ve pil seviyeleri için eşleşmiş cihazlar okunur. Gizlilik bölümünden kapatabilirsin."))return;
            [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"allowHeadset"];
        }
        if(CBManager.authorization==CBManagerAuthorizationDenied || CBManager.authorization==CBManagerAuthorizationRestricted){
            [self hint:@"Sistem Ayarları → Gizlilik ve Güvenlik → Bluetooth bölümünden Ada’yı aç."];return;
        }
        BOOL wasStarted=startedAudio;[self startAudio];[self scanHeadsets];batteryAttempts=0;if(wasStarted)[self readBattery];[self audioEvent:NO];return;}
    if([action isEqual:@"toggle"]){[self toggle];return;}
    if([action isEqual:@"bell"]){NSBeep();[self send:@"Süre doldu"];return;}
    NSUserDefaults *settings=NSUserDefaults.standardUserDefaults;
    if([action isEqual:@"note"] && !vaultLocked && [val isKindOfClass:NSString.class] && [val length]<=50000){
        note=val;noteTime=NSDate.date.timeIntervalSince1970;[settings setDouble:noteTime forKey:@"noteTime"];
        [noteTimer invalidate];
        noteDirty=!memoryNote;
        if(noteDirty)noteTimer=[NSTimer scheduledTimerWithTimeInterval:0.35 repeats:NO block:^(NSTimer *t){[self flushNote];}];
        return;
    }
    if(!expanded) return;
    if([action isEqual:@"quit"]){[NSApp terminate:nil];return;}
    if(vaultLocked){
        if([action isEqual:@"unlock"]){[self restorePrivateData:YES];[self expirePrivateData];[self syncCapture];if(vaultLocked){items=[NSMutableArray array];note=@"";}
            [self send:vaultLocked?@"Arşiv açılamadı":@"Arşiv açıldı"];if(!vaultLocked)[self toggle];}
        return;
    }
    if([action isEqual:@"memoryNote"]){
        if(!memoryNote && !permit(@"Not yalnızca bellekte tutulsun mu?",@"Şifreli not dosyası silinir. Not çıkışta kaybolur."))return;
        if(!memoryNote && !removeArchive(notePath)){[self send:@"Not dosyası silinemedi"];return;}
        [noteTimer invalidate];noteDirty=NO;memoryNote=!memoryNote;
        if(![self persistNote]){memoryNote=YES;[self send:@"Şifreli not kaydedilemedi"];return;}
        [settings setBool:memoryNote forKey:@"memoryNote"];
    }
    if([action isEqual:@"expire"]){
        if(!expire && !permit(@"30 dakika sonra temizlensin mi?",@"Eski notlar ve sabitler dahil 30 dakikadan eski geçmiş hemen silinir. Ada kapalıysa süre kontrolü sonraki açılışta yapılır."))return;
        expire=!expire;[settings setBool:expire forKey:@"expire"];[self expirePrivateData];
    }
    if([action isEqual:@"pause"]){
        [self closeWheel];
        if(paused && ![settings boolForKey:@"clipboardOptIn"]){
            if(!permit(@"Pano etkinleştirilsin mi?",@"Ada yeni kopyaları okur. İşaretlenmeyen parolalar kaydedilebilir. Aktif anahtarını kapatarak durdurabilirsin."))return;
            [settings setBool:YES forKey:@"clipboardOptIn"];
        }
        paused=!paused;clipIssue=nil;[self syncCapture];}
    if([action isEqual:@"save"]){
        if(save && !permit(@"Arşiv silinsin mi?",@"Geçmiş bellekte kalır ve çıkışta silinir."))return;
        if(save){archiveVersion++;[archiveQueue cancelAllOperations];[archiveQueue waitUntilAllOperationsAreFinished];}
        if(save && !removeArchive(path)){[self send:@"Arşiv silinemedi"];return;}
        save=!save;
    }
    if([action isEqual:@"clear"]) [items removeAllObjects];
    if([action isEqual:@"limit"]){
        NSInteger n=MAX(5,MIN(50,[val integerValue]));
        NSArray *free=[items filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"pin == NO"]];
        if((NSInteger)items.count-(NSInteger)free.count>n){[self send:@"Sabitleri azalt"];return;}
        for(id obj in free.reverseObjectEnumerator) {if(items.count<=n)break; [items removeObject:obj];}
        limit=n;
    }
    for(NSDictionary *entry in [items copy]){
        if(![entry[@"id"] isEqual:val])continue;
        if([action isEqual:@"pin"]){
            NSMutableDictionary *updated=[entry mutableCopy];updated[@"pin"]=@(![entry[@"pin"] boolValue]);
            items[[items indexOfObject:entry]]=updated;
        }
        if([action isEqual:@"remove"]) [items removeObject:entry];
        if([action isEqual:@"copy"] && !paused){
            BOOL ok=[self restoreClip:entry];
            if(ok)[self toggle];
            [self send:ok?@"Kopyalandı":@"Kopyalanamadı"]; return;
        }
        break;
    }
    [self commit:@""];
}
@end
int main(void){
    @autoreleasepool {
        NSApplication *app=NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) Ada *delegate=[Ada new]; app.delegate=delegate;
        [app run]; (void)delegate;
    }
    return 0;
}
