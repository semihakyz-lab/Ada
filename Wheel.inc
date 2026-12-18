- (void)dismissWheel:(NSNotification *)n { [self closeWheel]; }
- (void)closeWheel {
    if(!wheelTimeout)return;
    [wheelTimeout invalidate];wheelTimeout=nil;wheelSession++;
    [wheel orderOut:nil];
    if(wheelReady)[wheelWeb evaluateJavaScript:@"clearWheel()" completionHandler:nil];
}
- (void)prepareWheel {
    NSRect frame=NSMakeRect(0,0,392,446);
    wheel=[[Island alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    wheel.opaque=NO;wheel.backgroundColor=NSColor.clearColor;wheel.hasShadow=NO;
    wheel.level=panel.level+2;wheel.collectionBehavior=panel.collectionBehavior;
    wheel.hidesOnDeactivate=NO;wheel.animationBehavior=NSWindowAnimationBehaviorNone;
    wheel.editingInput=YES;wheel.movable=NO;wheel.acceptsMouseMovedEvents=YES;
    WKWebViewConfiguration *cfg=[WKWebViewConfiguration new];
    cfg.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;
    [cfg.userContentController addScriptMessageHandler:self name:@"wheel"];
    wheelWeb=[[WKWebView alloc] initWithFrame:frame configuration:cfg];
    wheelWeb.navigationDelegate=self;wheelWeb.focusRingType=NSFocusRingTypeNone;
    [wheelWeb setValue:@NO forKey:@"drawsBackground"];
    wheelWeb.underPageBackgroundColor=NSColor.clearColor;
    wheel.contentView=wheelWeb;
    [wheelWeb loadHTMLString:[NSString stringWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"Wheel" ofType:@"html"] encoding:NSUTF8StringEncoding error:nil] baseURL:nil];
}
- (void)renderWheel {
    if(!wheelReady || !wheelTimeout)return;
    NSMutableArray *rows=[NSMutableArray array];
    if(wheelPage==1 && !paused && !vaultLocked){
        [self expirePrivateData];
        if(!wheelTimeout)return;
        for(NSDictionary *e in items){
            NSString *s=e[@"label"]?:@"";
            if(s.length>84)s=[s substringWithRange:[s rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,84)]];
            [rows addObject:@{@"label":s,@"kind":e[@"kind"],@"image":e[@"image"]?:@"",@"id":e[@"id"]}];
            if(rows.count==5)break;
        }
    }
    NSMutableArray *apps=[NSMutableArray array];
    if(wheelPage==4){
        NSArray *paths=[NSUserDefaults.standardUserDefaults stringArrayForKey:@"wheelApps"];
        for(NSUInteger i=0;i<MIN(8,paths.count);i++){
            NSString *path=paths[i],*bid=[NSBundle bundleWithPath:path].bundleIdentifier;
            if(!bid)continue;
            NSImage *icon=[NSWorkspace.sharedWorkspace iconForFile:path];
            NSImage *thumb=[[NSImage alloc]initWithSize:NSMakeSize(48,48)];
            [thumb lockFocus];[icon drawInRect:NSMakeRect(0,0,48,48)];[thumb unlockFocus];
            NSData *png=[[NSBitmapImageRep imageRepWithData:thumb.TIFFRepresentation] representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            [apps addObject:@{@"id":@(i),@"name":path.lastPathComponent.stringByDeletingPathExtension,@"icon":[png base64EncodedStringWithOptions:0]?:@"",@"running":@([NSRunningApplication runningApplicationsWithBundleIdentifier:bid].count>0)}];
        }
    }
    NSDictionary *data=@{@"apps":apps,@"session":@(wheelSession),@"page":@(wheelPage),@"store":@(APP_STORE),
        @"clips":rows,@"disabled":paused?@"Kapalı":vaultLocked?@"Kilitli":@"",
        @"mode":[NSUserDefaults.standardUserDefaults stringForKey:@"glassMode"]?:@"",@"hasQuick":@(quick.count>0),@"quick":wheelPage==3&&!APP_STORE?quick?:@[]:@[]};
    NSString *json=[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:data options:0 error:nil] encoding:NSUTF8StringEncoding];
    [wheelWeb evaluateJavaScript:[NSString stringWithFormat:@"showWheel(%@)",json] completionHandler:nil];
    [wheel makeKeyAndOrderFront:nil];[wheel makeFirstResponder:wheelWeb];
}
- (void)openWheel:(NSInteger)page {
    if(capturing || NSApp.modalWindow || !ready)return;
    if(wheelTimeout && wheelPage==page){[self closeWheel];return;}
    if(!wheel)[self prepareWheel];
    NSPoint point=NSEvent.mouseLocation;
    if(!wheelTimeout){
        for(NSScreen *screen in NSScreen.screens)if(NSPointInRect(point,screen.frame)){
            NSRect r=screen.visibleFrame;
            [wheel setFrameOrigin:NSMakePoint(round(MAX(NSMinX(r),MIN(point.x-196,NSMaxX(r)-392))),
                                             round(MAX(NSMinY(r),MIN(point.y-250,NSMaxY(r)-446))))];
            break;
        }
    }
    [wheelTimeout invalidate];
    wheelPage=page;wheelSession++;
    wheelTimeout=[NSTimer scheduledTimerWithTimeInterval:25 repeats:NO block:^(NSTimer *timer){[self closeWheel];}];
    if(page==1 && !paused && !vaultLocked)[self capture];
    [self renderWheel];
}
- (void)wheelMessage:(NSDictionary *)m {
    if(![m isKindOfClass:NSDictionary.class])return;
    if([m[@"action"] isEqual:@"ready"]){wheelReady=YES;[self renderWheel];return;}
    if(!wheelTimeout || ![m[@"session"] isEqual:@(wheelSession)])return;
    NSString *action=m[@"action"],*v=m[@"value"];
    if(![v isKindOfClass:NSString.class])return;
    if([action isEqual:@"tab"] && [@[@"0",@"1",@"2",@"3",@"4"] containsObject:v]){AdaCommand("haptic","");[self openWheel:v.integerValue];return;}
    NSInteger page=wheelPage;
    [self closeWheel];
    if(![action isEqual:@"choose"])return;
    AdaCommand("haptic","");
    if(page==0 && [@[@"HEX",@"RGB",@"CMYK",@"HSL",@"SwiftUI"] containsObject:v]){
        AdaCommand("pick",v.UTF8String);
    }else if(page==1 && !paused && !vaultLocked){
        [self expirePrivateData];
        for(NSDictionary *entry in items)if([entry[@"id"] isEqual:v]){
            if([self restoreClip:entry]){[self send:@"Kopyalandı"];return;}
            break;
        }
        NSBeep();
    }else if(page==2){
        if([v isEqual:@"shot"] || [v isEqual:@"ocr"]){quickOCR=[v isEqual:@"ocr"];[self takeShot];}
        else if([@[@"coffee",@"settings",@"pair",@"undo"] containsObject:v])AdaCommand(v.UTF8String,"");
    }else if(page==3)[self runShortcut:v];
    else if(page==4){
        NSArray *paths=[NSUserDefaults.standardUserDefaults stringArrayForKey:@"wheelApps"];
        NSUInteger i=v.integerValue;
        if(i<MIN(8,paths.count) && [v isEqual:@(i).stringValue] && [[paths[i] pathExtension] isEqual:@"app"]){
            [NSWorkspace.sharedWorkspace openApplicationAtURL:[NSURL fileURLWithPath:paths[i]] configuration:NSWorkspaceOpenConfiguration.configuration completionHandler:nil];
        }
    }
}
