- (void)emit:(NSString *)name data:(id)data {
    if(!ready)return;
    NSData *json=[NSJSONSerialization dataWithJSONObject:@[name,data?:NSNull.null] options:0 error:nil];
    if(json)[web evaluateJavaScript:[NSString stringWithFormat:@"moduleEvent(...%@)",[[NSString alloc]initWithData:json encoding:NSUTF8StringEncoding]] completionHandler:nil];
}
- (void)hint:(NSString *)s{[self emit:@"hint" data:s];}
#include "Files.inc"
#include "Devices.inc"
#include "Agenda.inc"
- (void)startModules {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    shelf=[NSMutableArray array];handles=[NSMutableArray array];
    quick=[[defaults stringArrayForKey:@"quick"] mutableCopy]?:[NSMutableArray array];
    cameraQueue=dispatch_queue_create("local.ada.camera",DISPATCH_QUEUE_SERIAL);
    [self prepareCapture];
    receiver=[[NSPanel alloc]initWithContentRect:NSMakeRect(0,0,684,424)
        styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    receiver.hidesOnDeactivate=NO;receiver.releasedWhenClosed=NO;receiver.movable=NO;
    receiver.level=NSStatusWindowLevel;receiver.animationBehavior=NSWindowAnimationBehaviorNone;
    receiver.collectionBehavior=NSWindowCollectionBehaviorMoveToActiveSpace|NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorIgnoresCycle;
    receiver.hasShadow=YES;receiver.excludedFromWindowsMenu=YES;
    surface=[[AdaDropCard alloc]initWithFrame:receiver.contentView.bounds];
    receiver.contentView=surface;
    surface.wantsLayer=YES;surface.layer.cornerRadius=28;surface.layer.masksToBounds=YES;
    receiver.opaque=NO;receiver.backgroundColor=NSColor.clearColor;
    surface.destination=tempDir;
    __weak Ada *owner=self;
    __weak AdaDropCard *card=surface;
    surface.begin=^BOOL{return card.armed && !draggingOut;};
    surface.finish=^{dispatch_async(dispatch_get_main_queue(),^{[owner finishDrop];});};
    surface.highlight=^(BOOL air){
        card.accepted=card.trackingDrop;
        card.needsDisplay=YES;
    };
    surface.receive=^(NSArray *urls,BOOL air,BOOL failed){
        dispatch_async(dispatch_get_main_queue(),^{
            [owner receiveFiles:urls share:air && !failed];
            if(failed)[owner hint:AL(@"Bazı dosyalar alınamadı. Raftaki dosyaları kontrol et.")];
        });
    };
    [surface registerForDraggedTypes:DropSurface.dragTypes];
    [receiver registerForDraggedTypes:DropSurface.dragTypes];
    receiver.delegate=self;
    lastDrag=[NSPasteboard pasteboardWithName:NSPasteboardNameDrag].changeCount;
    // Catch fast Finder drags before the periodic proximity check. The monitor
    // only opens the destination. It never imports data on a mouse-up event.
    [NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDragged handler:^(NSEvent *event){
        Ada *target=owner;
        if(!target || target->dropActive)return;
        if(NSPointInRect(NSEvent.mouseLocation,NSInsetRect(target->panel.frame,-84,-64)))[target dragTick];
    }];
    NSTimer *pointerTimer=[NSTimer scheduledTimerWithTimeInterval:.09 repeats:YES block:^(NSTimer *t){
        if(self->panel.isVisible && (self->hoverStart || self->lyricPlayer || NSPointInRect(NSEvent.mouseLocation,self->panel.frame)))[self mediaTick];
        if(self->dropActive || self->wasMouseDown || NSEvent.pressedMouseButtons&1)[self dragTick];
    }];
    pointerTimer.tolerance=.012;[NSRunLoop.mainRunLoop addTimer:pointerTimer forMode:NSRunLoopCommonModes];
    for(NSString *key in @[NSApplicationDidBecomeActiveNotification,EKEventStoreChangedNotification]){
        [NSNotificationCenter.defaultCenter addObserverForName:key object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
            if([defaults boolForKey:@"agenda"])[self checkCalendar];
        }];
    }
    [NSTimer scheduledTimerWithTimeInterval:60 repeats:YES block:^(NSTimer *t){if([defaults boolForKey:@"agenda"])[self checkCalendar];}];
}
- (void)loadModules {
    [self emit:@"prefs" data:@{@"theme":[NSUserDefaults.standardUserDefaults dictionaryForKey:@"style"]?:@{},@"quick":quick,@"shotKey":shotKeyLabel?:@""}];
    [self checkCalendar];[self updateShelf];
}
- (void)module:(NSString *)name value:(id)v {
    NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
    if([name isEqual:@"join"] && joinURL && eventStart.timeIntervalSinceNow>=-60){
        NSURL *target=joinURL;
        if(permit(AL(@"Toplantı bağlantısı açılsın mı?"),[NSString stringWithFormat:@"%@ adresine tarayıcı veya toplantı uygulaması üzerinden bağlanılır. Bağlantı toplantı kimliği içerebilir.",target.host]))
            [NSWorkspace.sharedWorkspace openURL:target];
        return;
    }
    if([name isEqual:@"haptic"]){AdaCommand("haptic","");return;}
    if([name isEqual:@"focusLease"]&&[v doubleValue]<=0){AdaCommand("focusLease","0");return;}
    if(!expanded)return;
    if([name isEqual:@"instantOCR"]&&!capturing){quickOCR=YES;[self takeShot];return;}
    if([@[@"record",@"selection",@"skyWidget",@"skyToggle",@"skyAudio",@"skyPick",@"skyLevel",@"skySweep",@"weatherSettings",@"privacy",@"position",@"login",@"styleMode",@"focusLease",@"coffee",@"settings",@"hide",@"pair",@"script",@"pick",@"inspectHex",@"deskClock",@"deskWeather",@"lens"] containsObject:name]){
        AdaCommand(name.UTF8String,[[v description] UTF8String]);return;
    }
    if([name isEqual:@"style"]){[prefs setObject:v forKey:@"style"];}
    if([name isEqual:@"agenda"])[self allowCalendar:[v boolValue]];
    if([name isEqual:@"camera"]){if([v boolValue])[self openCamera];else [self stopCamera];}
    if([name isEqual:@"devices"])[self listDevices];
    if([name isEqual:@"device"])[self setDevice:v];
    if([name isEqual:@"shortcuts"])[self shortcutList];
    if([name isEqual:@"pinShortcut"]){
        if([quick containsObject:v])[quick removeObject:v];
        else if([shortcuts containsObject:v]&&quick.count<4)[quick addObject:v];
        else {[self hint:AL(@"En fazla dört kısayol")];return;}
        [prefs setObject:quick forKey:@"quick"];[self emit:@"quick" data:quick];
    }
    if([name isEqual:@"run"])[self runShortcut:v];
    if([name isEqual:@"handles"])[self placeHandles:v];
    if([name isEqual:@"chooseFiles"]){[self chooseFiles];return;}
    if([name isEqual:@"airdropAll"])[self shareAirDrop:[shelf copy]];
    if([name isEqual:@"airdrop"])[self airdrop:[v integerValue]];
    if([name isEqual:@"unshelf"]){NSUInteger i=[v unsignedIntegerValue];if(i<shelf.count)[shelf removeObjectAtIndex:i];[self updateShelf];}
    if([name isEqual:@"shoot"])[self takeShot];
    if([name isEqual:@"image"]){
        if(paused || vaultLocked){[self hint:AL(@"Pano kapalı")];return;}
        for(NSDictionary *entry in items)if([entry[@"kind"] isEqual:@"image"]){
            [self showShot:entry[@"raw"][NSPasteboardTypePNG]?:entry[@"raw"][NSPasteboardTypeTIFF]];return;
        }
        [self hint:AL(@"Pano geçmişinde görsel yok")];
    }
    if([name isEqual:@"draw"]){
        NSData *data=[[NSData alloc]initWithBase64EncodedString:v options:0];
        if(data.length)[data writeToURL:shotURL atomically:YES];
    }
    if([name isEqual:@"ocr"])[self readText];
    if([name isEqual:@"copyShot"]){
        NSData *data=[NSData dataWithContentsOfURL:shotURL];if(!data)return;
        NSPasteboard *pb=NSPasteboard.generalPasteboard;[pb clearContents];[pb setData:data forType:NSPasteboardTypePNG];[self hint:AL(@"Görsel kopyalandı")];
    }
}
