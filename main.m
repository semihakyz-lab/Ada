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

static NSBundle *AdaStrings;
static NSString *AL(NSString *key) {
    return [AdaStrings localizedStringForKey:key value:key table:nil];
}
static NSString *AdaPage(NSString *name){
    NSString *path=[AdaStrings pathForResource:name ofType:@"html"] ?: [NSBundle.mainBundle pathForResource:name ofType:@"html"];
    return [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
}
#include "Views.h"
#include "DropPanel.h"
#include "CaseScan.h"
extern double AdaShoulder(void);
extern void AdaSurface(double,double,double,double);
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
    NSString *path,*clipIssue,*fallbackName;
    BOOL lastMediaAllowed;
    NSInteger retryChange;
    int clipRetries;
    NSTimer *clipboardTimer;
    NSOperationQueue *archiveQueue;
    NSUInteger archiveVersion;
    BOOL expire,vaultLocked;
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
    NSView *cameraBox;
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
                    if(![NSFileManager.defaultManager fileExistsAtPath:file]){[self send:AL(@"Dosya bulunamadı")];return NO;}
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
    if(![prefs boolForKey:@"terms.v4.0.1"]){
        if(![NSProcessInfo.processInfo.arguments containsObject:@"--terms-4.0.1"]){
            NSURL *url=[NSBundle.mainBundle URLForResource:@"Sozlesme" withExtension:@"txt"];
            NSString *terms=url?[NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil]:nil;
            if(!terms.length){[NSApp terminate:nil];return;}
            NSString *receiptPath=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/AdaIsland/accepted-terms.txt"];
            NSString *receipt=[NSString stringWithContentsOfFile:receiptPath encoding:NSUTF8StringEncoding error:nil];
            if(![receipt isEqual:terms]){
            NSAlert *a=[NSAlert new];a.messageText=AL(@"Ada · Kullanım ve gizlilik koşulları");
            a.informativeText=AL(@"Kabul etmek isteğe bağlı izinleri açmaz.");
            NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(0,0,520,320)];
            scroll.hasVerticalScroller=YES;
            NSTextView *text=[[NSTextView alloc]initWithFrame:scroll.contentView.bounds];
            text.editable=NO;text.string=terms;text.font=[NSFont systemFontOfSize:13];
            text.verticallyResizable=YES;text.textContainer.widthTracksTextView=YES;
            scroll.documentView=text;a.accessoryView=scroll;
            [a addButtonWithTitle:AL(@"Çık")];[a addButtonWithTitle:AL(@"Kabul et ve devam et")];
            [NSApp activateIgnoringOtherApps:YES];
            if([a runModal]!=NSAlertSecondButtonReturn){[NSApp terminate:nil];return;}
            }
        }
        [prefs setBool:YES forKey:@"terms.v4.0.1"];
    }
    limit=MAX(5,MIN(50,[prefs integerForKey:@"limit"] ?: 10));
    save=[prefs boolForKey:@"save"];
    paused=![prefs boolForKey:@"clipboardOptIn"] || [prefs boolForKey:@"paused"];
    NSString *folder=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"AdaIsland"];
    [NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil];
    path=[folder stringByAppendingPathComponent:@"history.aes"];
    expire=[prefs boolForKey:@"expire"];
    items=[NSMutableArray array];
    [self restorePrivateData:NO];
    if(vaultLocked){items=[NSMutableArray array];}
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
    [panel.contentView addSubview:blur];[panel.contentView addSubview:web];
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
    [web loadHTMLString:AdaPage(@"Ada") baseURL:nil];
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
    [view loadHTMLString:AdaPage(@"Ada") baseURL:nil];
}
- (void)layout {
    NSString *shape=[NSUserDefaults.standardUserDefaults dictionaryForKey:@"style"][@"shape"]?:@"auto";
    CGFloat w=expanded?684:showingAudio?480:showingMedia?408:(pulseWidth ? pulseWidth:198),h=expanded?424:showingAudio?64:showingMedia?148:pulseWidth?54:36;
    double x=0,y=0;
    CGFloat cap=AdaPlace(w,h,showingAudio?1:0,[shape isEqual:@"auto"]?1:[shape isEqual:@"notch"]?2:0,&x,&y);
    BOOL notch=cap>0,dock=notch||[shape isEqual:@"notch"];
    panel.pinnedAtTop=dock;
    CGFloat ear=dock?AdaShoulder():0;
    NSRect pinned=NSMakeRect(x-ear,y,w+ear*2,h+cap);
    if(!NSEqualRects(panel.frame,pinned))[panel setFrame:pinned display:YES animate:NO];
    web.frame=NSMakeRect(ear,0,w,h);
    blur.hidden=YES;
    AdaSurface(w,h,ear,cap);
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
    if([event.object isEqual:@"setupAgenda"]){[self allowCalendar:YES];return;}
    if([event.object isEqual:@"setupMedia"]){if(!mediaBusy)[self readPlayers:@"status" target:nil];return;}
    if([event.object isEqual:@"setupBoard"]){
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"clipboardOptIn"];
        [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"paused"];
        paused=NO;[self syncCapture];[self send:@""];return;
    }
    if([event.object isEqual:@"syncCase"]){[self syncCaseWatch];return;}
    if([event.object isEqual:@"enableBluetooth"]){
        if([NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"] &&
           CBManager.authorization!=CBManagerAuthorizationDenied && !startedAudio)[self startAudio];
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
    NSDictionary *state=@{@"open":@(expanded),@"mediaAllowed":@([NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"]),@"audioAllowed":@([NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"] && CBManager.authorization==CBManagerAuthorizationAllowedAlways),@"clipIssue":clipIssue?:@"",@"limit":@(limit),@"count":@(paused || vaultLocked ? 0 : items.count),@"items":list,@"hot":@(boardKeyLabel.length>0),@"boardKey":boardKeyLabel?:@"",@"paused":@(paused),@"opted":@([NSUserDefaults.standardUserDefaults boolForKey:@"clipboardOptIn"]),@"save":@(save),@"locked":@(vaultLocked),@"expire":@(expire),@"store":@(APP_STORE),@"notice":notice};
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
            if(size>32*1024*1024){ [self send:AL(@"32 MB sınırı")]; return; }
            raw[type]=data;
        }
        if(!raw.count){
            if(!pb.types.count && clipRetries++<2){change=-1;return;}
            clipIssue=pb.types.count?AL(@"Bu pano biçimi okunamadı"):AL(@"Pano erişimini macOS ayarlarından kontrol et");
            if(expanded)[self send:clipIssue];
            return;
        }
        NSData *photo=raw[NSPasteboardTypePNG] ?: raw[NSPasteboardTypeTIFF];
        if(photo){kind=@"image"; image=thumbnail(photo); label=AL(@"Görsel");}
        else if(raw[NSPasteboardTypePDF]){kind=@"pdf";label=AL(@"PDF belgesi");image=thumbnail(raw[NSPasteboardTypePDF]);}
        else {
            label=[pb stringForType:NSPasteboardTypeString] ?: [pb stringForType:NSPasteboardTypeURL] ?: AL(@"Biçimli metin");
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
        if(!victim){[self send:AL(@"Havuz dolu")];return;}
        [next removeObject:victim];
    }
    [next insertObject:@{@"id":NSUUID.UUID.UUIDString,@"kind":kind,@"label":label,@"image":image,@"raw":raw,@"pin":@(pinned),@"size":@(size),@"time":@(NSDate.date.timeIntervalSince1970*1000)} atIndex:0];
    items=next; [self commit:AL(@"Kaydedildi")];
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
    if([action isEqual:@"notchMotion"] && [val isKindOfClass:NSNumber.class]){
        AdaCommand("notchMotion",[val boolValue]?"1":"0");return;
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
    if([action isEqual:@"refreshAudio"] && expanded){
        if(![NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"]){
            if(CBManager.authorization==CBManagerAuthorizationNotDetermined && !permit(AL(@"Bluetooth bağlantısı izlensin mi?"),AL(@"Kulaklık bağlantısı ve pil seviyeleri için eşleşmiş cihazlar okunur. Gizlilik bölümünden kapatabilirsin.")))return;
            [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"allowHeadset"];
        }
        if(CBManager.authorization==CBManagerAuthorizationDenied || CBManager.authorization==CBManagerAuthorizationRestricted){
            [self hint:AL(@"Sistem Ayarları → Gizlilik ve Güvenlik → Bluetooth bölümünden Ada’yı aç.")];return;
        }
        BOOL wasStarted=startedAudio;[self startAudio];[self scanHeadsets];batteryAttempts=0;if(wasStarted)[self readBattery];[self audioEvent:NO];return;}
    if([action isEqual:@"toggle"]){[self toggle];return;}
    if([action isEqual:@"bell"]){NSBeep();[self send:AL(@"Süre doldu")];return;}
    NSUserDefaults *settings=NSUserDefaults.standardUserDefaults;
    if(!expanded) return;
    if([action isEqual:@"quit"]){[NSApp terminate:nil];return;}
    if(vaultLocked){
        if([action isEqual:@"unlock"]){[self restorePrivateData:YES];[self expirePrivateData];[self syncCapture];if(vaultLocked){items=[NSMutableArray array];}
            [self send:vaultLocked?AL(@"Arşiv açılamadı"):AL(@"Arşiv açıldı")];if(!vaultLocked)[self toggle];}
        return;
    }
    if([action isEqual:@"expire"]){
        if(!expire && !permit(AL(@"30 dakika sonra temizlensin mi?"),AL(@"Sabitler dahil 30 dakikadan eski geçmiş hemen silinir. Ada kapalıysa süre kontrolü sonraki açılışta yapılır.")))return;
        expire=!expire;[settings setBool:expire forKey:@"expire"];[self expirePrivateData];
    }
    if([action isEqual:@"pause"]){
        [self closeWheel];
        if(paused && ![settings boolForKey:@"clipboardOptIn"]){
            if(!permit(AL(@"Pano etkinleştirilsin mi?"),AL(@"Ada yeni kopyaları okur. İşaretlenmeyen parolalar kaydedilebilir. Aktif anahtarını kapatarak durdurabilirsin.")))return;
            [settings setBool:YES forKey:@"clipboardOptIn"];
        }
        paused=!paused;clipIssue=nil;[self syncCapture];}
    if([action isEqual:@"save"]){
        if(save && !permit(AL(@"Arşiv silinsin mi?"),AL(@"Geçmiş bellekte kalır ve çıkışta silinir.")))return;
        if(save){archiveVersion++;[archiveQueue cancelAllOperations];[archiveQueue waitUntilAllOperationsAreFinished];}
        if(save && !removeArchive(path)){[self send:AL(@"Arşiv silinemedi")];return;}
        save=!save;
    }
    if([action isEqual:@"clear"]) [items removeAllObjects];
    if([action isEqual:@"limit"]){
        NSInteger n=MAX(5,MIN(50,[val integerValue]));
        NSArray *free=[items filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"pin == NO"]];
        if((NSInteger)items.count-(NSInteger)free.count>n){[self send:AL(@"Sabitleri azalt")];return;}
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
            [self send:ok?AL(@"Kopyalandı"):AL(@"Kopyalanamadı")]; return;
        }
        break;
    }
    [self commit:@""];
}
@end
int main(void){
    @autoreleasepool {
        NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
        NSString *tag=[prefs stringForKey:@"ada.language"] ?: @"system";
        if([tag isEqual:@"system"])tag=NSLocale.preferredLanguages.firstObject ?: @"en";
        tag=[[tag stringByReplacingOccurrencesOfString:@"_" withString:@"-"] lowercaseString];
        NSString *code=[tag componentsSeparatedByString:@"-"].firstObject;
        if([code isEqual:@"zh"] && ![tag containsString:@"hant"] && ([tag containsString:@"hans"] || ![tag hasPrefix:@"zh-tw"] && ![tag hasPrefix:@"zh-hk"] && ![tag hasPrefix:@"zh-mo"]))code=@"zh-Hans";
        if(![@[@"tr",@"en",@"zh-Hans",@"ja",@"es",@"fr",@"de",@"ko"] containsObject:code])code=@"en";
        NSString *path=[NSBundle.mainBundle pathForResource:code ofType:@"lproj"];
        AdaStrings=path?[NSBundle bundleWithPath:path]:NSBundle.mainBundle;
        NSApplication *app=NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) Ada *delegate=[Ada new]; app.delegate=delegate;
        [app run]; (void)delegate;
    }
    return 0;
}
