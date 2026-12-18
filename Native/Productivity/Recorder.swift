import SwiftUI
import ScreenCaptureKit
import AVFoundation

private final class RegionView:NSView {
    var start=CGPoint.zero,box=CGRect.zero
    override var acceptsFirstResponder:Bool {true}
    override func keyDown(with e:NSEvent){if e.keyCode==53 {NSApp.abortModal()}}
    override func mouseDown(with e:NSEvent){start=e.locationInWindow}
    override func mouseDragged(with e:NSEvent){
        let p=e.locationInWindow
        box=CGRect(x:min(p.x,start.x),y:min(p.y,start.y),width:abs(p.x-start.x),height:abs(p.y-start.y)).intersection(bounds).integral
        needsDisplay=true
    }
    override func mouseUp(with e:NSEvent){mouseDragged(with:e);NSApp.stopModal()}
    override func draw(_ dirtyRect:NSRect){
        NSColor.black.withAlphaComponent(0.36).setFill();bounds.fill()
        if !box.isEmpty {NSColor.white.withAlphaComponent(0.02).setFill();box.fill(using:.copy);NSColor.systemMint.setStroke();NSBezierPath(rect:box).stroke()}
        (L("Alan seçmek için sürükle    ·    Esc ile iptal") as NSString).draw(at:CGPoint(x:30,y:36),withAttributes:[.foregroundColor:NSColor.white,.font:NSFont.systemFont(ofSize:16,weight:.medium)])
    }
    static func select(_ screen:NSScreen)->CGRect?{
        let panel=RegionPanel(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
        panel.isOpaque=false;panel.backgroundColor = .clear;panel.level = .screenSaver
        let view=RegionView(frame:CGRect(origin:.zero,size:screen.frame.size))
        panel.contentView=view;panel.makeKeyAndOrderFront(nil);panel.makeFirstResponder(view)
        defer{panel.orderOut(nil)}
        guard NSApp.runModal(for:panel) != .abort,view.box.width>=32,view.box.height>=32 else{return nil}
        return CGRect(x:view.box.minX,y:view.bounds.height-view.box.maxY,width:view.box.width,height:view.box.height)
    }
}
private final class RegionPanel:NSPanel {override var canBecomeKey:Bool{true}}

@available(macOS 13,*)
private final class MovieSink:NSObject,SCStreamOutput,SCStreamDelegate,AVCaptureAudioDataOutputSampleBufferDelegate {
    let queue=DispatchQueue(label:"ada.record.write",qos:.userInitiated)
    let writer:AVAssetWriter
    let video:AVAssetWriterInput
    var sound:AVAssetWriterInput?,voice:AVAssetWriterInput?
    let audioControl=DispatchQueue(label:"Ada.microphone.control",qos:.userInitiated)
    var microphone:AVCaptureSession?
    var paused=false,finished=false,started=false
    var skipped=CMTime.zero
    var pauseStart=CMTime.zero
    var failed:(String)->Void={_ in}
    init(url:URL,w:Int,h:Int,audio:Bool,mic:Bool)throws{
        writer=try AVAssetWriter(outputURL:url,fileType:.mov)
        video=AVAssetWriterInput(mediaType:.video,outputSettings:[AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:w,AVVideoHeightKey:h])
        super.init()
        func add(_ input:AVAssetWriterInput)throws{
            input.expectsMediaDataInRealTime=true
            guard writer.canAdd(input) else{throw CocoaError(.featureUnsupported)}
            writer.add(input)
        }
        try add(video)
        func track(_ channels:Int)throws->AVAssetWriterInput{
            let t=AVAssetWriterInput(mediaType:.audio,outputSettings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:48000,AVNumberOfChannelsKey:channels,AVEncoderBitRateKey:128000])
            try add(t);return t
        }
        if audio {sound=try track(2)}
        if mic {
            let session=AVCaptureSession()
            guard let device=AVCaptureDevice.default(for:.audio) else{throw CocoaError(.featureUnsupported)}
            let input=try AVCaptureDeviceInput(device:device),out=AVCaptureAudioDataOutput()
            guard session.canAddInput(input) else{throw CocoaError(.featureUnsupported)}
            session.addInput(input)
            guard session.canAddOutput(out) else{throw CocoaError(.featureUnsupported)}
            session.addOutput(out);out.setSampleBufferDelegate(self,queue:queue)
            microphone=session;voice=try track(1)
        }
        guard writer.startWriting() else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
    }
    func stream(_ stream:SCStream,didStopWithError error:Error){failed(error.localizedDescription)}
    func stream(_ stream:SCStream,didOutputSampleBuffer sample:CMSampleBuffer,of type:SCStreamOutputType){
        if type == .screen {
            guard sample.imageBuffer != nil,let info=(CMSampleBufferGetSampleAttachmentsArray(sample,createIfNecessary:false) as? [[SCStreamFrameInfo:Any]])?.first,
                  let status=info[.status] as? Int,status==SCFrameStatus.complete.rawValue else{return}
            append(sample,to:video)
        }else if type == .audio {append(sample,to:sound)}
    }
    func captureOutput(_ output:AVCaptureOutput,didOutput sampleBuffer:CMSampleBuffer,from connection:AVCaptureConnection){append(sampleBuffer,to:voice)}
    func append(_ sample:CMSampleBuffer,to track:AVAssetWriterInput?){
        guard !paused,!finished,sample.isValid,let track=track else{return}
        if writer.status == .failed {failed(writer.error?.localizedDescription ?? L("Kayıt yazılamadı"));return}
        guard track.isReadyForMoreMediaData else{return}
        let pts=sample.presentationTimeStamp-skipped
        if !started {
            guard track===video else{return}
            writer.startSession(atSourceTime:pts);started=true
        }
        var buffer=sample
        if skipped != .zero {
            var count=0
            guard CMSampleBufferGetSampleTimingInfoArray(sample,entryCount:0,arrayToFill:nil,entriesNeededOut:&count)==0,count>0 else{return}
            var items=Array(repeating:CMSampleTimingInfo(),count:count)
            guard CMSampleBufferGetSampleTimingInfoArray(sample,entryCount:count,arrayToFill:&items,entriesNeededOut:nil)==0 else{return}
            for i in items.indices {items[i].presentationTimeStamp=items[i].presentationTimeStamp-skipped}
            var copy:CMSampleBuffer?
            guard CMSampleBufferCreateCopyWithNewTiming(allocator:kCFAllocatorDefault,sampleBuffer:sample,sampleTimingEntryCount:count,sampleTimingArray:&items,sampleBufferOut:&copy)==0,let copy=copy else{return}
            buffer=copy
        }
        if !track.append(buffer){failed(writer.error?.localizedDescription ?? L("Kare yazılamadı"))}
    }
    func setPaused(_ flag:Bool){
        queue.async {
            let now=CMClockGetTime(CMClockGetHostTimeClock())
            if flag {self.pauseStart=now}else{self.skipped=self.skipped+(now-self.pauseStart)}
            self.paused=flag
        }
    }
    func finish(_ done:@escaping(Bool)->Void){
        queue.async {
            self.finished=true
            if let mic=self.microphone {self.audioControl.async{mic.stopRunning()}}
            guard self.started,self.writer.status == .writing else{self.writer.cancelWriting();done(false);return}
            self.video.markAsFinished();self.voice?.markAsFinished();self.sound?.markAsFinished()
            self.writer.finishWriting{done(self.writer.status == .completed)}
        }
    }
}
@available(macOS 13,*)
private struct RecordBadge:View {
    @ObservedObject var recorder:Recorder
    var body:some View {
        HStack(spacing:12){
            Circle().fill(recorder.paused ? Color.orange:.red).frame(width:9,height:9)
            Text(recorder.clock).monospacedDigit().bold()
            Button{recorder.pause()} label:{Image(systemName:recorder.paused ? "play.fill":"pause.fill")}
                .help(recorder.paused ? L("Devam et"):L("Duraklat"))
            Button{recorder.stop()} label:{Image(systemName:"stop.fill").foregroundColor(.red)}
                .help(L("Durdur ve kaydet"))
        }.buttonStyle(.plain).frame(width:168,height:36).background(.black,in:Capsule()).preferredColorScheme(.dark)
    }
}

@available(macOS 13,*)
final class Recorder:ObservableObject {
    static let shared=Recorder()
    @Published var paused=false
    @Published var clock="00:00"
    private var stream:SCStream?,sink:MovieSink?,url:URL?
    private var hud:NSPanel?,timer:Timer?,elapsed=0
    private var anchor=CGPoint.zero,busy=false
    private var restore:()->Void={}
    private func alert(_ text:String){let a=NSAlert();a.messageText=text;a.runModal()}
    var recording:Bool{hud != nil}
    private var outline:NSPanel?,follow:Timer?
    private func border(_ rect:CGRect,window:CGWindowID?){
        let p=NSPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        p.isOpaque=false;p.backgroundColor = .clear;p.hasShadow=false;p.ignoresMouseEvents=true
        p.hidesOnDeactivate=false;p.level = .floating;p.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.stationary]
        let view=NSView(frame:CGRect(origin:.zero,size:rect.size));view.wantsLayer=true
        view.layer?.borderWidth=3;view.layer?.borderColor=NSColor.systemRed.cgColor
        view.layer?.cornerRadius=window==nil ? 0:11
        p.contentView=view;p.orderFrontRegardless();outline=p
        if let id=window {
            follow=Timer.scheduledTimer(withTimeInterval:0.08,repeats:true){[weak p] _ in
                guard let info=(CGWindowListCopyWindowInfo(.optionIncludingWindow,id) as? [[String:Any]])?.first,
                      info[kCGWindowIsOnscreen as String] as? Bool == true,
                      let raw=info[kCGWindowBounds as String] as? NSDictionary,
                      let r=CGRect(dictionaryRepresentation:raw) else{p?.orderOut(nil);return}
                let box=CGRect(x:r.minX,y:(NSScreen.screens.first?.frame.maxY ?? 0)-r.maxY,width:r.width,height:r.height)
                if p?.frame != box {p?.setFrame(box,display:true)}
                if p?.isVisible==false {p?.orderFrontRegardless()}
            }
        }
    }
    @MainActor private func countdown(_ screen:NSScreen)async{
        let p=NSPanel(contentRect:CGRect(x:screen.frame.midX-55,y:screen.frame.midY-55,width:110,height:110),styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        p.level = .statusBar;p.isOpaque=false;p.hasShadow=false;p.backgroundColor = .clear;p.ignoresMouseEvents=true
        p.hidesOnDeactivate=false
        for i in (1...3).reversed(){
            p.contentView=NSHostingView(rootView:Text(String(i)).font(.system(size:54,weight:.medium,design:.rounded)).foregroundColor(.white).frame(width:106,height:106).background(.black.opacity(0.8),in:Circle()).overlay(Circle().stroke(Color.red,lineWidth:3)))
            p.orderFrontRegardless()
            try? await Task.sleep(nanoseconds:1_000_000_000)
        }
        p.orderOut(nil)
    }
    @MainActor func begin(_ island:NSPanel,restore:@escaping()->Void)async{
        guard !busy else{return}
        busy=true;defer{if stream==nil {busy=false}}
        guard ScreenAccess.shared.authorize() else{return}
        guard let screen=island.screen ?? NSScreen.main else{return}
        self.restore=restore
        do {
            let content=try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
            let id=(screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
            guard let d=content.displays.first(where:{$0.displayID==id}) else{return}
            let windows=content.windows.filter{$0.windowLayer==0 && $0.owningApplication?.processID != getpid() && $0.frame.width>60 && $0.frame.height>50 && $0.owningApplication != nil}
            let apps=content.applications.filter{ app in
                app.processID != getpid() && !app.applicationName.isEmpty &&
                windows.contains{$0.owningApplication?.processID==app.processID && $0.frame.intersects(d.frame)}
            }.sorted{$0.applicationName<$1.applicationName}
            let appNames=apps.map{L("Uygulama · ")+$0.applicationName}
            let a=NSAlert();a.messageText=L("Ekran kaydı");a.informativeText=L("Uygulama seçersen bu ekranda yalnızca onun pencereleri görünür. Üstteki sayaçtan duraklat veya bitir. Kayıtlar Belgeler → Ada → Ekran kaydı klasörüne kaydedilir.")
            let stack=NSStackView();stack.orientation = .vertical;stack.alignment = .leading
            let mode=NSPopUpButton();mode.addItems(withTitles:[L("Tam ekran"),L("Alan seç")]+appNames+windows.map{($0.owningApplication?.applicationName ?? "")+" · "+($0.title ?? L("Pencere"))})
            mode.widthAnchor.constraint(lessThanOrEqualToConstant:310).isActive=true
            let audio=NSButton(checkboxWithTitle:L("Sistem sesi"),target:nil,action:nil),mic=NSButton(checkboxWithTitle:L("Mikrofon"),target:nil,action:nil)
            for v in [mode,audio,mic]{stack.addArrangedSubview(v)}
            stack.frame=CGRect(x:0,y:0,width:320,height:96);a.accessoryView=stack
            a.addButton(withTitle:L("Kaydı başlat"));a.addButton(withTitle:L("Vazgeç"))
            NSApp.activate(ignoringOtherApps:true)
            guard a.runModal() == .alertFirstButtonReturn else{return}
            let withMic=mic.state == .on
            if withMic {
                if AVCaptureDevice.authorizationStatus(for:.audio) == .notDetermined {_ = await AVCaptureDevice.requestAccess(for:.audio)}
                guard AVCaptureDevice.authorizationStatus(for:.audio) == .authorized else{alert(L("Mikrofon erişimi kapalı."));return}
            }
            let config=SCStreamConfiguration(),filter:SCContentFilter
            let choice=mode.indexOfSelectedItem
            var size=screen.frame.size
            var frame=screen.frame,windowID:CGWindowID?
            if choice>=2+apps.count {
                let win=windows[choice-2-apps.count]
                windowID=win.windowID
                frame=CGRect(x:win.frame.minX,y:(NSScreen.screens.first?.frame.maxY ?? 0)-win.frame.maxY,width:win.frame.width,height:win.frame.height)
                filter=SCContentFilter(desktopIndependentWindow:win);size=win.frame.size
            } else if choice>=2 {
                filter=SCContentFilter(display:d,including:[apps[choice-2]],exceptingWindows:[])
            } else {
                filter=SCContentFilter(display:d,excludingApplications:content.applications.filter{$0.processID==getpid()},exceptingWindows:[])
                if choice==1 {guard let rect=RegionView.select(screen) else{return};config.sourceRect=rect;size=rect.size
                    frame=CGRect(x:screen.frame.minX+rect.minX,y:screen.frame.maxY-rect.maxY,width:rect.width,height:rect.height)}
            }
            let files=FileManager.default
            let docs=try files.url(for:.documentDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            let dir=docs.appendingPathComponent("Ada/Ekran kaydı",isDirectory:true)
            try files.createDirectory(at:dir,withIntermediateDirectories:true)
            let fmt=DateFormatter();fmt.locale=Locale(identifier:"en_US_POSIX");fmt.dateFormat="yyyy-MM-dd HH.mm.ss"
            let target=dir.appendingPathComponent("Ada "+fmt.string(from:Date())+"-"+String(UUID().uuidString.prefix(4))+".mov")
            let scale=min(screen.backingScaleFactor,3840/size.width,2160/size.height)
            let w=max(2,Int(size.width*scale/2)*2),h=max(2,Int(size.height*scale/2)*2)
            config.width=w;config.height=h;config.minimumFrameInterval=CMTime(value:1,timescale:30);config.queueDepth=4
            config.capturesAudio=audio.state == .on;config.excludesCurrentProcessAudio=true
            await countdown(screen)
            let output=try MovieSink(url:target,w:w,h:h,audio:config.capturesAudio,mic:withMic)
            let capture=SCStream(filter:filter,configuration:config,delegate:output)
            output.failed={ [weak self,weak output] reason in DispatchQueue.main.async{if let self=self,self.sink===output {self.stop(reason)}}}
            self.sink=output;url=target
            try capture.addStreamOutput(output,type:.screen,sampleHandlerQueue:output.queue)
            if config.capturesAudio {try capture.addStreamOutput(output,type:.audio,sampleHandlerQueue:output.queue)}
            try await capture.startCapture()
            stream=capture; border(frame,window:windowID)
            if let mic=output.microphone {output.audioControl.async{mic.startRunning()}}
            anchor=CGPoint(x:island.frame.midX,y:screen.frame.maxY-screen.safeAreaInsets.top-5)
            island.orderOut(nil)
            let p=NSPanel(contentRect:.zero,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
            p.isOpaque=false;p.backgroundColor = .clear;p.level = .statusBar;p.hidesOnDeactivate=false;p.hasShadow=false
            p.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.stationary]
            paused=false;clock="00:00";elapsed=0
            p.contentView=NSHostingView(rootView:RecordBadge(recorder:self));hud=p;p.setFrame(CGRect(x:anchor.x-84,y:anchor.y-36,width:168,height:36),display:true);p.orderFrontRegardless()
            timer=Timer.scheduledTimer(withTimeInterval:1,repeats:true){[weak self] _ in
                guard let s=self,!s.paused else{return}
                s.elapsed+=1;s.clock=String(format:"%02d:%02d",s.elapsed/60,s.elapsed%60)
            }
        } catch {sink?.writer.cancelWriting();sink=nil;url=nil;alert(error.localizedDescription)}
    }
    func pause(){paused.toggle();sink?.setPaused(paused)}
    private var finishing=false,quitPending=false
    func deferQuit()->Bool {
        guard stream != nil || finishing else{return false}
        quitPending=true
        if !finishing {stop()}
        return true
    }
    func stop(_ reason:String?=nil){
        guard let stream=stream,let sink=sink else{return}
        follow?.invalidate();follow=nil;outline?.orderOut(nil);outline=nil
        finishing=true
        self.stream=nil;self.sink=nil;timer?.invalidate();hud?.orderOut(nil);hud=nil
        stream.stopCapture{_ in
            sink.finish{ok in DispatchQueue.main.async{
                self.busy=false;self.finishing=false
                if self.quitPending {
                    self.quitPending=false
                    if !ok {self.alert(L("Kayıt kaydedilemedi."))}
                    NSApp.reply(toApplicationShouldTerminate:true)
                    return
                }
                self.restore()
                if ok,let path=self.url {NSWorkspace.shared.activateFileViewerSelecting([path])}
                if let reason=reason {self.alert(reason)}else if !ok {self.alert(L("Kayıt kaydedilemedi."))}
                self.url=nil
            }}
        }
    }
}

@_cdecl("AdaDeferQuit")
func adaDeferQuit()->Int32 {
    if #available(macOS 13,*) {return Recorder.shared.deferQuit() ? 1:0}
    return 0
}

@_cdecl("AdaScreenAccess")
func adaScreenAccess()->Int32 { ScreenAccess.shared.authorize() ? 1:0 }
