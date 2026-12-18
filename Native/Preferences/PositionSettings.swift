import SwiftUI
import CoreGraphics

final class PositionSettings: ObservableObject {
    @Published var section=2
    @Published var shape="auto"
    @Published var attached:Int32=0
    var overlayStatus:String {
        switch attached {
        case 1:return L("Sabit katman bağlı · 0 masaüstü")
        case -1:return L("Sistem desteği bulunamadı (E1)")
        case -2:return L("Katman oluşturulamadı (E2)")
        case -3:return L("Katman doğrulanamadı (E3)")
        case -4:return L("Masaüstünden ayrılma doğrulanamadı (E4)")
        case -5:return L("Katman beklemede")
        default:return L("Standart pencere")
        }
    }
    @Published var displays:[NSScreen]=NSScreen.screens
    @Published var displayID=UserDefaults.standard.string(forKey:"placement.display") ?? "" {
        didSet { save(displayID,"display") }
    }
    @Published var alignment=UserDefaults.standard.string(forKey:"placement.align") ?? "center" {
        didSet { save(alignment,"align") }
    }
    @Published var x=UserDefaults.standard.double(forKey:"placement.x") {
        didSet { save(x,"x") }
    }
    @Published var y=UserDefaults.standard.double(forKey:"placement.y") {
        didSet { save(y,"y") }
    }
    var onChange:()->Void = {}
    private func save(_ value:Any,_ key:String) {
        UserDefaults.standard.set(value,forKey:"placement."+key)
        onChange()
    }
    func token(_ s:NSScreen)->String {
        guard let n=s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
              let uuid=CGDisplayCreateUUIDFromDisplayID(n.uint32Value)?.takeRetainedValue() else {return ""}
        return CFUUIDCreateString(nil,uuid) as String
    }
    var display:NSScreen? { NSScreen.screens.first{ !displayID.isEmpty && token($0)==displayID } ?? NSScreen.screens.first }
    var position:IslandPosition {IslandPosition(alignment:alignment,x:x,y:y)}
    var centered:Bool {alignment=="center" && x==0 && (shape=="notch" || y==0)}
    func layout(on screen:NSScreen,size:CGSize,airPods:Bool)->(rect:CGRect,cap:CGFloat,docked:Bool){
        position.layout(on:screen.frame,size:size,safeTop:screen.safeAreaInsets.top,
                        menu:NSStatusBar.system.thickness,shape:shape,airPods:airPods)
    }
    func reset(){displayID="";alignment="center";x=0;y=0}
}

struct PositionPane:View {
    @ObservedObject var settings:PositionSettings
    @AppStorage("standardSpaces") var standardSpaces=false
    var body:some View {
        let screen=settings.display?.frame ?? CGRect(x:0,y:0,width:1440,height:900)
        let result=settings.position.layout(on:screen,size:CGSize(width:198,height:36),
            safeTop:settings.display?.safeAreaInsets.top ?? 0,menu:NSStatusBar.system.thickness,shape:settings.shape,airPods:false)
        let preview=result.rect
        return VStack(alignment:.leading,spacing:14){
            Picker(L("Ekran"),selection:$settings.displayID){
                Text(L("Ana ekran")).tag("")
                ForEach(settings.displays.indices,id:\.self){i in
                    let d=settings.displays[i]
                    Text("\(i+1) · \(d.localizedName)").tag(settings.token(d))
                }
                if !settings.displayID.isEmpty && !settings.displays.contains(where:{settings.token($0)==settings.displayID}) {
                    Text(L("Bağlı değil · Ana ekran kullanılıyor")).tag(settings.displayID)
                }
            }
            GeometryReader { proxy in
                let w=proxy.size.width,h=proxy.size.height
                RoundedRectangle(cornerRadius:15).fill(LinearGradient(colors:[.indigo,.teal],startPoint:.topLeading,endPoint:.bottomTrailing))
                let drawnHeight=max(7,h*preview.height/screen.height)
                IslandOutline(radius:drawnHeight/2,dock:result.docked,drop:false)
                    .fill(Color.black).frame(width:w*198/screen.width,height:drawnHeight)
                    .position(x:w*(preview.midX-screen.minX)/screen.width,y:result.docked ? drawnHeight/2 : h*(screen.maxY-preview.midY)/screen.height)
            }.frame(height:135)
            Picker(L("Hizalama"),selection:$settings.alignment){
                Text(L("Sol")).tag("left");Text(L("Orta")).tag("center");Text(L("Sağ")).tag("right")
            }.pickerStyle(.segmented).onChange(of:settings.alignment){_ in settings.x=0}
            let extent=max(1,floor(screen.width/2-109))
            let low:Double=settings.alignment=="left" ? 0 : settings.alignment=="right" ? -extent*2 : -extent
            Slider(value:$settings.x,in:low...(low+extent*2),step:1){Text(L("Yatay")+" · \(Int(settings.x)) pt")}
            if settings.shape=="notch" {
                Label(L("Çentik ekranın üst kenarına sabit."),systemImage:"lock.fill").font(.callout)
            } else {
                Slider(value:$settings.y,in:0...max(1,floor(screen.height-478)),step:1){Text(L("Aşağı")+" · \(Int(settings.y)) pt")}
            }
            HStack {
                Button(L("Üst ortaya sıfırla")){settings.reset()}
#if !APP_STORE
                Text("Gökçeada 4.0 · " + settings.overlayStatus).font(.caption)
#endif
            }
#if !APP_STORE
            Toggle(L("Geçişlerde ekrana sabitle"), isOn:Binding(get:{!standardSpaces},set:{standardSpaces = !$0}))
            Text(L("Değişiklik Ada yeniden açıldığında uygulanır. Sabit katman desteklenmiyorsa standart pencere kullanılır.")).font(.caption).foregroundColor(.secondary)
#endif
        }
    }
}
