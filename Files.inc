- (void)updateShelf {
    NSMutableArray *labels=[NSMutableArray array];
    for(NSURL *u in shelf)[labels addObject:(u.fileURL?u.lastPathComponent:u.absoluteString)?:@"Dosya"];
    [self emit:@"shelf" data:labels];
}
- (void)showModule:(NSString *)name {
    if(!expanded)[self toggle];
    [self emit:@"page" data:name];
}
- (void)receiveFiles:(NSArray *)urls share:(BOOL)air {
    NSMutableOrderedSet *incoming=[NSMutableOrderedSet orderedSet];
    for(NSURL *url in urls){
        if(!url.fileURL&&![@[@"http",@"https"] containsObject:url.scheme.lowercaseString])continue;
        [incoming addObject:url];
        if(![shelf containsObject:url])[shelf insertObject:url atIndex:0];
    }
    AdaCommand("haptic","");[self showModule:@"shelf"];[self updateShelf];
    if(!incoming.count){[self hint:@"Dosya veya bağlantı alınamadı"];return;}
    if(air){
        NSArray *batch=incoming.array;
        dispatch_async(dispatch_get_main_queue(),^{[self shareAirDrop:batch];});
    }else [self emit:@"airStatus" data:@"Rafa eklendi"];
}
// The NSPanel and its root view both handle the same AppKit drag session.
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender{return [surface draggingEntered:sender];}
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)sender{return [surface draggingUpdated:sender];}
- (void)draggingExited:(id<NSDraggingInfo>)sender{[surface draggingExited:sender];}
- (BOOL)prepareForDragOperation:(id<NSDraggingInfo>)sender{return [surface prepareForDragOperation:sender];}
- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender{return [surface performDragOperation:sender];}
- (void)draggingEnded:(id<NSDraggingInfo>)sender{[surface draggingEnded:sender];}
- (void)chooseFiles {
    if(choosingFiles || dropActive || NSApp.modalWindow)return;
    choosingFiles=YES;
    NSOpenPanel *picker=NSOpenPanel.openPanel;
    picker.canChooseFiles=YES;picker.canChooseDirectories=YES;
    picker.allowsMultipleSelection=YES;picker.prompt=@"Rafa ekle";
    picker.message=@"Dosya veya klasör seç. AirDrop için raftaki paylaşım düğmesini kullan.";
    AdaCommand("dropHold","1");
    [NSApp activateIgnoringOtherApps:YES];
    [picker beginWithCompletionHandler:^(NSModalResponse result){
        self->choosingFiles=NO;
        AdaCommand("dropHold","0");
        if(result==NSModalResponseOK)[self receiveFiles:picker.URLs share:NO];
    }];
}
- (void)beginDrop {
    if(dropActive || choosingFiles || NSApp.modalWindow)return;
    NSScreen *screen=panel.screen?:NSScreen.screens.firstObject;
    NSRect bounds=screen.frame;
    CGFloat x=MIN(MAX(NSMinX(bounds),NSMidX(panel.frame)-342),NSMaxX(bounds)-684);
    CGFloat y=MAX(NSMinY(bounds),NSMaxY(panel.frame)-424);
    // Finish placing the real window before Finder negotiates an operation.
    // Keep both the window number and frame stable until delivery.
    dropActive=YES;releaseAt=0;surface.armed=YES;
    surface.accepted=NO;surface.air=NO;surface.trackingDrop=NO;
    surface.needsDisplay=YES;
    [receiver setFrame:NSMakeRect(round(x),round(y),684,424) display:NO];
    AdaCommand("dropHold","1");
    [receiver orderFrontRegardless];
    [receiver displayIfNeeded];
}
- (void)finishDrop {
    if(!dropActive)return;
    dropActive=NO;surface.armed=NO;surface.trackingDrop=NO;releaseAt=0;
    lastDrag=[NSPasteboard pasteboardWithName:NSPasteboardNameDrag].changeCount;
    [receiver orderOut:nil];
    AdaCommand("dropHold","0");
}
- (void)dragTick {
    if(!ready||choosingFiles||capturing||draggingOut)return;
    NSPoint pt=NSEvent.mouseLocation;
    NSScreen *s=panel.screen?:NSScreen.screens.firstObject;
    BOOL mouse=(NSEvent.pressedMouseButtons&1)!=0;
    BOOL near=!dropActive&&!expanded&&!showingAudio&&!showingMedia&&!mouse&&NSPointInRect(pt,NSInsetRect(panel.frame,-55,-32));
    if(near!=nearby || (near && !NSEqualPoints(previousPoint,pt))){
        nearby=near;previousPoint=pt;
        [self emit:@"near" data:near?@[@(pt.x-NSMidX(panel.frame)),@(NSMidY(panel.frame)-pt.y)]:@[]];
    }
    BOOL released=wasMouseDown&&!mouse;wasMouseDown=mouse;
    BOOL zone=fabs(pt.x-NSMidX(panel.frame))<175 && pt.y>NSMaxY(panel.frame)-55 && pt.y<=NSMaxY(panel.frame)+90 && pt.y<=NSMaxY(s.frame);
    BOOL inside=zone || NSPointInRect(pt,panel.frame);
    if(dropActive){
        inside=inside || NSPointInRect(pt,NSInsetRect(receiver.frame,-12,-12));
        // AppKit may deliver performDragOperation after the mouse button goes up.
        if(!mouse){
            double now=NSProcessInfo.processInfo.systemUptime;
            if(!releaseAt)releaseAt=now;
            if(now-releaseAt>.5)[self finishDrop];
        }else if(!inside){
            [self finishDrop];lastDrag=-1;
        }else releaseAt=0;
        return;
    }
    if(!mouse || !inside){
        if(released)lastDrag=[NSPasteboard pasteboardWithName:NSPasteboardNameDrag].changeCount;
        return;
    }
    NSPasteboard *pb=[NSPasteboard pasteboardWithName:NSPasteboardNameDrag];
    if(pb.changeCount!=lastDrag && [DropSurface accepts:pb])[self beginDrop];
}
- (void)placeHandles:(NSArray *)rects {
    for(NSView *view in handles)[view removeFromSuperview];
    [handles removeAllObjects];
    if(!expanded || dropActive)return;
    for(NSDictionary *r in rects){
        NSInteger i=[r[@"index"] integerValue];
        NSURL *url=i==-1?shotURL:(i>=0 && i<shelf.count?shelf[i]:nil);
        if(!url)continue;
        CGFloat h=[r[@"h"] doubleValue];
        FileHandleView *v=[[FileHandleView alloc]initWithFrame:NSMakeRect([r[@"x"] doubleValue],424-[r[@"y"] doubleValue]-h,[r[@"w"] doubleValue],h)];
        v.url=url;v.toolTip=@"Başka bir uygulamaya sürükle";
        [handles addObject:v];[panel.contentView addSubview:v positioned:NSWindowAbove relativeTo:nil];
    }
}
- (void)airdrop:(NSInteger)i {
    NSURL *u=i==-1?shotURL:(i>=0 && i<shelf.count?shelf[i]:nil);
    if(!u)return;
    [self shareAirDrop:@[u]];
}
- (void)shareAirDrop:(NSArray *)batch {
    if(!batch.count || airService){[self hint:airService?@"AirDrop zaten açık":@"Raf boş"];return;}
    for(NSURL *url in batch)if(url.isFileURL && ![NSFileManager.defaultManager fileExistsAtPath:url.path]){
        [self hint:@"Dosya bulunamadı. Rafı kontrol et."];return;
    }
    NSSharingService *service=[NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
    if(![service canPerformWithItems:batch]){
        [self emit:@"airStatus" data:@"AirDrop kullanılamıyor"];
        [self hint:@"AirDrop veya bu dosya türü desteklenmiyor"];return;
    }
    // The system chooser always requires an explicit recipient selection.
    airService=service;airService.delegate=self;
    [self emit:@"airStatus" data:@"Alıcı seç"];
    [NSApp activateIgnoringOtherApps:YES];
    [service performWithItems:batch];
}
- (void)sharingService:(NSSharingService *)service didShareItems:(NSArray *)shared {
    if(airService!=service)return;
    airService=nil;[self emit:@"airStatus" data:@"AirDrop’a aktarıldı"];
}
- (void)sharingService:(NSSharingService *)service didFailToShareItems:(NSArray *)shared error:(NSError *)error {
    if(airService!=service)return;
    airService=nil;
    NSString *status=error.code==NSUserCancelledError?@"İptal edildi":@"Paylaşım tamamlanamadı";
    [self emit:@"airStatus" data:status];[self hint:status];
}
- (void)prepareCapture {
    tempDir=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:tempDir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil];
    shotURL=[tempDir URLByAppendingPathComponent:@"Ada.png"];
}
- (void)applicationWillTerminate:(NSNotification *)note {
    [noteTimer invalidate];[self flushNote];[archiveQueue waitUntilAllOperationsAreFinished];
    if(tempDir)[NSFileManager.defaultManager removeItemAtURL:tempDir error:nil];
}
- (void)showShot:(NSData *)data {
    NSBitmapImageRep *image=[NSBitmapImageRep imageRepWithData:data];
    NSData *png=[image representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    if(!png.length||![png writeToURL:shotURL atomically:YES]){[self hint:@"Görüntü açılamadı"];return;}
    [self showModule:@"capture"];
    [self emit:@"shot" data:[png base64EncodedStringWithOptions:0]];
}
- (void)takeShot {
    if(capturing)return;
#if APP_STORE
    NSOpenPanel *chooser=[NSOpenPanel openPanel];chooser.allowedFileTypes=@[@"png",@"jpg",@"jpeg",@"heic",@"tiff"];
    if([chooser runModal]==NSModalResponseOK){
        NSData *input=[NSData dataWithContentsOfURL:chooser.URL];
        if(quickOCR)[self readTextFrom:input];else [self showShot:input];
    }
    quickOCR=NO;
#else
    if(!CGPreflightScreenCaptureAccess()){
        if(!permit(@"Ekran görüntüsü için izin",@"Yalnızca seçeceğin alan bir kez yakalanır. OCR metni Mac’te tanır. Görüntü geçici klasörde tutulur. Video kaydedilmez.") || !CGRequestScreenCaptureAccess()){
            quickOCR=NO;[self hint:@"Ekran Kaydı izni gerekiyor"];return;
        }
    }
    capturing=YES;
    if(expanded)[self toggle];
    [panel orderOut:nil];
    NSURL *url=[tempDir URLByAppendingPathComponent:@"Selection.png"];
    [NSFileManager.defaultManager removeItemAtURL:url error:nil];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSTask *task=[NSTask new];
        task.executableURL=[NSURL fileURLWithPath:@"/usr/sbin/screencapture"];
        task.arguments=@[@"-i",@"-x",@"-t",@"png",url.path];
        if([task launchAndReturnError:nil])[task waitUntilExit];
        NSData *data=[NSData dataWithContentsOfURL:url];
        [NSFileManager.defaultManager removeItemAtURL:url error:nil];
        dispatch_async(dispatch_get_main_queue(),^{
            BOOL instant=self->quickOCR;self->quickOCR=NO;
            self->capturing=NO;[self->panel orderFrontRegardless];
            if(instant && data.length){[self readTextFrom:data];AdaCommand("sync","");return;}
            if(data.length)[self showShot:data];else {[self send:@"Çekim iptal"];AdaCommand("sync","");}
        });
    });
#endif
}
- (void)readText {
    NSData *data=[NSData dataWithContentsOfURL:shotURL];
    [self readTextFrom:data];
}
- (void)readTextFrom:(NSData *)data {
    if(!data.length)return;
    [self hint:@"Metin okunuyor…"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        VNRecognizeTextRequest *request=[VNRecognizeTextRequest new];
        request.recognitionLevel=VNRequestTextRecognitionLevelAccurate;
        if(@available(macOS 13.0,*))request.automaticallyDetectsLanguage=YES;
        VNImageRequestHandler *handler=[[VNImageRequestHandler alloc]initWithData:data options:@{}];
        [handler performRequests:@[request] error:nil];
        NSMutableArray *lines=[NSMutableArray array];
        for(VNRecognizedTextObservation *o in request.results){
            NSString *line=[o topCandidates:1].firstObject.string;if(line.length)[lines addObject:line];
        }
        dispatch_async(dispatch_get_main_queue(),^{
            if(lines.count){
                NSPasteboard *pb=NSPasteboard.generalPasteboard;[pb clearContents];
                [pb setString:[lines componentsJoinedByString:@"\n"] forType:NSPasteboardTypeString];
                [self hint:@"Metin kopyalandı"];
            }else [self hint:@"Okunabilir metin yok"];
        });
    });
}
