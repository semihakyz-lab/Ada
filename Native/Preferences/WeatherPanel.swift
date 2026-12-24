import SwiftUI
import ApplicationServices

final class IconAccess:ObservableObject {
    static let shared=IconAccess()
    @Published private(set) var counts:String?
    func reset(){if counts != nil {counts=nil}}
    func scan(dock:Int,files:Int){
        let next="Dock · \(dock)    \(L("Masaüstü")) · \(files)"
        if next != counts {counts=next}
    }
}

struct IconAccessStatus:View {
    @State private var trusted=AXIsProcessTrusted()
    @ObservedObject private var access=IconAccess.shared
    var body:some View {
        #if APP_STORE
        Text(L("Bu sürümde tek tek simgeler okunmaz."))
        #else
        Group {
            VStack(alignment:.leading,spacing:3){
                if trusted {
                    Label(L("Erişilebilirlik açık"),systemImage:"checkmark.circle.fill").foregroundColor(.mint)
                    Text(access.counts ?? L("Simge taraması etkin değil")).monospacedDigit()
                } else {
                    Text(L("Simge konumları için erişim kapalı."))
                    Button(L("Erişilebilirlik ayarlarını aç")){
                        if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"){
                            NSWorkspace.shared.open(url)
                        }
                    }.buttonStyle(.link)
                }
            }
        }.onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)){_ in trusted=AXIsProcessTrusted()}
        #endif
    }
}

struct SkySliders:View {
    @ObservedObject var tools:QuickTools
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            HStack {
                Toggle(L("Doğa sesleri"),isOn:$tools.ambientSound).toggleStyle(.switch)
                Slider(value:$tools.ambientVolume,in:0...1,step:0.01)
                    .accessibilityLabel(L("Ses")).disabled(!tools.ambientSound)
                Text("%\(Int((tools.ambientVolume*100).rounded()))").monospacedDigit()
            }
            HStack {Text(L("Yoğunluk"));Spacer();Text("%\(Int(tools.intensity*100))").monospacedDigit()}
            Slider(value:$tools.intensity,in:0.01...1,step:0.01).accessibilityLabel(L("Yoğunluk"))
            HStack {
                Text(L("Rüzgâr"))
                Spacer()
                Button(L("Otomatik")){tools.manualWind=false}.disabled(!tools.manualWind)
                Text(tools.manualWind ? "\(tools.direction<0 ? "←":"→") \(Int(abs(tools.direction))) km/sa":L("Otomatik")).monospacedDigit()
            }
            Slider(value:Binding(get:{tools.direction},set:{tools.direction=$0;tools.manualWind=true}),in:-100...100,step:1).accessibilityLabel(L("Sola veya sağa rüzgâr"))
            Divider()
            Label(L("Yalnızca dış çerçeve, simgeler ve Dock"),systemImage:"checkmark.shield.fill")
                .foregroundColor(.mint).font(.callout)
            HStack {Text(L("Yüzeylerde birikim"));Spacer();Toggle(L("Yüzeylerde birikim"),isOn:$tools.physics).labelsHidden().toggleStyle(.switch)}
            HStack {Text(L("İmleçle temizle"));Spacer();Toggle(L("İmleçle temizle"),isOn:$tools.scraper).labelsHidden().toggleStyle(.switch)}
                .disabled(!tools.physics)
        }
    }
}
struct WeatherPanelView:View {
    @ObservedObject var tools:QuickTools
    let sweep:()->Void
    let dismiss:()->Void
    var body:some View {
        VStack(alignment:.leading,spacing:16){
            HStack {
                Button(action:dismiss){
                    Image(systemName:"xmark").font(.system(size:11,weight:.bold))
                        .frame(width:26,height:26).background(Circle().fill(Color.primary.opacity(0.11)))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).help(L("Paneli kapat (Esc)")).accessibilityLabel(L("Paneli kapat"))
                HStack {
                    Image(systemName:"cloud.snow.fill").foregroundColor(.cyan)
                    Text(L("Eğlence modu")).font(.headline)
                    Spacer()
                }.frame(height:28).overlay(WeatherDragHandle())
                Toggle(L("Etkin"),isOn:$tools.desktopFX).labelsHidden().toggleStyle(.switch)
            }
            HStack(spacing:6){
                ForEach([SkyMode.snow,.rain,.frost,.autumn],id:\.self){m in
                    Button {
                        tools.fxMode=m
                        tools.desktopFX=true
                    } label:{
                        VStack(spacing:5){
                            Image(systemName:m == .snow ? "snowflake":m == .rain ? "cloud.rain.fill":m == .frost ? "cube.fill":"leaf.fill")
                                .font(.system(size:17,weight:.medium))
                            Text(m == .frost ? L("Kırağı"):L(m.rawValue)).font(.caption)
                        }.frame(maxWidth:.infinity).padding(.vertical,9)
                        .background(RoundedRectangle(cornerRadius:12).fill(tools.desktopFX && tools.fxMode==m ? Color.accentColor.opacity(0.28):Color.primary.opacity(0.05)))
                    }.buttonStyle(.plain)
                }
            }
            Picker(L("Hava"),selection:$tools.fxMode) {
                ForEach(SkyMode.allCases,id:\.self){m in Text(L(m.rawValue)).tag(m)}
            }
            Divider()
            SkySliders(tools:tools)
            DisclosureGroup(L("Karakter ve kar küreme")){PlayControls()}
            Text(tools.desktopFX && tools.desktopMode==nil ? L("Şehir seç veya hazır bir efekt dene."):L("Pencere içeriği her zaman korunur.")).font(.caption).foregroundColor(.secondary)
            HStack {
                IconAccessStatus().font(.caption).frame(maxWidth:.infinity,alignment:.leading)
                Button(L("Temizle"),action:sweep)
            }
        }.padding(20).frame(width:345).background(.ultraThinMaterial).clipShape(RoundedRectangle(cornerRadius:22,style:.continuous))
    }
}
private struct WeatherDragHandle:NSViewRepresentable {
    final class Handle:NSView {
        private var start=CGPoint.zero
        private var origin=CGPoint.zero
        override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
        override func mouseDown(with event:NSEvent){
            start=NSEvent.mouseLocation
            origin=window?.frame.origin ?? .zero
        }
        override func mouseDragged(with event:NSEvent){
            guard let w=window,let area=w.screen?.visibleFrame else{return}
            let mouse=NSEvent.mouseLocation
            let point=CGPoint(x:origin.x+mouse.x-start.x,y:origin.y+mouse.y-start.y)
            w.setFrameOrigin(WeatherPanelBounds.origin(point,size:w.frame.size,area:area))
        }
    }
    func makeNSView(context:Context)->Handle {Handle()}
    func updateNSView(_ view:Handle,context:Context){}
}

private final class WeatherWindow:NSPanel {
    override var canBecomeKey:Bool {true}
    override func cancelOperation(_ sender:Any?){close()}
    override func performKeyEquivalent(with event:NSEvent)->Bool {
        let mods=event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if event.keyCode==53 || (mods == .command && event.charactersIgnoringModifiers=="w") {
            close()
            return true
        }
        return super.performKeyEquivalent(with:event)
    }
}

private final class WeatherHost:NSHostingView<WeatherPanelView> {
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
}

final class WeatherPanel:NSObject,NSWindowDelegate {
    private(set) var panel:NSPanel?
    func open(_ tools:QuickTools,on display:NSScreen?,sweep:@escaping()->Void) {
        if let current=panel {current.close();return}
        guard let area=(display ?? NSScreen.main)?.visibleFrame else{return}
        let p=WeatherWindow(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        p.title=L("Ada · Eğlence modu")
        p.isOpaque=false;p.backgroundColor = .clear;p.isReleasedWhenClosed=false
        p.isMovableByWindowBackground=false;p.hidesOnDeactivate=false;p.level = .statusBar
        p.animationBehavior = .none;p.isRestorable=false;p.hasShadow=true
        p.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        let h=WeatherHost(rootView:WeatherPanelView(tools:tools,sweep:sweep,dismiss:{[weak p] in p?.close()}))
        p.contentView=h;p.setContentSize(h.fittingSize)
        let point=CGPoint(x:area.maxX-p.frame.width-16,y:area.maxY-p.frame.height-16)
        p.setFrameOrigin(WeatherPanelBounds.origin(point,size:p.frame.size,area:area))
        p.delegate=self;panel=p
        p.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification:Notification){
        guard let closing=notification.object as? NSPanel,closing === panel else{return}
        closing.delegate=nil
        panel=nil
    }
    func windowDidChangeScreen(_ notification:Notification){
        guard let p=panel,let area=p.screen?.visibleFrame else{return}
        let origin=WeatherPanelBounds.origin(p.frame.origin,size:p.frame.size,area:area)
        if origin != p.frame.origin {p.setFrameOrigin(origin)}
    }
}

struct PlayControls:View {
    @AppStorage("sky.friend") var visible=true
    @AppStorage("sky.scale") var scale=1.0
    @AppStorage("sky.plough") var automatic=false
    var body:some View{
        VStack(alignment:.leading,spacing:10){
            Toggle(L("Karakteri göster"),isOn:$visible)
            Slider(value:$scale,in:0.65...1.6,step:0.05){Text(L("Karakter boyutu"))}.disabled(!visible)
            Toggle(L("Otomatik kar küreme"),isOn:$automatic)
            Text(L("Karakteri sürükle. Kar yağarken Control tuşuna basarak imlece kartopu fırlat. Canlı eşitleme için Güncel hava’yı seç.")).font(.caption).foregroundColor(.secondary)
            Button(L("Kardan adamı ve etkileşimleri sıfırla")){UserDefaults.standard.set(UUID().uuidString,forKey:"sky.reset")}
        }
    }
}
