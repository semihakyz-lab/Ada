import SwiftUI
import AppKit

public typealias PanelPin = @convention(c) (UnsafeMutableRawPointer) -> Int32

private var coordinator: IslandCoordinator?

@_cdecl("AdaInstall")
public func install(_ object: UnsafeMutableRawPointer, _ pin: @escaping PanelPin) {
    let panel=Unmanaged<NSPanel>.fromOpaque(object).takeUnretainedValue()
    coordinator=IslandCoordinator(panel:panel,pin:pin)
    coordinator?.start()
}

@_cdecl("AdaCommand")
public func dispatchCommand(_ command: UnsafePointer<CChar>, _ argument: UnsafePointer<CChar>) {
    coordinator?.receive(String(cString:command),String(cString:argument))
}

@_cdecl("AdaShoulder")
public func adaShoulder()->Double {Double(NotchContour.shoulder)}

@_cdecl("AdaSurface")
public func adaSurface(_ width:Double,_ height:Double,_ ear:Double,_ cap:Double){
    coordinator?.surface(CGRect(x:ear,y:0,width:width,height:height),cap:cap)
}

@_cdecl("AdaPlace")
public func place(_ w:Double, _ h:Double, _ wide:Int32, _ shape:Int32,
                  _ x:UnsafeMutablePointer<Double>, _ y:UnsafeMutablePointer<Double>) -> Double {
    guard let settings=coordinator?.placement,let display=settings.display else{return 0}
    let style=shape==2 ? "notch" : shape==1 ? "auto" : "floating"
    if settings.shape != style {settings.shape=style}
    let result=settings.layout(on:display,size:CGSize(width:w,height:h),airPods:wide==1)
    x.pointee=result.rect.minX;y.pointee=result.rect.minY
    return result.cap

}

final class IslandCoordinator: NSObject,NSWindowDelegate,NSMenuDelegate {
    private let startupEntry=NSMenuItem(title:L("Oturum açıldığında başlat"),action:#selector(changeStartup),keyEquivalent:"")
    let placement=PositionSettings()
    let login=LoginItem(),keys=EjectKeyManager(),glass=GlassModel(),windows=WindowTilingManager(),tools=QuickTools()
    private let skyPanel=WeatherPanel()
    private var weatherVisible=false
    private let skyVisibility=WeatherVisibility()
    private let ambience=WeatherAmbience()
    private let weatherScene=DesktopWeather()
    private let panel:NSPanel
    private let contour=NotchMask()
    private let host:NSHostingView<LiquidGlassView>
    private var preferences:NSWindow?
    private var item:NSStatusItem?
    private var dropHold=false
    private var hidden=false, wake=false, expanded=false, closing=false
    private let motion=VisibilityAnimator()
    private var artworkID=""
    private var previousApp=""
    private let line=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    private let store=UserDefaults.standard
    private let pinPanel:PanelPin
    init(panel:NSPanel,pin:@escaping PanelPin) {
        self.pinPanel=pin
        self.panel=panel;host=NSHostingView(rootView:LiquidGlassView(model:glass))
        super.init()
        _=AdaLanguage.launchCode
    }
    #if !APP_STORE
    private let updater=UpdateController()
    @objc private func checkUpdates(_ sender:NSMenuItem){updater.check(sender)}
    #endif
    func start(){
        store.register(defaults:["ambient":true,"adaHaptics":true])
        panel.contentView?.wantsLayer=true
        placement.onChange={ [weak self] in self?.post("reposition");self?.visibility() }
        windows.screenProvider={ [weak self] in self?.placement.display }
        windows.anchorProvider={ [weak self] in self?.panel.frame }
        login.onChange={ [weak self] in self?.update() }
        login.configureAtLaunch()
        NotificationCenter.default.addObserver(self,selector:#selector(refreshLogin),name:NSApplication.didBecomeActiveNotification,object:nil)
        panel.contentView?.addSubview(host,positioned:.below,relativeTo:nil)
        line.hidesOnDeactivate=false;line.level=panel.level;line.animationBehavior = .none;line.ignoresMouseEvents=true
        line.collectionBehavior=panel.collectionBehavior
        let workspace=NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            workspace.addObserver(self,selector:#selector(refreshOverlay),name:event,object:nil)
        }
        NotificationCenter.default.addObserver(self,selector:#selector(refreshOverlay),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        line.backgroundColor=NSColor.systemMint.withAlphaComponent(0.65);line.isOpaque=false
        line.hasShadow=false
        keys.doubleEject={ [weak self] in
            guard let s=self else{return}
            s.hidden=false;s.wake=false;s.closing=false;s.watchEdge();s.weatherClock();s.visibility();s.post("openBoard")
        }
        keys.onToggle={ [weak self] in self?.toggle() }
        keys.onAction={ [weak self] id in self?.post("hotkey",["id":id]) }
        keys.onLabels={ [weak self] labels in self?.post("keyLabels",["board":labels[1],"shot":labels[2]]) }
        keys.start()
        windows.canSnap={ [weak self] in self?.expanded == false }
        windows.start()
        tools.onChange={ [weak self] in self?.update() }
        let status=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        status.button?.image=NSImage(systemSymbolName:"capsule.fill",accessibilityDescription:"Ada")
        let menu=NSMenu()
        for (name,action) in [(L("Ada’yı göster / gizle"),#selector(toggle)),(L("Tercihler…"),#selector(settings)),(L("Çık"),#selector(quit))] {
            let entry=NSMenuItem(title:name,action:action,keyEquivalent:"");entry.target=self;menu.addItem(entry)
        }
        startupEntry.target=self
        menu.insertItem(startupEntry,at:1)
        #if !APP_STORE
        let check=NSMenuItem(title:L("Güncellemeleri denetle…"),action:#selector(checkUpdates(_:)),keyEquivalent:"")
        check.target=self;menu.insertItem(check,at:menu.items.count-1)
        #endif
        let about=NSMenuItem(title:"ADA v2.0",action:#selector(aboutADA),keyEquivalent:"")
        about.target=self;menu.insertItem(about,at:0)
        menu.delegate=self
        status.menu=menu;item=status
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(activeApp(_:)),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        Timer.scheduledTimer(withTimeInterval:2,repeats:true){[weak self] _ in
            guard let self=self else {return}
            if self.panel.isVisible && self.store.bool(forKey:"allowContrast") { self.glass.updateContrast(for:self.panel) }
            self.refreshOverlay()
            if self.tools.desktopFX {self.refreshWeatherScene()}
            #if !APP_STORE
            self.keys.checkEject()
            #endif
            if self.hidden {self.visibility()}
        }
        weatherClock()
        store.removeObject(forKey:"currency")
        DispatchQueue.main.async{SetupGuide.open(first:true)}
        NotificationCenter.default.addObserver(forName:NSApplication.didBecomeActiveNotification,object:nil,queue:.main){_ in ScreenAccess.shared.refresh()}
    }
    private var weatherTimer:Timer?,peekTimer:Timer?,entered:Double?
    private func weatherClock(){
        weatherTimer?.invalidate();weatherTimer=nil
        guard !hidden || (tools.desktopFX && tools.fxMode == .live) || store.bool(forKey:"deskWeather") else{return}
        tools.refreshWeather()
        weatherTimer=Timer.scheduledTimer(withTimeInterval:1800,repeats:true){[weak self] _ in self?.tools.refreshWeather()}
    }
    private func watchEdge(){
        peekTimer?.invalidate();entered=nil
        guard hidden else{return}
        peekTimer=Timer.scheduledTimer(withTimeInterval:0.06,repeats:true){[weak self] _ in
            guard let s=self,s.hidden,!s.expanded,!s.wake,!s.dropHold,let screen=s.placement.display else{return}
            let base=s.placement.layout(on:screen,size:CGSize(width:198,height:36),airPods:false).rect
            let zone=CGRect(x:base.midX-48,y:base.maxY-6,width:96,height:8)
            let mouse=NSEvent.mouseLocation
            if zone.insetBy(dx:-20,dy:-12).contains(mouse) {
                s.line.setFrame(CGRect(x:base.midX-44,y:base.maxY-3,width:88,height:2),display:true)
                s.line.orderFrontRegardless()
            } else if !s.store.bool(forKey:"ambient"){s.line.orderOut(nil)}
            guard zone.contains(mouse) else{s.entered=nil;return}
            let now=ProcessInfo.processInfo.systemUptime
            if s.entered==nil {s.entered=now}
            if now-(s.entered ?? now)>=0.18 || NSEvent.pressedMouseButtons&1 != 0 {s.toggle()}
        }
    }
    @objc private func activeApp(_ n:Notification) {
        guard let app=n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let id=app.bundleIdentifier, id != Bundle.main.bundleIdentifier else {return}
        let map=["com.apple.dt.Xcode":"shelf","us.zoom.xos":"devices","com.microsoft.teams2":"devices",
                 "com.spotify.client":"sound","com.apple.Music":"sound","com.apple.Preview":"capture"]
        previousApp=map[id] ?? ""
        if store.bool(forKey:"contextTools") && !previousApp.isEmpty {
            post("context",["page":previousApp])
        }
        update()
    }
    private func post(_ action:String, _ info:[String:Any]=[:]){
        NotificationCenter.default.post(name:Notification.Name("AdaNative"),object:action,userInfo:info)
    }
    func menuWillOpen(_ menu:NSMenu){
        login.refresh()
        syncLoginMenu()
    }
    private func syncLoginMenu(){
        startupEntry.state=login.enabled ? .on : login.needsApproval ? .mixed : .off
        startupEntry.title=login.needsApproval ? L("Oturum açıldığında başlat · Onayla…") : L("Oturum açıldığında başlat")
    }
    @objc private func changeStartup(){
        login.refresh()
        login.set(!login.enabled)
        if !login.error.isEmpty {placement.section=2;settings()}
    }
    @objc private func refreshLogin(){login.refresh()}
    private func refreshWeatherScene(){
        weatherScene.island=panel
        weatherScene.amount=CGFloat(tools.intensity)
        weatherScene.overrideWind=tools.manualWind ? CGFloat(tools.direction)*3:nil
        if !tools.manualWind,tools.desktopMode == .snow,!tools.weather.isEmpty,let bearing=tools.windFrom {
            // Meteorological bearing describes the direction the wind comes from.
            weatherScene.overrideWind=CGFloat(-sin(bearing * .pi/180))*CGFloat(min(100,tools.wind))*3
        }
        weatherScene.cleaning=tools.scraper
        weatherScene.physics=tools.physics
        let show=skyVisibility.allows(tools.desktopMode == nil ? nil:placement.display){ [weak self] in self?.update() }
        weatherVisible=show
        ambience.update(mode:show && tools.ambientSound ? tools.desktopMode:nil,
                        volume:tools.ambientVolume,intensity:tools.intensity)
        weatherScene.update(on:placement.display,mode:show ? tools.desktopMode:nil,wind:tools.fxMode == .live ? tools.wind:10,density:tools.intensity<0.34 ? 0:tools.intensity<0.67 ? 1:2)
    }
    private let widgets=DeskWidgets()
    private func update(){
        let clock=store.bool(forKey:"deskClock"),sky=store.bool(forKey:"deskWeather")
        widgets.update(screen:placement.display,clock:clock,forecast:sky,tools:tools)
        refreshWeatherScene()
        syncLoginMenu()
        post("extras",["deskClock":clock,"deskWeather":sky,"login":login.enabled,"approval":login.needsApproval,"loginError":login.error,
                       "ambientSound":tools.ambientSound,"skyOn":tools.desktopFX,"skyPick":tools.fxMode.rawValue,"skyOptions":SkyMode.allCases.map{$0.rawValue},"skyLevel":tools.intensity<0.34 ? 0:tools.intensity<0.67 ? 1:2,"skyPaused":tools.desktopMode != nil && !weatherVisible,"skyPhysics":tools.physics && weatherVisible,"skyReady":tools.desktopMode != nil,
                       "glass":!glass.isBlack && !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency,
                       "mode":glass.mode.rawValue,"edge":glass.edge,"awake":tools.awake,"amber":tools.keepingAwake,"weather":tools.weather,"weatherCode":tools.weatherCode,
                       "daylight":tools.daylight,"wind":tools.wind,"weatherCity":tools.city,"weatherTime":tools.weatherTime,"context":store.bool(forKey:"contextTools") ? previousApp : "",
                       "scripts":tools.scripts.map{URL(fileURLWithPath:$0).lastPathComponent}])
    }
    @objc private func refreshOverlay() {
        if panel.isVisible {
            let attached=pinPanel(Unmanaged.passUnretained(panel).toOpaque())
            if placement.attached != attached { placement.attached=attached }
        }
        if line.isVisible { _=pinPanel(Unmanaged.passUnretained(line).toOpaque()) }
    }
    private func visibility(){
        if #available(macOS 13,*),Recorder.shared.recording {panel.orderOut(nil);return}
        if dropHold {panel.orderOut(nil);return}
        let hide = hidden && !wake && (!expanded || closing)
        if !hide {line.orderOut(nil)}
        let entering = !hide && !panel.isVisible
        motion.move(panel,visible:!hide) { [weak self] in
            guard let self=self else{return}
            #if !APP_STORE
            if !hide { self.keys.reportVisibility(self.panel.isVisible && self.panel.alphaValue>0) }
            #endif
            if !hide { self.refreshOverlay();return }
            guard self.hidden,!self.wake else{return}
            if self.closing && self.expanded {
                self.closing=false
                self.post("collapse")
            }
            self.panel.orderOut(nil)
            #if !APP_STORE
            self.keys.reportVisibility(self.panel.isVisible && self.panel.alphaValue>0)
            #endif
            if self.store.bool(forKey:"ambient"),let screen=self.placement.display {
                let base=self.placement.layout(on:screen,size:CGSize(width:198,height:36),airPods:false).rect
                self.line.setFrame(CGRect(x:base.midX-44,y:base.maxY-3,width:88,height:2),display:true)
                if !self.line.isVisible {self.line.orderFrontRegardless();self.refreshOverlay()}
            } else {self.line.orderOut(nil)}
        }
        if entering {refreshOverlay()}
    }
    @objc func toggle(){
        hidden = expanded || wake ? true : !hidden;wake=false
        closing=hidden && expanded
        watchEdge();weatherClock()
        visibility()
    }
    func surface(_ body:CGRect,cap:CGFloat){
        guard let view=panel.contentView else{return}
        let docked=body.minX>0
        if !expanded && body.width==684 {MicroSound.play("Tink")}
        expanded=body.width==684
        let shape=store.dictionary(forKey:"style")?["shape"] as? String ?? "auto"
        glass.menuOpen=expanded
        glass.notch=(placement.display?.safeAreaInsets.top ?? 0)>0 && placement.centered
        glass.dock=docked
        glass.drop=body.width==198 && shape=="drop"
        glass.radius=expanded ? 30:shape=="soft" ? 10:18
        var smallX=body.midX-99
        if docked,let display=placement.display {
            let small=placement.layout(on:display,size:CGSize(width:198,height:36),airPods:false)
            smallX=small.rect.minX-panel.frame.minX
        }
        contour.layout(view:view,body:body,cap:cap,smallX:smallX)
        host.isHidden = !docked && !expanded && body.width != 198
        host.frame=docked ? view.bounds:body
        if body.width==198 {artworkID="";glass.tint = .clear}
        update()
    }
    @objc private func aboutADA(){
        NSApp.activate(ignoringOtherApps:true)
        NSApp.orderFrontStandardAboutPanel(options:[.applicationName:"ADA",.applicationVersion:"2.0",.version:"6.0.0 · 60"])
    }
    @objc private func quit(){NSApp.terminate(nil)}
    func windowDidResignKey(_ notification:Notification){keys.cancel()}
    @objc func settings(){
        ScreenAccess.shared.refresh()
        if preferences == nil {
            let view=PreferencesView(keys:keys,glass:glass,windows:windows,tools:tools,login:login,placement:placement)
            let window=NSWindow(contentRect:NSRect(x:0,y:0,width:748,height:600),
                styleMask:[.titled,.closable,.miniaturizable,.resizable],
                backing:.buffered,defer:false)
            window.title=L("Ada · Tercihler")
            window.isReleasedWhenClosed=false
            window.contentMinSize=NSSize(width:680,height:510)
            window.toolbarStyle = .preference
            window.contentView=NSHostingView(rootView:view)
            window.delegate=self;window.center();preferences=window
        }
        login.refresh();NSApp.activate(ignoringOtherApps:true)
        if preferences?.isMiniaturized == true {preferences?.deminiaturize(nil)}
        preferences?.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification:Notification){ if notification.object as? NSWindow === preferences {preferences=nil};keys.cancel();update();visibility() }

    func receive(_ command:String,_ value:String){
        switch command {
        case "dropHold":
            dropHold=value=="1"
            visibility()
        case "recheck": refreshOverlay()
        case "notchMotion":contour.contract(value=="1")
        case "sync": visibility();update()
        case "login":login.set(value=="1")
        case "styleMode":
            if let mode=GlassMode(rawValue:value) {glass.mode=mode;update()}
        case "wake":
            let next = value == "1"
            if wake != next {
                wake = next
                if wake { closing = false }
                visibility()
            }
        case "hide":toggle()
        case "screens":placement.displays=NSScreen.screens
        case "record":
            if #available(macOS 13,*) {post("collapse");Task { @MainActor in await Recorder.shared.begin(panel){[weak self] in self?.visibility()} }}else{post("hint",["text":L("Video kaydı macOS 13 gerektirir.")])}
        case "recorderStop":if #available(macOS 13,*) {Recorder.shared.stop()}
        case "skyWidget":skyPanel.open(tools,on:placement.display){[weak self] in self?.weatherScene.sweepAll()}
        case "skyAudio":tools.ambientSound.toggle()
        case "skyToggle":tools.desktopFX.toggle()
        case "skyPick":if let kind=SkyMode(rawValue:value) {tools.fxMode=kind}
        case "skyLevel":if let level=Int(value),(0...2).contains(level) {tools.intensity=[0.2,0.5,0.8][level]}
        case "skySweep":weatherScene.sweepAll()
        case "weatherSettings":placement.section=2;settings()
        case "position":placement.section=3;settings()
        case "privacy":placement.section=4;settings()
        case "settings":placement.section=2;settings()
        case "focusLease":tools.focusLease(seconds:Double(value) ?? 0)
        case "selection":MicroSound.play("Pop")
        case "coffee":tools.toggleAwake()
        case "deskWeather","deskClock":
            store.set(!store.bool(forKey:command),forKey:command);update()
        case "lens":tools.pick("HEX",forceLens:true)
        case "pick":tools.pick(value)
        case "inspectHex":tools.inspectHex(value)
#if !APP_STORE
        case "pair":post("collapse");windows.showLayouts()
        case "script":if let i=Int(value),tools.scripts.indices.contains(i){tools.run(tools.scripts[i])}
#endif
        case "haptic":
            if store.bool(forKey:"adaHaptics") { NSHapticFeedbackManager.defaultPerformer.perform(.alignment,performanceTime:.now) }
#if !APP_STORE
        case "art": readArtwork(value)
#endif
        default:break
        }
    }
#if !APP_STORE
    // Music returns a local image descriptor. Do not download remote cover URLs.
    private func readArtwork(_ id:String){
        guard id != artworkID else{return}
        artworkID=id;glass.tint = .clear
        guard store.bool(forKey:"allowMedia"),!id.isEmpty, !NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.Music").isEmpty else{return}
        DispatchQueue.global(qos:.utility).async { [weak self] in
            let task=Process(),pipe=Pipe()
            task.executableURL=URL(fileURLWithPath:"/usr/bin/osascript")
            task.arguments=["-e","tell application id \"com.apple.Music\" to get raw data of artwork 1 of current track"]
            task.standardOutput=pipe;task.standardError=FileHandle.nullDevice
            guard (try? task.run()) != nil else{return}
            let raw=pipe.fileHandleForReading.readDataToEndOfFile()
            guard raw.count<16_000_000,let str=String(data:raw,encoding:.utf8),let start=str.range(of:"«data ") else{return}
            let chars=str[start.upperBound...].dropFirst(4).utf8
            var bytes=Data(),high:UInt8?
            for x in chars {
                let v:UInt8
                switch x {case 48...57:v=x-48;case 65...70:v=x-55;case 97...102:v=x-87;default:continue}
                if let upper=high {bytes.append(upper*16+v);high=nil}else{high=v}
            }
            guard let rep=NSBitmapImageRep(data:bytes),let image=rep.cgImage,let color=GlassModel.sample(image,dominant:true) else{return}
            guard let ctx=CGContext(data:nil,width:112,height:112,bitsPerComponent:8,bytesPerRow:448,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{return}
            ctx.interpolationQuality = .high
            ctx.draw(image,in:CGRect(x:0,y:0,width:112,height:112))
            guard let thumb=ctx.makeImage(),let png=NSBitmapImageRep(cgImage:thumb).representation(using:.png,properties:[:]) else{return}
            DispatchQueue.main.async{
                guard let self=self,self.artworkID==id,self.store.bool(forKey:"allowMedia") else{return}
                self.glass.tint=Color(nsColor:color)
                self.post("cover",["image":png.base64EncodedString(),"key":id])
            }
        }
    }#endif

}
