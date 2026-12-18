static NSDictionary *mediaApps(void){
    return @{@"com.apple.Music":AL(@"Müzik"),@"com.spotify.client":@"Spotify",
        @"com.apple.QuickTimePlayerX":@"QuickTime",@"org.videolan.vlc":@"VLC",
        @"com.apple.Safari":@"Safari",@"com.google.Chrome":@"Chrome",
        @"com.apple.TV":@"Apple TV",@"com.colliderli.iina":@"IINA",
        @"org.mozilla.firefox":@"Firefox",@"com.microsoft.edgemac":@"Edge"};
}
static BOOL browserID(NSString *bid){
    return [@[@"com.apple.Safari",@"com.google.Chrome",@"org.mozilla.firefox",@"com.microsoft.edgemac"] containsObject:bid];
}
static BOOL directID(NSString *bid){
    return ![@[@"com.apple.TV",@"com.colliderli.iina",@"org.mozilla.firefox",@"com.microsoft.edgemac"] containsObject:bid];
}
// Query output activity only, without recording audio.
static NSSet *audibleApps(void){
    NSMutableSet *ids=[NSMutableSet set];
    if(@available(macOS 14.2,*)){
        AudioObjectPropertyAddress p={kAudioHardwarePropertyProcessObjectList,kAudioObjectPropertyScopeGlobal,0};
        UInt32 size=0;
        if(AudioObjectGetPropertyDataSize(kAudioObjectSystemObject,&p,0,NULL,&size)!=noErr || !size)return ids;
        NSMutableData *buf=[NSMutableData dataWithLength:size];
        if(AudioObjectGetPropertyData(kAudioObjectSystemObject,&p,0,NULL,&size,buf.mutableBytes)!=noErr)return ids;
        AudioObjectID *objects=buf.mutableBytes;
        for(UInt32 i=0;i<size/sizeof(AudioObjectID);i++){
            UInt32 active=0,len=sizeof(active);
            p.mSelector=kAudioProcessPropertyIsRunningOutput;
            if(AudioObjectGetPropertyData(objects[i],&p,0,NULL,&len,&active)!=noErr || !active)continue;
            p.mSelector=kAudioProcessPropertyBundleID;
            CFStringRef string=NULL;len=sizeof(string);
            if(AudioObjectGetPropertyData(objects[i],&p,0,NULL,&len,&string)!=noErr || !string)continue;
            NSString *bid=CFBridgingRelease(string);
            if([bid hasPrefix:@"com.apple.WebKit"]) [ids addObject:@"com.apple.Safari"];
            for(NSString *key in mediaApps())if([bid hasPrefix:key])[ids addObject:key];
        }
    }
    return ids;
}
#if !APP_STORE
// Check silently on hover. Only an explicit player control may request automation.
static OSStatus playerAccess(NSString *identifier,BOOL interactive) {
    NSAppleEventDescriptor *target=[NSAppleEventDescriptor descriptorWithBundleIdentifier:identifier];
    if(!target)return paramErr;
    return AEDeterminePermissionToAutomateTarget(target.aeDesc,typeWildCard,typeWildCard,interactive);
}
static NSArray *queryPlayers(NSArray *ids,NSString *command){
    if(!ids.count)return @[];
    NSTask *task=[NSTask new];
    task.executableURL=[NSURL fileURLWithPath:@"/usr/bin/osascript"];
    NSString *script=[NSBundle.mainBundle pathForResource:@"Player" ofType:@"js"];
    if(!script)return @[];
    task.arguments=[@[@"-l",@"JavaScript",script,command] arrayByAddingObjectsFromArray:ids];
    NSPipe *pipe=[NSPipe pipe];task.standardOutput=pipe;task.standardError=NSFileHandle.fileHandleWithNullDevice;
    if(![task launchAndReturnError:nil])return @[];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,12*NSEC_PER_SEC),dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        if(task.running)[task terminate];
    });
    NSData *data=[pipe.fileHandleForReading readDataToEndOfFile];[task waitUntilExit];
    id rows=data.length?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
    return [rows isKindOfClass:NSArray.class]?rows:@[];
}
#endif
- (void)pushPlayers:(NSString *)message {
    if(!ready)return;
    NSData *json=[NSJSONSerialization dataWithJSONObject:@{@"rows":players?:@[],@"message":message,@"hover":@(hoverStart>0 && !expanded && !showingAudio)} options:0 error:nil];
    if(json)[web evaluateJavaScript:[NSString stringWithFormat:@"showPlayers(%@)",[[NSString alloc]initWithData:json encoding:NSUTF8StringEncoding]] completionHandler:nil];
}
- (void)readPlayers:(NSString *)command target:(NSString *)target {
#if APP_STORE
    NSMutableArray *rows=[NSMutableArray array];
    NSSet *audible=audibleApps();
    for(NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications){
        NSString *bid=app.bundleIdentifier;
        if(bid && mediaApps()[bid] && ([audible containsObject:bid] || [bid isEqual:@"com.apple.Music"] || [bid isEqual:@"com.spotify.client"]))
            [rows addObject:@{@"id":bid,@"source":mediaApps()[bid],@"title":AL(@"Oynatıcıya geç"),@"launcher":@YES}];
    }
    players=rows;[self pushPlayers:@""];return;
#else
    if(![NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"])return;
    BOOL action=target!=nil;
    if(!action && mediaBusy)return;
    NSMutableArray *ids=[NSMutableArray array],*direct=[NSMutableArray array];
    NSString *front=NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier;
    for(NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications){
        NSString *bid=app.bundleIdentifier;
        if(!bid || !mediaApps()[bid] || [ids containsObject:bid] || (action && ![bid isEqual:target]))continue;
        if([bid isEqual:front])[ids insertObject:bid atIndex:0];else [ids addObject:bid];
        if(directID(bid))[direct addObject:bid];
    }
    if(!ids.count){players=@[];[self pushPlayers:@""];return;}
    NSUInteger epoch=mediaEpoch;
    mediaBusy++;
    dispatch_async(mediaQueue,^{
        NSSet *active=audibleApps();
        NSMutableArray *approved=[NSMutableArray array];
        NSMutableSet *pending=[NSMutableSet set];
        for(NSString *bid in direct){
            OSStatus status=playerAccess(bid,NO);
            if(action && status==errAEEventWouldRequireUserConsent)status=playerAccess(bid,YES);
            if(status==noErr)[approved addObject:bid];
            else if(status==errAEEventWouldRequireUserConsent)[pending addObject:bid];
        }
        NSArray *result=queryPlayers(approved,command);
        dispatch_async(dispatch_get_main_queue(),^{
            self->mediaBusy--;
            if(epoch!=self->mediaEpoch || self->expanded || self->showingAudio || ![NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"])return;
            NSMutableArray *list=[NSMutableArray array];
            NSString *message=@"";
            for(NSString *bid in ids){
                NSDictionary *row=nil;
                for(NSDictionary *r in result)if([r[@"id"] isEqual:bid]){row=r;break;}
                BOOL live=[active containsObject:bid];
                if(action && (!row || row[@"error"] || row[@"system"])){
                    [self pushPlayers:AL(@"Oynatıcıya erişilemedi")];return;
                }
                if(!row || row[@"error"]){
                    if(browserID(bid) && !live && ![self->lastBrowser isEqual:bid] && ![bid isEqual:front])continue;
                    if([bid isEqual:@"com.apple.QuickTimePlayerX"] && !row && !live)continue;
                    if([pending containsObject:bid])row=@{@"id":bid,@"source":mediaApps()[bid],@"title":AL(@"Kontrol için izin ver"),@"permission":@YES};
                    else row=@{@"id":bid,@"source":mediaApps()[bid],@"title":row[@"error"]?AL(@"Otomasyon iznini kontrol et"):AL(@"Sistem oynatıcısı"),@"system":@YES};
                }
                NSMutableDictionary *entry=[row mutableCopy];
                if(row[@"system"]){entry[@"playing"]=@(live);if(live && browserID(bid))self->lastBrowser=bid;}
                [list addObject:entry];
            }
            if(action){
                NSMutableArray *updated=[self->players mutableCopy];
                for(NSUInteger i=0;i<updated.count;i++)if([updated[i][@"id"] isEqual:target] && list.count)updated[i]=list.firstObject;
                self->players=updated;
            }else self->players=list;
            [self pushPlayers:message];
        });
    });
#endif
}
#if !APP_STORE
- (void)pickLyrics:(NSString *)bid {
    if(!showingMedia || ![NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"])return;
    if(lyricPlayer){
        lyricPlayer=nil;[self emit:@"lrc" data:@{}];return;
    }
    NSDictionary *song=nil;
    for(NSDictionary *r in players)if([r[@"id"] isEqual:bid])song=r;
    if(!song || ![@[@"com.apple.Music",@"com.spotify.client"] containsObject:bid])return;
    NSOpenPanel *open=[NSOpenPanel openPanel];
    open.title=AL(@"Zamanlı şarkı sözü seç");
    open.message=AL(@"Yerel .lrc dosyası seç. Sözler açıkken Ada parça adını ve süresini oynatıcıdan düzenli okur. Durdurmak için sözler düğmesine tekrar bas.");
    open.allowedFileTypes=@[@"lrc"];open.allowsMultipleSelection=NO;
    if([open runModal]!=NSModalResponseOK)return;
    NSNumber *size=nil;
    [open.URL getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
    NSString *text=size && size.unsignedIntegerValue<=262144?[NSString stringWithContentsOfURL:open.URL encoding:NSUTF8StringEncoding error:nil]:nil;
    if(!text.length || [text rangeOfString:@"\\[[0-9]+:[0-9]{2}" options:NSRegularExpressionSearch].location==NSNotFound){
        [self hint:AL(@"UTF-8 biçiminde zamanlı LRC seç (en fazla 256 KB).")];return;
    }
    lyricPlayer=[bid copy];lyricQuery=0;
    [self emit:@"lrc" data:@{@"song":song,@"text":text}];
}
- (void)syncLyrics:(double)now {
    if(!lyricPlayer || mediaBusy || now-lyricQuery<6)return;
    lyricQuery=now;
    NSString *bid=lyricPlayer;
    mediaBusy++;
    dispatch_async(mediaQueue,^{
        NSArray *rows=playerAccess(bid,NO)==noErr?queryPlayers(@[bid],@"status"):@[];
        dispatch_async(dispatch_get_main_queue(),^{
            self->mediaBusy--;
            if(![self->lyricPlayer isEqual:bid])return;
            [self emit:@"lyricTime" data:rows.firstObject?:@{}];
        });
    });
}
#endif
- (void)mediaTick {
    if(!ready || expanded || showingAudio || !panel.isVisible || NSApp.modalWindow || (NSEvent.pressedMouseButtons&1))return;
    BOOL inside=NSPointInRect(NSEvent.mouseLocation,panel.frame);
    double now=NSProcessInfo.processInfo.systemUptime;
    if(!inside){
#if !APP_STORE
        if(lyricPlayer && [NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"])[self syncLyrics:now];
#endif
        if(hoverStart && now-lastInside>.3){
            hoverStart=0;mediaEpoch++;lastBrowser=nil;players=@[];[self pushPlayers:@""];
        }
        return;
    }
    lastInside=now;
    if(!hoverStart){hoverStart=now;lastQuery=0;}
    if(now-hoverStart<.22)return;
    if(!lastQuery && ![NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"])[self pushPlayers:@""];
    if(!lastQuery || (now-lastQuery>(players.count?2.5:4) && !mediaBusy)){
        lastQuery=now;
        if(!mediaBusy)[self readPlayers:@"status" target:nil];
    }
}
- (void)mediaCommand:(NSDictionary *)value {
    if(!showingMedia || ![value isKindOfClass:NSDictionary.class])return;
    NSString *cmd=value[@"cmd"],*bid=value[@"id"];
#if APP_STORE
    if([cmd isEqual:@"toggle"] && [bid isKindOfClass:NSString.class] && mediaApps()[bid])
        [[NSRunningApplication runningApplicationsWithBundleIdentifier:bid].firstObject activateWithOptions:0];
#else
    if(![NSUserDefaults.standardUserDefaults boolForKey:@"allowMedia"])return;
    NSDictionary *keys=@{@"toggle":@16,@"next":@17,@"previous":@18};
    if(!keys[cmd])return;
    for(NSDictionary *row in players){
        if(![row[@"id"] isEqual:bid])continue;
        if([row[@"permission"] boolValue]){[self readPlayers:@"status" target:bid];return;}
        if(![row[@"system"] boolValue]){[self readPlayers:cmd target:bid];return;}
        if(!CGPreflightPostEventAccess()){
            if(permit(AL(@"Sistem medya tuşu gönderilsin mi?"),AL(@"Doğrudan desteklenmeyen oynatıcıyı kontrol etmek için Erişilebilirlik izni gerekir."))) CGRequestPostEventAccess();
            [self pushPlayers:AL(@"Erişilebilirlik izni gerekiyor")];return;
        }
        for(NSNumber *flag in @[@0xa00,@0xb00]){
            NSEvent *e=[NSEvent otherEventWithType:NSEventTypeSystemDefined location:NSZeroPoint
             modifierFlags:flag.unsignedIntegerValue timestamp:NSProcessInfo.processInfo.systemUptime
             windowNumber:0 context:nil subtype:8 data1:([keys[cmd] integerValue]<<16)|flag.integerValue data2:-1];
            if(e.CGEvent)CGEventPost(kCGHIDEventTap,e.CGEvent);
        }
        [self pushPlayers:AL(@"macOS medya tuşu gönderildi")];return;
    }
#endif
}
