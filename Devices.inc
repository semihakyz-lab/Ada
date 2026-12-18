static AudioObjectPropertyAddress audioProp(UInt32 key,UInt32 scope){
    return (AudioObjectPropertyAddress){key,scope,kAudioObjectPropertyElementMain};
}
static AudioDeviceID defaultDevice(BOOL input){
    AudioObjectPropertyAddress p=audioProp(input?kAudioHardwarePropertyDefaultInputDevice:kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal);
    AudioDeviceID dev=0;UInt32 n=sizeof(dev);
    AudioObjectGetPropertyData(kAudioObjectSystemObject,&p,0,NULL,&n,&dev);
    return dev;
}
static BOOL volumeProperty(AudioDeviceID d,BOOL input,AudioObjectPropertyAddress *p){
    UInt32 scope=input?kAudioDevicePropertyScopeInput:kAudioDevicePropertyScopeOutput;
    for(NSNumber *key in @[@(kAudioHardwareServiceDeviceProperty_VirtualMainVolume),@(kAudioDevicePropertyVolumeScalar)]){
        *p=audioProp(key.unsignedIntValue,scope);
        Boolean yes=false;
        if(AudioObjectIsPropertySettable(d,p,&yes)==noErr && yes)return YES;
    }
    return NO;
}
- (void)listDevices {
    AudioObjectPropertyAddress p=audioProp(kAudioHardwarePropertyDevices,kAudioObjectPropertyScopeGlobal);
    UInt32 n=0;
    if(AudioObjectGetPropertyDataSize(kAudioObjectSystemObject,&p,0,NULL,&n)!=noErr)return;
    NSMutableData *data=[NSMutableData dataWithLength:n];
    if(AudioObjectGetPropertyData(kAudioObjectSystemObject,&p,0,NULL,&n,data.mutableBytes)!=noErr)return;
    AudioDeviceID *devs=data.mutableBytes;
    NSMutableArray *groups=[NSMutableArray array];
    for(int input=0;input<=1;input++){
        NSMutableArray *choices=[NSMutableArray array];
        for(int i=0;i<n/sizeof(AudioDeviceID);i++){
            AudioDeviceID dev=devs[i];UInt32 len=0;
            p=audioProp(kAudioDevicePropertyStreams,input?kAudioDevicePropertyScopeInput:kAudioDevicePropertyScopeOutput);
            if(AudioObjectGetPropertyDataSize(dev,&p,0,NULL,&len)!=noErr||!len)continue;
            CFStringRef name=NULL;len=sizeof(name);
            p=audioProp(kAudioObjectPropertyName,kAudioObjectPropertyScopeGlobal);
            if(AudioObjectGetPropertyData(dev,&p,0,NULL,&len,&name)==noErr && name)
                [choices addObject:@{@"id":@(dev),@"label":CFBridgingRelease(name)}];
        }
        AudioDeviceID d=defaultDevice(input);Float32 vol=-1;UInt32 len=sizeof(vol);
        if(volumeProperty(d,input,&p))AudioObjectGetPropertyData(d,&p,0,NULL,&len,&vol);
        [groups addObject:@{@"options":choices,@"selected":@(d),@"level":@(vol)}];
    }
    [self emit:@"devices" data:groups];
}
- (void)setDevice:(NSDictionary *)v {
    BOOL input=[v[@"input"] boolValue];
    OSStatus status=-1;
    if(v[@"id"]){
        AudioDeviceID dev=[v[@"id"] unsignedIntValue];
        AudioObjectPropertyAddress p=audioProp(input?kAudioHardwarePropertyDefaultInputDevice:kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal);
        status=AudioObjectSetPropertyData(kAudioObjectSystemObject,&p,0,NULL,sizeof(dev),&dev);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,250*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self listDevices];});
    }else{
        Float32 vol=MAX(0,MIN(1,[v[@"level"] floatValue]));
        AudioDeviceID dev=defaultDevice(input);AudioObjectPropertyAddress p;
        if(volumeProperty(dev,input,&p))status=AudioObjectSetPropertyData(dev,&p,0,NULL,sizeof(vol),&vol);
    }
    if(status)[self hint:AL(@"Aygıt bu ayarı desteklemiyor")];
}
- (void)stopCamera {
    cameraToken++;
    [cameraBox removeFromSuperview];cameraBox=nil;
    AVCaptureSession *old=camera;camera=nil;
    if(old)dispatch_async(cameraQueue,^{[old stopRunning];});
}
- (void)openCamera {
    [self stopCamera];
    NSInteger token=cameraToken;
    void (^reply)(BOOL)=^(BOOL granted){
        dispatch_async(dispatch_get_main_queue(),^{
            if(token!=self->cameraToken || !self->expanded)return;
            if(!granted){[self hint:AL(@"Kamera izni gerekli")];return;}
            AVCaptureDevice *device=[AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
            AVCaptureDeviceInput *input=device?[AVCaptureDeviceInput deviceInputWithDevice:device error:nil]:nil;
            AVCaptureSession *session=[AVCaptureSession new];
            if(!input||![session canAddInput:input]){[self hint:AL(@"Kamera kullanılamıyor")];return;}
            [session addInput:input];self->camera=session;
            NSView *box=[[NSView alloc]initWithFrame:NSMakeRect(132+NSMinX(self->web.frame),78,420,254)];
            box.wantsLayer=YES;box.layer.cornerRadius=23;box.layer.masksToBounds=YES;
            AVCaptureVideoPreviewLayer *preview=[AVCaptureVideoPreviewLayer layerWithSession:session];
            preview.videoGravity=AVLayerVideoGravityResizeAspectFill;preview.frame=box.bounds;
            if(preview.connection.isVideoMirroringSupported){preview.connection.automaticallyAdjustsVideoMirroring=NO;preview.connection.videoMirrored=YES;}
            [box.layer addSublayer:preview];self->cameraBox=box;
            [self->panel.contentView addSubview:box];
            dispatch_async(self->cameraQueue,^{[session startRunning];});
        });
    };
    AVAuthorizationStatus status=[AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo];
    if(status==AVAuthorizationStatusNotDetermined)
        [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:reply];
    else reply(status==AVAuthorizationStatusAuthorized);
}
