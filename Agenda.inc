static NSURL *conference(EKEvent *event){
    static NSDataDetector *detector;
    static dispatch_once_t once;
    dispatch_once(&once,^{detector=[NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:nil];});
    for(NSString *s in @[event.URL.absoluteString?:@"",event.location?:@"",event.notes?:@""]){
        for(NSTextCheckingResult *match in [detector matchesInString:s options:0 range:NSMakeRange(0,s.length)]){
            NSURL *u=match.URL;NSString *h=u.host.lowercaseString;
            if(![u.scheme.lowercaseString isEqual:@"https"]||!h.length||u.user||u.password||u.path.length<2)continue;
            if([h isEqual:@"meet.google.com"]||[h isEqual:@"zoom.us"]||[h hasSuffix:@".zoom.us"]||[h isEqual:@"teams.microsoft.com"]||[h isEqual:@"teams.live.com"])return u;
        }
    }
    return nil;
}
- (void)checkCalendar {
    BOOL on=[NSUserDefaults.standardUserDefaults boolForKey:@"agenda"];
    EKAuthorizationStatus status=[EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent];
    BOOL allowed=status==EKAuthorizationStatusAuthorized;
    NSString *reason=AL(@"Eksik");
    if(status==EKAuthorizationStatusDenied)reason=AL(@"Takvim izni reddedildi");
    if(status==EKAuthorizationStatusRestricted)reason=AL(@"Takvim erişimi kısıtlı");
    if(@available(macOS 14.0,*)){
        allowed=status==EKAuthorizationStatusFullAccess;
        if(status==EKAuthorizationStatusWriteOnly)reason=AL(@"Yalnızca yazma izni var");
    }
    if(!on||!allowed){
        joinURL=nil;eventStart=nil;
        [self emit:@"agenda" data:@{@"on":@NO,@"denied":@(on&&!allowed),@"reason":on?reason:@""}];return;
    }
    if(!events)events=[EKEventStore new];
    if(![events calendarsForEntityType:EKEntityTypeEvent].count){
        joinURL=nil;eventStart=nil;
        [self emit:@"agenda" data:@{@"on":@YES,@"reason":events.sources.count?AL(@"Okunabilir takvim yok"):AL(@"Takvim hesabı yok")}];return;
    }
    NSDate *now=NSDate.date;
    NSPredicate *p=[events predicateForEventsWithStartDate:now endDate:[now dateByAddingTimeInterval:86400] calendars:nil];
    EKEvent *next=nil;joinURL=nil;
    for(EKEvent *ev in [events eventsMatchingPredicate:p]){
        if(ev.allDay||ev.status==EKEventStatusCanceled||ev.startDate.timeIntervalSinceNow<0)continue;
        if(next && [next.startDate compare:ev.startDate]!=NSOrderedDescending)continue;
        NSURL *url=conference(ev);
        if(url){next=ev;joinURL=url;}
    }
    eventStart=next.startDate;
    [self emit:@"agenda" data:@{@"on":@YES,@"title":next.title?:@"",@"host":joinURL.host?:@"",@"at":@(eventStart.timeIntervalSince1970*1000)}];
}
- (void)allowCalendar:(BOOL)on {
    [NSUserDefaults.standardUserDefaults setBool:on forKey:@"agenda"];
    if(!on){events=nil;[self checkCalendar];return;}
    EKAuthorizationStatus status=[EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent];
    BOOL request=status==EKAuthorizationStatusNotDetermined;
    if(@available(macOS 14.0,*))request=request||status==EKAuthorizationStatusWriteOnly;
    if(!request){
        if(status==EKAuthorizationStatusDenied)[NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars"]];
        [self checkCalendar];return;
    }
    if(!events)events=[EKEventStore new];
    void (^reply)(BOOL,NSError *)=^(BOOL ok,NSError *error){
        dispatch_async(dispatch_get_main_queue(),^{[NSNotificationCenter.defaultCenter postNotificationName:@"AdaPermissionChanged" object:nil];[self checkCalendar];});
    };
    if(@available(macOS 14.0,*))[events requestFullAccessToEventsWithCompletion:reply];
    else [events requestAccessToEntityType:EKEntityTypeEvent completion:reply];
}
#if !APP_STORE
- (void)shortcutList {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSTask *t=[NSTask new];t.executableURL=[NSURL fileURLWithPath:@"/usr/bin/shortcuts"];t.arguments=@[@"list"];
        NSPipe *pipe=[NSPipe pipe];t.standardOutput=pipe;t.standardError=NSFileHandle.fileHandleWithNullDevice;
        NSArray *names=@[];
        if([t launchAndReturnError:nil]){
            NSData *data=[pipe.fileHandleForReading readDataToEndOfFile];[t waitUntilExit];
            NSString *text=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];
            names=[[text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"length > 0"]]?:@[];
        }
        dispatch_async(dispatch_get_main_queue(),^{
            self->shortcuts=names;[self emit:@"shortcuts" data:names];
        });
    });
}
- (void)runShortcut:(NSString *)name {
    if(![quick containsObject:name])return;
    NSURLComponents *url=[NSURLComponents componentsWithString:@"shortcuts://run-shortcut"];
    url.queryItems=@[[NSURLQueryItem queryItemWithName:@"name" value:name]];
    if(permit(AL(@"Kısayol çalıştırılsın mı?"),[name stringByAppendingString:AL(@" · Bu kısayol seçtiğin işlemlere göre internete ve dosyalara erişebilir.")])) [NSWorkspace.sharedWorkspace openURL:url.URL];
}

#else
- (void)shortcutList { [self hint:AL(@"Kısayollar doğrudan dağıtım sürümünde kullanılabilir.")]; }
- (void)runShortcut:(NSString *)name {}
#endif
