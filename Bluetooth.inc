// Device events stay on the main queue. Only the selected device's battery fields reach WebKit.
- (void)audioEvent:(BOOL)connected {
    if(!ready) return;
    BOOL watching=NO,offline=NO;
#if !APP_STORE
    watching=caseScan!=nil;offline=scanUnavailable;
#endif
    NSDictionary *info=@{@"nearby":@(watching),@"offline":@(offline),@"name":headset.name ?: fallbackName ?: (headset?@"Kulaklık":@""),
                         @"levels":battery ?: @{},@"stale":@(lastBattery && -lastBattery.timeIntervalSinceNow>50),@"connected":@(connected),@"loading":@(reading)};
    NSData *json=[NSJSONSerialization dataWithJSONObject:info options:0 error:nil];
    [web evaluateJavaScript:[NSString stringWithFormat:@"audioUpdate(%@)",[[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding]] completionHandler:nil];
}
static NSString *addressKey(NSString *value) {
    if(![value isKindOfClass:NSString.class])return @"";
    return [[value.lowercaseString componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"-: "]] componentsJoinedByString:@""];
}
#if !APP_STORE
// Only query numeric battery properties actually supplied by this OS/device.
// Unsupported attributes and 0xFF (no reading) are not percentages.
static NSNumber *batteryNumber(id device,NSArray<NSString *> *keys) {
    for(NSString *key in keys){
        if(![device respondsToSelector:NSSelectorFromString(key)])continue;
        @try {
            id value=[device valueForKey:key];
            if([value isKindOfClass:NSNumber.class] && [value doubleValue]>=0 && [value doubleValue]<=100)
                return @([value integerValue]);
        } @catch(NSException *exception) { continue; }
    }
    return nil;
}
static NSDictionary *deviceLevels(IOBluetoothDevice *device) {
    if(!device || !device.isConnected)return @{};
    NSMutableDictionary *values=[NSMutableDictionary dictionary];
    for(NSString *part in @[@"Left",@"Right",@"Case",@"Combined",@"Single"]){
        NSNumber *percent=batteryNumber(device,@[[@"batteryPercent" stringByAppendingString:part],
                                                  [@"batteryLevel" stringByAppendingString:part]]);
        // Several drivers report zero for every unused channel. Only accept
        // explicit zero readings from the structured system report.
        if(percent.integerValue>0)values[[@"battery" stringByAppendingString:part]]=percent;
    }
    if(!values[@"batteryCombined"] && !values[@"batterySingle"]){
        NSNumber *level=batteryNumber(device,@[@"batteryPercent",@"headsetBatteryPercent"]);
        if(level.integerValue>0)values[@"batteryMain"]=level;
    }
    return values;
}
static NSDictionary *batteryFields(NSData *data,NSString *name,NSString *address) {
    id report=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if(![report isKindOfClass:NSDictionary.class] || ![report[@"SPBluetoothDataType"] isKindOfClass:NSArray.class])return @{};
    NSDictionary *byName=nil;
    NSUInteger matches=0;
    for(NSDictionary *section in report[@"SPBluetoothDataType"]){
        if(![section isKindOfClass:NSDictionary.class])continue;
        id rows=section[@"device_connected"];
        if([rows isKindOfClass:NSDictionary.class])rows=@[rows];
        if(![rows isKindOfClass:NSArray.class])continue;
        for(NSDictionary *row in rows){
            if(![row isKindOfClass:NSDictionary.class])continue;
            for(NSString *label in row){
                NSDictionary *device=row[label];
                if(![device isKindOfClass:NSDictionary.class])continue;
                NSString *key=addressKey(device[@"device_address"]);
                BOOL exact=key.length && address.length && [key isEqual:address];
                BOOL sameName=name.length && [label caseInsensitiveCompare:name]==NSOrderedSame;
                if(!exact && (!sameName || (key.length && address.length)))continue;
                NSMutableDictionary *levels=[NSMutableDictionary dictionary];
                for(NSString *field in device){
                    NSString *lower=field.lowercaseString;
                    if(![lower containsString:@"battery"])continue;
                    NSString *part=nil;
                    for(NSString *tag in @[@"left",@"right",@"case",@"single",@"combined",@"main",@"aggregate"]){
                        if([lower containsString:tag]){part=tag;break;}
                    }
                    if(!part && ([lower hasSuffix:@"level"] || [lower hasSuffix:@"percent"] || [lower hasSuffix:@"battery"]))part=@"main";
                    if(!part)continue;
                    NSString *raw=[[device[field] description] stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" %\t\n\u00a0"]];
                    if(!raw.length || raw.length>3 || [raw rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location!=NSNotFound || raw.integerValue>100)continue;
                    levels[[@"battery" stringByAppendingString:part.capitalizedString]]=@(raw.integerValue);
                }
                if(exact)return levels;
                matches++;byName=levels;
            }
        }
    }
    return matches==1 ? byName : @{};
}
#endif
- (void)syncCaseWatch {
#if !APP_STORE
    BOOL enabled=startedAudio && [NSUserDefaults.standardUserDefaults boolForKey:@"nearbyCase"];
    if(enabled==(caseScan!=nil))return;
    NSUInteger token=++scanEpoch;
    scanUnavailable=NO;caseBanner=NO;
    if(!enabled){[caseScan stop];caseScan=nil;}
    else {
        __weak Ada *weakSelf=self;
        caseScan=[[CaseScan alloc] initWithCallback:^(int level){
            Ada *owner=weakSelf;
            if(!owner || token!=owner->scanEpoch || !owner->startedAudio)return;
            if(level<0){owner->scanUnavailable=level==-3;[owner audioEvent:NO];return;}
            owner->caseBanner=YES;
            [owner->web evaluateJavaScript:[NSString stringWithFormat:@"nearbyBattery(%d)",level] completionHandler:nil];
            [owner scanHeadsets];[owner probeBattery];
        }];
    }
    [self audioEvent:NO];
#endif
}
- (void)stopBatteryWatch {
    [deviceTimer invalidate];deviceTimer=nil;
    [probeTimer invalidate];probeTimer=nil;
    startedAudio=NO;[self syncCaseWatch];
}
- (void)resetLevels {
    directSnapshot=nil;reportSnapshot=nil;lastReport=nil;
    reportTicks=0;probeGeneration++;probeBusy=NO;
    batteryAttempts=0;battery=nil;lastBattery=nil;
}
- (void)mergeLevels:(BOOL)notify {
    NSMutableDictionary *next=[NSMutableDictionary dictionary];
    if(lastReport && -lastReport.timeIntervalSinceNow<120)[next addEntriesFromDictionary:reportSnapshot];
    if(directSnapshot.count)[next addEntriesFromDictionary:directSnapshot];
    BOOL newCase=next[@"batteryCase"] && !battery[@"batteryCase"] && headset;
    BOOL changed=![next isEqual:(battery?:@{})];
    battery=next.count?next:nil;
    if(changed || notify)[self audioEvent:newCase];
}
// Keep a single lightweight device read in flight. System reports are separate.
- (void)probeBattery {
#if !APP_STORE
    if(!headset || probeBusy || !startedAudio)return;
    IOBluetoothDevice *source=headset;
    NSUInteger token=probeGeneration;
    probeBusy=YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSDictionary *values=deviceLevels(source);
        dispatch_async(dispatch_get_main_queue(),^{
            if(token!=self->probeGeneration)return;
            self->probeBusy=NO;
            if(!self->startedAudio)return;
            BOOL first=self->directSnapshot==nil;
            BOOL changed=![self->directSnapshot isEqual:values];
            self->directSnapshot=values;
            if(values.count)self->lastBattery=NSDate.date;
            if(changed || (self->lastReport && -self->lastReport.timeIntervalSinceNow>=120))[self mergeLevels:NO];
            if(first && (!values[@"batteryLeft"] || !values[@"batteryRight"] || !values[@"batteryCase"]))[self readBattery];
        });
    });
#endif
}
- (void)readBattery {
#if !APP_STORE
    if((!headset && !fallbackName.length) || reading || ![NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"])return;
    NSUInteger generation=audioGeneration;
    [self probeBattery];
    if(directSnapshot[@"batteryLeft"] && directSnapshot[@"batteryRight"] && directSnapshot[@"batteryCase"])return;
    reading=YES;
    if(!battery.count)[self audioEvent:NO];
    NSString *address=addressKey(headset.addressString),*name=headset.name ?: fallbackName;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSTask *task=[NSTask new];
        task.executableURL=[NSURL fileURLWithPath:@"/usr/sbin/system_profiler"];
        task.arguments=@[@"SPBluetoothDataType",@"-json",@"-timeout",@"8"];
        NSPipe *pipe=[NSPipe pipe];task.standardOutput=pipe;task.standardError=NSFileHandle.fileHandleWithNullDevice;
        NSMutableDictionary *levels=[NSMutableDictionary dictionary];
        if([task launchAndReturnError:nil]){
            NSData *data=[pipe.fileHandleForReading readDataToEndOfFile];
            [task waitUntilExit];
            if(data.length)[levels addEntriesFromDictionary:batteryFields(data,name,address)];
        }

        dispatch_async(dispatch_get_main_queue(),^{
            if(generation!=self->audioGeneration)return;
            self->reading=NO;
            if(levels.count){
                self->reportSnapshot=levels;self->lastReport=NSDate.date;self->lastBattery=NSDate.date;
            }
            [self mergeLevels:!self->battery.count || !levels.count];
            if(!self->battery.count && self->batteryAttempts<3){
                int delay=(int[]){2,6,15}[self->batteryAttempts++];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)delay*NSEC_PER_SEC),dispatch_get_main_queue(),^{
                    if(generation==self->audioGeneration && !self->battery.count)[self readBattery];
                });
            }
        });
    });
#endif
}
- (BOOL)isHeadset:(IOBluetoothDevice *)d {
    return [d.name.lowercaseString containsString:@"airpods"] ||
      (d.deviceClassMajor==kBluetoothDeviceClassMajorAudio &&
       (d.deviceClassMinor==kBluetoothDeviceClassMinorAudioHeadset || d.deviceClassMinor==kBluetoothDeviceClassMinorAudioHeadphones));
}
- (void)useDevice:(IOBluetoothDevice *)d {
    if(headset && [headset.addressString isEqual:d.addressString])return;
    BOOL same=d && fallbackName.length && [fallbackName isEqual:d.name];
    fallbackName=nil;
    [disconnectObserver unregister];
    disconnectObserver=nil;
    headset=d;audioGeneration++;reading=NO;[self resetLevels];
    if(d){
        disconnectObserver=[d registerForDisconnectNotification:self selector:@selector(disconnected:device:)];
        [self probeBattery];
    }
    [self audioEvent:d!=nil && !same];
}
// Some AirPods routes appear in Core Audio before IOBluetooth reports a device.
static NSString *activeAirPods(void) {
    AudioObjectPropertyAddress prop={kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    AudioDeviceID device=0;UInt32 length=sizeof(device);
    if(AudioObjectGetPropertyData(kAudioObjectSystemObject,&prop,0,NULL,&length,&device)!=noErr||!device)return nil;
    UInt32 transport=0;length=sizeof(transport);prop.mSelector=kAudioDevicePropertyTransportType;
    if(AudioObjectGetPropertyData(device,&prop,0,NULL,&length,&transport)!=noErr ||
       (transport!=kAudioDeviceTransportTypeBluetooth && transport!=kAudioDeviceTransportTypeBluetoothLE))return nil;
    CFStringRef raw=NULL;length=sizeof(raw);prop.mSelector=kAudioObjectPropertyName;
    if(AudioObjectGetPropertyData(device,&prop,0,NULL,&length,&raw)!=noErr||!raw)return nil;
    NSString *label=CFBridgingRelease(raw);
    return [label.lowercaseString containsString:@"airpods"]?label:nil;
}
- (void)scanHeadsets {
    if(![NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"] || headset.isConnected)return;
    IOBluetoothDevice *candidate=nil;
    for(IOBluetoothDevice *d in IOBluetoothDevice.pairedDevices){
        if(d.isConnected && [self isHeadset:d]){
            candidate=d;
            if([d.name.lowercaseString containsString:@"airpods"])break;
        }
    }
    if(candidate){[self useDevice:candidate];return;}
    NSString *active=activeAirPods();
    if(active.length){
        if([fallbackName isEqual:active])return;
        [disconnectObserver unregister];disconnectObserver=nil;
        headset=nil;fallbackName=active;audioGeneration++;reading=NO;[self resetLevels];
        [self readBattery];[self audioEvent:YES];
    } else if(headset || fallbackName)[self useDevice:nil];
}
- (void)connected:(IOBluetoothUserNotification *)notification device:(IOBluetoothDevice *)device {
    dispatch_async(dispatch_get_main_queue(),^{
        if([NSUserDefaults.standardUserDefaults boolForKey:@"allowHeadset"] && device.isConnected && [self isHeadset:device])[self useDevice:device];
    });
}
- (void)disconnected:(IOBluetoothUserNotification *)notification device:(IOBluetoothDevice *)device {
    dispatch_async(dispatch_get_main_queue(),^{
        if(notification==self->disconnectObserver)[self useDevice:nil];
    });
}
- (void)startAudio {
    if(startedAudio){[self audioEvent:NO];return;}
    startedAudio=YES;[self syncCaseWatch];
    connectObserver=[IOBluetoothDevice registerForConnectNotifications:self selector:@selector(connected:device:)];
    [self scanHeadsets];
    AudioObjectPropertyAddress route={kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    static BOOL routeRegistered=NO;
    if(!routeRegistered)routeRegistered=AudioObjectAddPropertyListenerBlock(kAudioObjectSystemObject,&route,dispatch_get_main_queue(),^(UInt32 count,const AudioObjectPropertyAddress *changes){
        if(!self->startedAudio)return;
        [self scanHeadsets];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{[self scanHeadsets];});
    })==noErr;
    deviceTimer=[NSTimer scheduledTimerWithTimeInterval:12 repeats:YES block:^(NSTimer *timer){
        [self scanHeadsets];
        if((self->headset || self->fallbackName) && ++self->reportTicks>=5){self->reportTicks=0;[self readBattery];}
    }];
    deviceTimer.tolerance=1;
    [self send:@""];
#if !APP_STORE
    probeTimer=[NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *timer){[self probeBattery];}];
    probeTimer.tolerance=0.15;
#endif
}
