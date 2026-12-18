import SwiftUI
import Carbon.HIToolbox

final class EjectKeyManager: ObservableObject {
    @Published private(set) var bindings=ShortcutMap.load(.standard)
    @Published private(set) var target:Int?
    @Published private(set) var message=""
    @Published private(set) var unavailable=Set<Int>()
    var doubleEject:()->Void={}
    private var pendingEject:DispatchWorkItem?
    private func tapEject(){
        if let work=pendingEject {work.cancel();pendingEject=nil;doubleEject();return}
        let work=DispatchWorkItem{[weak self] in self?.pendingEject=nil;self?.onToggle()}
        pendingEject=work
        DispatchQueue.main.asyncAfter(deadline:.now()+0.30,execute:work)
    }
    var onToggle:()->Void={}
    var onAction:(Int)->Void={_ in}
    var onLabels:([String])->Void={_ in}
    private var local:Any?
    private var handler:EventHandlerRef?
    private var handles:[Int:EventHotKeyRef]=[:]
    #if !APP_STORE
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var globalEject: Any?
    private var earlyPort: CFMachPort?
    private var earlySource: CFRunLoopSource?
    private var earlyRetry=0.0
    @Published private(set) var ejectStatus=""
    @Published private(set) var ejectCount=0
    @Published private(set) var lastSource=L("Henüz sinyal yok")
    @Published private(set) var panelState=""
    func reportVisibility(_ visible:Bool){
        let value=visible ? L("Görünür") : L("Gizli")
        if panelState != value {panelState=value}
    }
    func testVisibility(){cancel();onToggle()}
    private var localEject:Any?
    private var press=EjectPress()
    private let device=EjectHardware()
    private var gate=EjectGate()
    private var nextAttempt=0.0
    @Published private(set) var hardwareReady=false
    @Published private(set) var deviceStatus=""
    @Published private(set) var axAllowed=false
    @Published private(set) var inputAllowed=false
    private func syncHardware(){
        let ax=AXIsProcessTrusted()
        if axAllowed != ax {axAllowed=ax}
        let allowed=CGPreflightListenEventAccess()
        if allowed != inputAllowed {inputAllowed=allowed}
        if !allowed {device.stop();nextAttempt=0}
        else if (!device.active || (device.count==0 && device.blocked>0)) && ProcessInfo.processInfo.systemUptime>=nextAttempt {
            device.stop()
            nextAttempt=ProcessInfo.processInfo.systemUptime+15
            device.pressed={ [weak self] in self?.signal(hardware:true) }
            device.start()
        }
        let ready=device.count>0
        if ready != hardwareReady {hardwareReady=ready}
        let detail:String
        if !allowed {detail=L("Giriş İzleme bu kopyaya açık değil.")}
        else if ready {detail=L("Fiziksel Eject bağlı")+" · "+String(device.count)}
        else if device.blocked>0 {detail=L("Eject bulundu ancak aygıta erişilemedi.")}
        else if device.active {detail=L("Fiziksel Eject bulunamadı. Sistem olayları bekleniyor.")}
        else {detail=L("Aygıt taraması başlatılamadı.")}
        if detail != deviceStatus {deviceStatus=detail}
    }
    func enableHardware(){
        if !CGPreflightListenEventAccess(){
            guard Consent.ask(L("Fiziksel Eject tuşu dinlensin mi?"),L("Bazı klavyeler kısa basışta macOS Eject olayı göndermez. Giriş İzleme izniyle Ada yalnızca Eject denetimini dinler. Yazdığın tuşlar okunmaz ve kaydedilmez.")) else{return}
            _=CGRequestListenEventAccess()
        }
        nextAttempt=0
        syncHardware()
    }
    private var retryAt:TimeInterval=0
    private func status(_ value:String){if value != ejectStatus {ejectStatus=value}}
    #endif
    var binding:KeyChoice {bindings[0]}
    var recording:Bool {target != nil}
    private func refresh(){
        onLabels(bindings.indices.map{handles[$0] == nil ? "" : bindings[$0].label})
    }
    private func register(_ choice:KeyChoice,at index:Int)->EventHotKeyRef? {
        guard let key=choice.key else{return nil}
        var handle:EventHotKeyRef?
        let id=EventHotKeyID(signature:0x41444953,id:UInt32(index))
        guard RegisterEventHotKey(key,choice.modifiers,id,GetApplicationEventTarget(),0,&handle)==noErr else{return nil}
        return handle
    }
    func start(){
        guard handler==nil else{return}
        var kind=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),{_,event,ptr in
            guard let event=event,let ptr=ptr else{return OSStatus(eventNotHandledErr)}
            var id=EventHotKeyID()
            GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id)
            guard id.signature==0x41444953 else{return OSStatus(eventNotHandledErr)}
            let owner=Unmanaged<EjectKeyManager>.fromOpaque(ptr).takeUnretainedValue()
            owner.pressed(Int(id.id))
            return noErr
        },1,&kind,Unmanaged.passUnretained(self).toOpaque(),&handler)
        for i in bindings.indices {
            #if APP_STORE
            if i==0 {bindings[i] = .off;continue}
            #endif
            if bindings[i].key != nil {
                handles[i]=register(bindings[i],at:i)
                if handles[i]==nil {unavailable.insert(i)}
            }
        }
        #if !APP_STORE
        checkEject()
        #endif
        refresh()
    }
    private func pressed(_ i:Int){
        guard handles[i] != nil else{return}
        if let editing=target {assign(bindings[i],at:editing);return}
        if i==0 {onToggle()} else {onAction(i)}
    }
    func record(_ i:Int){
        cancel()
        target=i
        local=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[weak self] e in
            guard let self=self,let row=self.target else{return e}
            if e.keyCode==53 {self.cancel();return nil}
            if e.isARepeat{return nil}
            var mods:UInt32=0,prefix=""
            let flags=e.modifierFlags
            for (flag,mask,symbol) in [(NSEvent.ModifierFlags.control,controlKey,"⌃"),(.option,optionKey,"⌥"),(.shift,shiftKey,"⇧"),(.command,cmdKey,"⌘")] where flags.contains(flag){
                mods |= UInt32(mask);prefix += symbol
            }
            guard !flags.intersection([.command,.option,.control]).isEmpty else{
                self.message=L("⌘, ⌥ veya ⌃ ile birlikte bir tuşa bas.");return nil
            }
            let named:[UInt16:String]=[49:L("Boşluk"),36:"↩",48:"⇥",51:"⌫",117:"⌦",123:"←",124:"→",125:"↓",126:"↑"]
            let code=Int(e.keyCode)
            let functionCodes=[122,120,99,118,96,97,98,100,101,109,103,111,105,107,113,106,64,79,80,90]
            let title=named[e.keyCode] ?? functionCodes.firstIndex(of:code).map{"F\($0+1)"} ?? e.characters(byApplyingModifiers:[])?.uppercased() ?? ""
            guard !title.isEmpty else{self.message=L("Başka bir tuş seç.");return nil}
            self.assign(KeyChoice(key:UInt32(code),modifiers:mods,label:prefix+title),at:row)
            return nil
        }
    }
    func cancel(){
        if let monitor=local {NSEvent.removeMonitor(monitor);local=nil}
        target=nil;message=""
    }
    func assign(_ choice:KeyChoice,at index:Int=0){
        if let conflict=ShortcutMap.conflict(choice,at:index,in:bindings){
            message=L("Bu tuşlar “")+L(ShortcutMap.names[conflict])+L("” için kullanılıyor.")
            return
        }
        if choice.overlaps(bindings[index]) && handles[index] != nil {cancel();return}
        let replacement=register(choice,at:index)
        if choice.key != nil && replacement==nil {
            message=L("Bu kısayol kullanılamıyor. Başka bir birleşim seç.");return
        }
        #if !APP_STORE
        if index==0 && choice == .eject {
            cancel()
            syncHardware();syncMonitors()
            installTap(interactive:!inputAllowed)
        }
        if index==0 && choice != .eject {removeTap();device.stop();hardwareReady=false;gate=EjectGate()}
        #endif
        if let old=handles[index]{UnregisterEventHotKey(old)}
        handles[index]=replacement
        bindings[index]=choice;unavailable.remove(index)
        ShortcutMap.save(choice,index:index,store:.standard)
        cancel();refresh()
    }
    #if !APP_STORE
    @discardableResult private func consume(_ event: NSEvent, via:String=L("Oturum")) -> Bool {
        guard event.type == .systemDefined, target==0 || binding == .eject else{return false}
        switch press.process(subtype:Int(event.subtype.rawValue),data:event.data1,time:event.timestamp) {
        case .pass:return false
        case .consume:return true
        case .toggle:break
        }
        signal(hardware:false,via:via)
        return true
    }
    private func signal(hardware:Bool,via:String=L("Fiziksel tuş")){
        guard gate.accept(hardware:hardware,now:ProcessInfo.processInfo.systemUptime) else{return}
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.ejectCount += 1
            self.lastSource=via
            self.status(hardware ? L("Fiziksel Eject sinyali alındı") : L("Eject sinyali alındı"))
            if self.target==0 { self.assign(.eject) } else if self.recording { self.message=L("Eject yalnızca Ada’yı gösterip gizlemek için kullanılabilir.") } else if self.binding == .eject { self.tapEject() }
        }
    }

    // Keep the original in-app monitor alive even when the session tap
    // opens successfully. Opening a tap does not prove it receives Eject.
    private func syncMonitors(){
        if localEject == nil {
            localEject=NSEvent.addLocalMonitorForEvents(matching:.systemDefined){[weak self] event in
                self?.consume(event,via:"Ada") == true ? nil : event
            }
        }
        if inputAllowed || axAllowed {
            if globalEject == nil {
                globalEject=NSEvent.addGlobalMonitorForEvents(matching:.systemDefined){[weak self] event in
                    _=self?.consume(event,via:L("Genel"))
                }
            }
        } else if let monitor=globalEject {
            NSEvent.removeMonitor(monitor);globalEject=nil
        }
        // Observe system-defined events before session-level processing.
        // The mask excludes keyDown, keyUp, flagsChanged and pointer input.
        guard inputAllowed else {removeEarly();return}
        if let tap=earlyPort {
            if CFMachPortIsValid(tap) {
                if !CGEvent.tapIsEnabled(tap:tap){CGEvent.tapEnable(tap:tap,enable:true)}
                if CGEvent.tapIsEnabled(tap:tap){return}
            }
            removeEarly()
        }
        guard ProcessInfo.processInfo.systemUptime>=earlyRetry else{return}
        earlyRetry=ProcessInfo.processInfo.systemUptime+30
        let mask=CGEventMask(1)<<NSEvent.EventType.systemDefined.rawValue
        guard let tap=CGEvent.tapCreate(tap:.cghidEventTap,place:.headInsertEventTap,options:.listenOnly,
            eventsOfInterest:mask,callback:{ _,type,event,ptr in
                if let ptr=ptr,type.rawValue==NSEvent.EventType.systemDefined.rawValue,
                   let e=NSEvent(cgEvent:event) {
                    _=Unmanaged<EjectKeyManager>.fromOpaque(ptr).takeUnretainedValue().consume(e,via:"HID")
                }
                return Unmanaged.passUnretained(event)
            },userInfo:Unmanaged.passUnretained(self).toOpaque()) else{return}
        earlyPort=tap
        earlySource=CFMachPortCreateRunLoopSource(nil,tap,0)
        CFRunLoopAddSource(CFRunLoopGetMain(),earlySource,.commonModes)
        CGEvent.tapEnable(tap:tap,enable:true)
    }
    private func removeEarly(){
        if let s=earlySource {CFRunLoopRemoveSource(CFRunLoopGetMain(),s,.commonModes)}
        if let p=earlyPort {CFMachPortInvalidate(p)}
        earlyPort=nil;earlySource=nil;earlyRetry=0
    }
    func checkEject(){
        guard binding == .eject else{return}
        syncHardware();syncMonitors()
        guard axAllowed else{
            if port != nil {removeSession()}
            if !ejectStatus.contains("sinyali") {status(hardwareReady ? L("Fiziksel dinleyici etkin") : inputAllowed ? L("Pasif dinleme etkin") : L("Erişilebilirlik izni gerekiyor"))}
            return
        }
        if let port=port {
            if CFMachPortIsValid(port) {
                if !CGEvent.tapIsEnabled(tap:port) {CGEvent.tapEnable(tap:port,enable:true)}
                if CGEvent.tapIsEnabled(tap:port) {return}
            }
            removeSession()
        }
        guard ProcessInfo.processInfo.systemUptime>=retryAt else{return}
        installTap(interactive:false)
    }
    func reconnectEject(){
        removeTap()
        device.stop();nextAttempt=0;syncHardware()
        installTap(interactive:!inputAllowed)
        checkEject()
    }
    func installTap(interactive:Bool=true) {
        guard port == nil else { return }
        if !AXIsProcessTrusted() {
            status(L("Erişilebilirlik izni gerekiyor"))
            guard interactive,Consent.ask(L("Eject tuşu Ada’yı gizlesin mi?"),L("Eject olayını yakalamak için Erişilebilirlik gerekir. Normal yazı tuşları bu dinleyiciye girmez.")) else{return}
            _=AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
            message=binding == .eject ? L("İzin verildiğinde otomatik bağlanır.") : L("İzin verdikten sonra Eject’i tekrar seç.")
            return
        }
        removeSession()
        let mask = CGEventMask(1) << NSEvent.EventType.systemDefined.rawValue
        port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: { _, type, event, pointer in
                guard let pointer = pointer else { return Unmanaged.passUnretained(event) }
                let owner = Unmanaged<EjectKeyManager>.fromOpaque(pointer).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let port = owner.port { CGEvent.tapEnable(tap: port, enable: true) }
                } else if let e = NSEvent(cgEvent: event), owner.consume(e) { return nil }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        if let port = port {
            source = CFMachPortCreateRunLoopSource(nil, port, 0)
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            CGEvent.tapEnable(tap: port, enable: true)
            status(L("Eject dinleyicisi etkin"))
            message = ""
        } else {
            retryAt=ProcessInfo.processInfo.systemUptime+30
            status(globalEject == nil ? L("Ada içinde dinleme etkin") : L("Eject pasif dinleme modunda"))
        }
    }
    private func removeTap(){
        if let monitor=localEject {NSEvent.removeMonitor(monitor);localEject=nil}
        if let monitor=globalEject {NSEvent.removeMonitor(monitor);globalEject=nil}
        removeEarly();removeSession();press=EjectPress();gate=EjectGate()
    }
    private func removeSession(){
        if let source = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port = port { CFMachPortInvalidate(port) }
        source = nil; port = nil;retryAt=0
    }
    #endif
    deinit {
        #if !APP_STORE
        removeTap()
        #endif
        if let local=local {NSEvent.removeMonitor(local)}
        for ref in handles.values {UnregisterEventHotKey(ref)}
        if let handler=handler {RemoveEventHandler(handler)}
    }
}
