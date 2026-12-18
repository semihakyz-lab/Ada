#if !APP_STORE
import SwiftUI
import ApplicationServices

private struct ManagedWindow {
    let element: AXUIElement
    let appID: String
    func value(_ key: String) -> CFTypeRef? {
        var out: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element,key as CFString,&out) == .success else { return nil }
        return out
    }
    var frame: CGRect? {
        guard let a=value(kAXPositionAttribute), let b=value(kAXSizeAttribute),
              CFGetTypeID(a)==AXValueGetTypeID(),CFGetTypeID(b)==AXValueGetTypeID() else {return nil}
        var p=CGPoint.zero, s=CGSize.zero
        guard AXValueGetValue(a as! AXValue,.cgPoint,&p), AXValueGetValue(b as! AXValue,.cgSize,&s) else {return nil}
        return CGRect(origin:p,size:s)
    }
    var usable:Bool {
        guard (value(kAXSubroleAttribute) as? String)==kAXStandardWindowSubrole, (value(kAXMinimizedAttribute) as? Bool) != true,
              (value("AXFullScreen") as? Bool) != true else { return false }
        var writable=DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(element,kAXPositionAttribute as CFString,&writable) == .success && writable.boolValue else{return false}
        return AXUIElementIsAttributeSettable(element,kAXSizeAttribute as CFString,&writable) == .success && writable.boolValue
    }
    func set(_ rect:CGRect) {
        var p=rect.origin, size=rect.size
        guard let xy=AXValueCreate(.cgPoint,&p),let wh=AXValueCreate(.cgSize,&size) else { return }
        AXUIElementSetAttributeValue(element,kAXSizeAttribute as CFString,wh)
        AXUIElementSetAttributeValue(element,kAXPositionAttribute as CFString,xy)
    }
}

private final class PlacementGuide {
    let area:CGRect,windows:[ManagedWindow]
    private var frames:[CGRect],targets:[CGRect]
    private var originals:[CGRect]
    private let change=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    var choose:()->Void={}
    @objc private func changeLayout(){choose()}
    private let panel=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    private var plan:PlacementPlan
    private var timer:Timer?,global:Any?,local:Any?,space:NSObjectProtocol?
    private var picked:Int?,hover:Int?,pressed=false

    private var finish:((String?)->Void)?
    init(area:CGRect,windows:[ManagedWindow],originals:[CGRect],frames:[CGRect],targets:[CGRect]){
        self.area=area;self.windows=windows;self.originals=originals
        self.frames=frames;self.targets=targets;plan=PlacementPlan(frames.count)
    }
    func changeZones(_ newFrames:[CGRect],targets newTargets:[CGRect]){
        frames=newFrames;targets=newTargets
        plan=PlacementPlan(newFrames.count)
        for i in windows.indices {
            if let frame=windows[i].frame {
                originals[i]=frame
                if let slot=targets.firstIndex(where:{PlacementPlan.matches(frame,$0)}) {
                    _=plan.place(i,in:slot,actual:frame,target:targets[slot])
                }
            }
        }
        picked=nil;hover=nil;pressed=false
        redraw()
    }
    func start(_ done:@escaping(String?)->Void){
        finish=done
        panel.ignoresMouseEvents=true;panel.isOpaque=false;panel.backgroundColor = .clear
        panel.hasShadow=false;panel.hidesOnDeactivate=false;panel.level = .statusBar
        panel.setFrame(area,display:false)
        redraw();panel.orderFrontRegardless()
        let button=NSButton(title:L("Düzeni değiştir"),target:self,action:#selector(changeLayout))
        button.sizeToFit()
        change.isOpaque=false;change.backgroundColor = .clear;change.hidesOnDeactivate=false
        change.level=NSWindow.Level(rawValue:panel.level.rawValue+1)
        change.setFrame(CGRect(x:area.maxX-button.frame.width-16,y:area.minY+12,width:button.frame.width,height:button.frame.height),display:false)
        change.contentView=button;change.orderFrontRegardless()
        global=NSEvent.addGlobalMonitorForEvents(matching:.keyDown){[weak self] event in
            if event.keyCode==53 {self?.cancel()}
        }
        local=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[weak self] event in
            if event.keyCode==53 {self?.cancel();return nil}
            return event
        }
        space=NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.activeSpaceDidChangeNotification,object:nil,queue:.main){[weak self] _ in self?.cancel()}
        let clock=Timer(timeInterval:1/30,repeats:true){[weak self] _ in self?.poll()}
        timer=clock;RunLoop.main.add(clock,forMode:.common)
    }
    private func redraw(){
        let view=NSView(frame:CGRect(origin:.zero,size:area.size))
        for (i,rect) in frames.enumerated(){
            let box=NSView(frame:rect.offsetBy(dx:-area.minX,dy:-area.minY))
            let color:NSColor=hover==i ? .systemBlue:plan.slots[i]==nil ? .white:.systemMint
            box.wantsLayer=true;box.layer?.borderColor=color.cgColor
            box.layer?.borderWidth=hover==i ? 3:1;box.layer?.cornerRadius=12
            box.layer?.backgroundColor=color.withAlphaComponent(hover==i ? 0.24:0.07).cgColor
            let name=plan.slots[i].map{"✓ "+windows[$0].appID.components(separatedBy:".").last!+" · "+String($0+1)} ?? L("Boş")
            let label=NSTextField(labelWithString:"  \(i+1)  ·  \(name)  ")
            label.drawsBackground=true;label.backgroundColor=NSColor.black.withAlphaComponent(0.8);label.textColor=color
            label.sizeToFit();label.setFrameOrigin(CGPoint(x:box.bounds.midX-label.frame.width/2,y:box.bounds.midY))
            box.addSubview(label);view.addSubview(box)
        }
        panel.contentView=view
    }
    private var ticks=0
    private var origin=CGPoint.zero
    private func draggedWindow()->Int? {
        guard let pid=NSWorkspace.shared.frontmostApplication?.processIdentifier else{return nil}
        let app=AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app,0.05)
        var item:CFTypeRef?
        guard AXUIElementCopyAttributeValue(app,kAXFocusedWindowAttribute as CFString,&item) == .success,
              let current=item,let index=windows.firstIndex(where:{CFEqual(current,$0.element)}),
              let now=windows[index].frame else{return nil}
        let before=originals[index]
        guard before.contains(origin),origin.y-before.minY<=70,
              abs(now.minX-before.minX)+abs(now.minY-before.minY)>3 else{return nil}
        return index
    }
    private func poll(){
        ticks+=1
        if ticks%15==0 {
            if !NSScreen.screens.contains(where:{$0.visibleFrame==area}) {cancel();return}
            if windows.contains(where:{$0.frame==nil}) {cancel(L("Bir pencere kapandı veya yanıt vermiyor."));return}
        }
        let down=NSEvent.pressedMouseButtons & 1 != 0,pt=NSEvent.mouseLocation
        defer {pressed=down}
        if down && !pressed {
            let top=NSScreen.screens.first?.frame.maxY ?? 0
            origin=CGPoint(x:pt.x,y:top-pt.y)
            return
        }
        guard pressed else{return}
        if picked==nil && (!down || ticks%2==0) {
            picked=draggedWindow()
            if picked != nil {change.ignoresMouseEvents=true}
        }
        let slot=frames.firstIndex{$0.contains(pt)}
        if down {
            let next=picked==nil ? nil:slot
            if next != hover {hover=next;redraw()}
        } else {
            let window=picked
            picked=nil;hover=nil;change.ignoresMouseEvents=false
            if let i=window {
                guard let slot=slot else{windows[i].set(originals[i]);redraw();return}
                let win=windows[i],target=targets[slot]
                guard win.usable else{cancel(L("Pencere kapandı."));return}
                win.set(target)
                // AX may constrain the first resize to the old display or origin.
                if !PlacementPlan.matches(win.frame,target) {win.set(target)}
                guard plan.place(i,in:slot,actual:win.frame,target:target) else{
                    win.set(originals[i]);cancel(L("Pencere bu bölgeye sığmıyor."));return
                }
                originals[i]=target
                if plan.complete {close(nil);return}
                MicroSound.play("Pop")
            }
            redraw()
        }
    }
    func cancel(_ message:String?=nil){
        if let i=picked ?? (pressed ? draggedWindow():nil) {
            let window=windows[i],before=originals[i]
            window.set(before)
            // The other application's native tracking loop may still own the drag.
            if NSEvent.pressedMouseButtons & 1 != 0 {
                let restore=Timer(timeInterval:0.03,repeats:true){timer in
                    if NSEvent.pressedMouseButtons & 1 == 0 {
                        timer.invalidate()
                        if window.usable {window.set(before)}
                    }
                }
                RunLoop.main.add(restore,forMode:.common)
            }
        }
        close(message)
    }
    private func close(_ message:String?){
        change.orderOut(nil);timer?.invalidate();panel.orderOut(nil)
        if let global=global {NSEvent.removeMonitor(global)}
        if let local=local {NSEvent.removeMonitor(local)}
        if let space=space {NSWorkspace.shared.notificationCenter.removeObserver(space)}
        let callback=finish;finish=nil;callback?(message)
    }
}

private struct SavedPlacement: Codable {
    var app: String
    var ordinal: Int
    var normalized: CGRect
}
private struct SnapBar: View {
    var selected: SnapZone?
    var body: some View {
        HStack(spacing:0) {
            ForEach(SnapZone.allCases,id:\.self) { zone in
                VStack(spacing:6) {
                    let r=zone.frame(in:CGRect(x:0,y:0,width:39,height:25),gap:0)
                    ZStack(alignment:.topLeading) {
                        RoundedRectangle(cornerRadius:4).stroke(Color.white.opacity(0.35),lineWidth:1)
                        RoundedRectangle(cornerRadius:3).fill(selected == zone ? Color.mint : Color.white.opacity(0.5))
                            .frame(width:r.width,height:r.height).offset(x:r.minX,y:r.minY)
                    }.frame(width:39,height:25)
                    Text(L(zone.rawValue)).font(.system(size:11,weight:.medium))
                }.frame(width:70,height:66)
                .background(selected == zone ? Color.mint.opacity(0.19) : Color.clear)
                .cornerRadius(13)
            }
        }.foregroundColor(.white).padding(8).background(Color.black.opacity(0.94)).cornerRadius(22)
    }
}

final class WindowTilingManager: ObservableObject {
    @Published var enabled = UserDefaults.standard.bool(forKey:"snap.enabled") {
        didSet { UserDefaults.standard.set(enabled,forKey:"snap.enabled"); if !enabled { endDrag();clock?.invalidate();clock=nil } else {start()} }
    }
    private let gap:CGFloat=0
    @Published private(set) var status = ""
    @Published private(set) var names:[String]=[]
    var canSnap:()->Bool = {true}
    private var presets:[String:[SavedPlacement]]=[:]
    private var recent:[ManagedWindow]=[]
    private var layoutPanel:NSPanel?
    private var layoutArea=CGRect.zero
    private var guide:PlacementGuide?
    func showLayouts(){
        if guide != nil {layoutPanel?.orderFrontRegardless();return}
        layoutArea=NSScreen.screens.first{$0.frame.contains(NSEvent.mouseLocation)}?.visibleFrame ?? work
        guard AXIsProcessTrusted() else{requestPermission();return}
        let count=candidates(in:layoutArea).count
        status=count==0 ? L("Bu ekranda taşınabilir pencere yok."):L("Düzen seç, ardından pencere başlıklarını bölgelere sürükle. Esc ile iptal et.")
        if layoutPanel==nil {
            let p=NSPanel(contentRect:CGRect(x:0,y:0,width:556,height:408),styleMask:[.titled,.closable,.nonactivatingPanel],backing:.buffered,defer:false)
            p.title=L("Pencere yerleşimi");p.isReleasedWhenClosed=false;p.hidesOnDeactivate=false
            p.level=NSWindow.Level(rawValue:NSWindow.Level.statusBar.rawValue+2);p.collectionBehavior=[.moveToActiveSpace,.fullScreenAuxiliary]
            layoutPanel=p
        }
        layoutPanel?.contentView=NSHostingView(rootView:MosaicPicker(manager:self,available:min(6,count)))
        layoutPanel?.setFrameOrigin(CGPoint(x:layoutArea.midX-278,y:layoutArea.midY-224))
        layoutPanel?.orderFrontRegardless()
    }
    func tile(_ boxes:[CGRect]){
        guard AXIsProcessTrusted() else{requestPermission();return}
        let frames=Mosaic.frames(boxes,in:layoutArea,gap:0)
        guard frames.allSatisfy({$0.width>=64 && $0.height>=44}) else{status=L("Bu ekranda alan çok dar.");return}
        if let activeGuide=guide {
            layoutPanel?.orderOut(nil)
            activeGuide.changeZones(frames,targets:frames.map(flip))
            return
        }
        let list=candidates(in:layoutArea)
        let initial=list.compactMap{$0.frame}
        guard initial.count==list.count,list.count>=boxes.count else{status=L("Pencere sayısı değişti. Düzeni yeniden aç.");return}
        layoutPanel?.orderOut(nil)
        motion?.invalidate();endDrag()
        guide=PlacementGuide(area:layoutArea,windows:list,originals:initial,frames:frames,targets:frames.map(flip))
        guide?.choose={ [weak self] in self?.layoutPanel?.orderFrontRegardless() }
        guide?.start{[weak self] message in
            self?.guide=nil;self?.waitForRelease=NSEvent.pressedMouseButtons & 1 != 0;self?.layoutPanel?.orderOut(nil)
            if let error=message {self?.status=error;self?.layoutPanel?.orderFrontRegardless()}

        }
    }
    private var drag:(ManagedWindow,CGPoint,CGRect)?
    private var active:SnapZone?
    private var waitForRelease=false
    private var mouseDown=false
    private var motion:Timer?
    private var clock:Timer?
    private var lastPoll:TimeInterval=0
    private let bar=WindowTilingManager.overlay()
    private let ghost=WindowTilingManager.overlay()
    var screenProvider:()->NSScreen? = {NSScreen.screens.first}
    var anchorProvider:()->CGRect? = {nil}
    private var screen:NSScreen? { screenProvider() }
    private var work:CGRect { screen?.visibleFrame ?? .zero }

    init() {
        if let data=UserDefaults.standard.data(forKey:"snap.presets"),
           let decoded=try? JSONDecoder().decode([String:[SavedPlacement]].self,from:data) {
            presets=decoded; names=decoded.keys.sorted()
        }
        let frosted=NSVisualEffectView()
        frosted.material = .hudWindow; frosted.blendingMode = .behindWindow; frosted.state = .active
        frosted.wantsLayer=true; frosted.layer?.borderWidth=2
        frosted.layer?.borderColor=NSColor.systemMint.cgColor
        frosted.layer?.cornerRadius=15; frosted.layer?.masksToBounds=true
        ghost.contentView=frosted;ghost.alphaValue=0.49
        bar.level=NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue+3)
    }
    private static func overlay()->NSPanel {
        let panel=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.ignoresMouseEvents=true; panel.isOpaque=false;panel.backgroundColor = .clear
        panel.hasShadow=false;panel.hidesOnDeactivate=false;panel.level = .floating
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.stationary]
        return panel
    }
    func start() {
        guard enabled,clock==nil else {return}
        let timer=Timer(timeInterval:0.055,repeats:true){[weak self] _ in self?.poll()}
        timer.tolerance=0.012;RunLoop.main.add(timer,forMode:.common);clock=timer
    }
    deinit { clock?.invalidate();motion?.invalidate() }
    func requestPermission() {
        if AXIsProcessTrusted(){status=L("Pencere erişimi açık.");return}
        status=L("Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik bölümünde Ada’yı aç.")
        if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"){NSWorkspace.shared.open(url)}
    }
    private func windows(_ app:NSRunningApplication,focused:Bool)->[ManagedWindow] {
        guard app.processIdentifier != getpid(), app.activationPolicy == .regular, !app.isHidden,
              let bid=app.bundleIdentifier else {return []}
        let ax=AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(ax,0.09)
        var value:CFTypeRef?
        let key=focused ? kAXFocusedWindowAttribute : kAXWindowsAttribute
        guard AXUIElementCopyAttributeValue(ax,key as CFString,&value) == .success,let value=value else {return []}
        let list:[AXUIElement]
        if focused {
            guard CFGetTypeID(value)==AXUIElementGetTypeID() else {return []}
            list=[value as! AXUIElement]
        } else { list=(value as? [AXUIElement]) ?? [] }
        return list.compactMap { element in
            AXUIElementSetMessagingTimeout(element,0.09)
            let win=ManagedWindow(element:element,appID:bid)
            return win.usable ? win : nil
        }
    }
    private func focused()->ManagedWindow? {
        guard let app=NSWorkspace.shared.frontmostApplication,let w=windows(app,focused:true).first else {return nil}
        recent.removeAll{CFEqual($0.element,w.element)};recent.insert(w,at:0)
        recent=Array(recent.prefix(12));return w
    }
    private func candidates(in area:CGRect?=nil)->[ManagedWindow] {
        _=focused()
        var list=[ManagedWindow]()
        for app in NSWorkspace.shared.runningApplications {
            for w in windows(app,focused:false) where !list.contains(where:{CFEqual($0.element,w.element)}) {list.append(w)}
        }
        let target=area ?? work
        func rank(_ w:ManagedWindow)->Int {recent.firstIndex{CFEqual($0.element,w.element)} ?? recent.count}
        return list.filter{w in
            guard let frame=w.frame else{return false}
            let r=flip(frame)
            return target.contains(CGPoint(x:r.midX,y:r.midY))
        }.sorted{rank($0)<rank($1)}
    }
    // AX uses top-left coordinates, AppKit uses bottom-left.
    private func flip(_ rect:CGRect)->CGRect {
        CGRect(x:rect.minX,y:(NSScreen.screens.first?.frame.maxY ?? 0)-rect.maxY,width:rect.width,height:rect.height)
    }
    private func poll() {
        guard enabled,guide==nil else {return}
        if waitForRelease {
            waitForRelease=NSEvent.pressedMouseButtons & 1 != 0
            return
        }
        // Passive pointer movement must never present a permission dialog.
        guard AXIsProcessTrusted(),canSnap() else { if mouseDown {endDrag()};return }
        let point=NSEvent.mouseLocation, pressed=NSEvent.pressedMouseButtons & 1 != 0
        if !pressed {
            if let (win,_,_)=drag,let zone=active, ghost.isVisible {
                apply([(win,flip(zone.frame(in:work,gap:gap)))])
            }
            if mouseDown {endDrag()}

            return
        }
        guard enabled,guide==nil else {return}
        if !mouseDown {
            mouseDown=true
            guard let win=focused(),let f=win.frame else {return}
            let title=flip(f)
            if title.insetBy(dx:-4,dy:-4).contains(point) && title.maxY-point.y<=64 { drag=(win,point,f) }
            return
        }
        guard let (win,start,initial)=drag else {return}
        let anchor=anchorProvider()
        let x=max(work.minX,min((anchor?.midX ?? work.midX)-323,work.maxX-646))
        let y=min(work.maxY,anchor?.maxY ?? work.maxY)-82
        let area=CGRect(x:x,y:y,width:646,height:82)
        guard area.insetBy(dx:-10,dy:-42).contains(point) else {
            if work.insetBy(dx:-6,dy:-6).contains(point),let f=win.frame,hypot(f.minX-initial.minX,f.minY-initial.minY)>8,
               abs(f.width-initial.width)<3,abs(f.height-initial.height)<3,
               point.x<work.minX+15 || point.x>work.maxX-15 || point.y>work.maxY-12 {
                let zone:SnapZone=point.x<work.minX+15 ? .left:point.x>work.maxX-15 ? .right:.full
                active=zone;bar.orderOut(nil);ghost.setFrame(zone.frame(in:work,gap:gap),display:true);ghost.orderFrontRegardless()
            }else{hideOverlay()}
            return
        }
        if !bar.isVisible {
            guard hypot(point.x-start.x,point.y-start.y)>9,let frame=win.frame,
                  hypot(frame.minX-initial.minX,frame.minY-initial.minY)>3,
                  abs(frame.width-initial.width)<3,abs(frame.height-initial.height)<3 else {return}
            bar.contentView=NSHostingView(rootView:SnapBar(selected:nil))
            bar.setFrame(area,display:true);bar.orderFrontRegardless()
        }
        let index=Int(floor((point.x-area.minX-8)/70))
        let zone:SnapZone? = SnapZone.allCases.indices.contains(index) && point.y>=area.minY ? SnapZone.allCases[index] : nil
        if active != zone {
            active=zone
            (bar.contentView as? NSHostingView<SnapBar>)?.rootView=SnapBar(selected:zone)
            guard let zone=zone else {ghost.orderOut(nil);return}
            ghost.setFrame(zone.frame(in:work,gap:gap),display:true);ghost.orderFrontRegardless()
            if UserDefaults.standard.bool(forKey:"adaHaptics") {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment,performanceTime:.now)
            }
        }
    }
    private func hideOverlay(){active=nil;bar.orderOut(nil);ghost.orderOut(nil)}
    private func endDrag(){hideOverlay();drag=nil;mouseDown=false}
    func grid(){
        guard AXIsProcessTrusted() else{requestPermission();return}
        let wins=Array(candidates().prefix(4))
        guard wins.count==4 else{status=L("Dört pencere gerekli.");return}
        let frames=Mosaic.frames(Mosaic.patterns(4)[0],in:work,gap:0)
        let targets=zip(wins,frames).map{($0.0,flip($0.1))}
        apply(targets)
    }
    func arrange(_ zones:[SnapZone]) {
        guard AXIsProcessTrusted() else {requestPermission();return}
        let wins=candidates()
        guard wins.count>=zones.count else {status=L("Bu düzen için yeterli pencere yok.");return}
        apply(zip(wins,zones).map{($0.0,flip($0.1.frame(in:work,gap:gap)))})
    }
    private func apply(_ targets:[(ManagedWindow,CGRect)]) {
        motion?.invalidate()
        let starts=targets.compactMap{w,t in w.frame.map{(w,$0,t)}}
        guard !starts.isEmpty else {status=L("Pencere bulunamadı.");return}
        status=L("Düzen uygulandı.")
        let start=ProcessInfo.processInfo.systemUptime
        let reduced=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let timer=Timer(timeInterval:1/45.0,repeats:true){ timer in
            let t=reduced ? 1 : min(1,(ProcessInfo.processInfo.systemUptime-start)/0.32)
            let k=t>=1 ? 1 : 1-exp(-7*t)*(cos(6*t)+sin(6*t))
            for (w,a,b) in starts {
                let r=CGRect(x:a.minX+(b.minX-a.minX)*k,y:a.minY+(b.minY-a.minY)*k,
                             width:a.width+(b.width-a.width)*k,height:a.height+(b.height-a.height)*k)
                w.set(t>=1 ? b : r.integral)
            }
            if t>=1 {timer.invalidate()}
        }
        motion=timer;RunLoop.main.add(timer,forMode:.common)
    }
    private func persist(){
        UserDefaults.standard.set(try? JSONEncoder().encode(presets),forKey:"snap.presets")
        names=presets.keys.sorted()
    }
    func save(_ name:String){
        guard AXIsProcessTrusted() else {requestPermission();return}
        let label=name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !label.isEmpty,!work.isEmpty else {status=L("Düzene bir ad ver.");return}
        guard presets[label]==nil else {status=L("Bu ad kullanılıyor.");return}
        var counts=[String:Int]()
        let saved=candidates().compactMap{ w -> SavedPlacement? in
            guard let f=w.frame else {return nil}
            let r=flip(f).intersection(work)
            guard !r.isEmpty else {return nil}
            let i=counts[w.appID,default:0];counts[w.appID]=i+1
            return SavedPlacement(app:w.appID,ordinal:i,normalized:CGRect(x:(r.minX-work.minX)/work.width,
                y:(r.minY-work.minY)/work.height,width:r.width/work.width,height:r.height/work.height))
        }
        guard !saved.isEmpty else {status=L("Kaydedilecek pencere yok.");return}
        presets[label]=saved;persist();status=L("Düzen kaydedildi.")
    }
    func remove(_ name:String){presets.removeValue(forKey:name);persist()}
    func restore(_ name:String){
        guard AXIsProcessTrusted() else {requestPermission();return}
        let apps=Dictionary(grouping:candidates(),by:{$0.appID})
        let targets=(presets[name] ?? []).compactMap{ item -> (ManagedWindow,CGRect)? in
            guard let wins=apps[item.app],wins.indices.contains(item.ordinal) else{return nil}
            let n=item.normalized
            return (wins[item.ordinal],flip(CGRect(x:work.minX+n.minX*work.width,y:work.minY+n.minY*work.height,
                                          width:n.width*work.width,height:n.height*work.height)))
        }
        apply(targets)
    }
}

#else
import AppKit
final class WindowTilingManager:ObservableObject {
 var screenProvider:()->NSScreen?={nil}
 var anchorProvider:()->CGRect?={nil}
 var canSnap:()->Bool={false}
 func start(){}
}
#endif
