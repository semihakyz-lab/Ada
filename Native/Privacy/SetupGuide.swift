import SwiftUI
import ApplicationServices
import CoreBluetooth
import EventKit
import AVFoundation

enum SetupGuide {
    private static var window:NSWindow?
    static func open(first:Bool=false){
        let prefs=UserDefaults.standard
        guard !first || !prefs.bool(forKey:"guide.presented") else{return}
        if window==nil {
            let w=NSWindow(contentRect:NSRect(x:0,y:0,width:630,height:575),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            w.title="Ada’yı ayarla";w.isReleasedWhenClosed=false
            w.contentView=NSHostingView(rootView:SetupPages{[weak w] in w?.close()})
            w.center();window=w
        }
        NSApp.activate(ignoringOtherApps:true)
        window?.makeKeyAndOrderFront(nil)
        prefs.set(true,forKey:"guide.presented")
    }
}

private struct SetupPages:View {
    var finish:()->Void
    @State private var page=0
    @State private var revision=0
    private func changed(){DispatchQueue.main.async{revision+=1}}
    private func av(_ kind:AVMediaType)->String {
        switch AVCaptureDevice.authorizationStatus(for:kind) {
        case .denied:return "Reddedildi"
        case .restricted:return "Kısıtlı"
        default:return "İzin ver"
        }
    }
    @ObservedObject private var screen=ScreenAccess.shared
    @AppStorage("allowMedia") private var media=false
    @AppStorage("allowHeadset") private var audio=false
    @AppStorage("agenda") private var agenda=false
    @AppStorage("clipboardOptIn") private var opted=false
    @AppStorage("paused") private var paused=false
    @Environment(\.accessibilityReduceMotion) private var reduced
    private func settings(_ key:String){
        if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_"+key){NSWorkspace.shared.open(url)}
    }
    private func event(_ name:String){NotificationCenter.default.post(name:Notification.Name("AdaNative"),object:name)}
    private func row(_ symbol:String,_ title:String,_ info:String,_ enabled:Bool,_ action:String="İzin ver",_ run:@escaping()->Void)->some View {
        HStack(spacing:14){
            Image(systemName:symbol).font(.title2).foregroundColor(.accentColor).frame(width:30)
            VStack(alignment:.leading,spacing:4){Text(title).bold();Text(info).font(.callout).foregroundColor(.secondary).fixedSize(horizontal:false,vertical:true)}
            Spacer()
            if enabled {Image(systemName:"checkmark.circle.fill").foregroundColor(.green).accessibilityLabel("Etkin")}
            else {Button(action,action:run)}
        }.padding(12).background(.quaternary,in:RoundedRectangle(cornerRadius:12))
    }
    @ViewBuilder private var desktop:some View {
        #if !APP_STORE
        row("rectangle.split.2x1","Erişilebilirlik","Pencereleri yerleştirir. Dock ve masaüstü simgelerinin konumunu okur.",AXIsProcessTrusted(),"Ayarları aç"){
            if !AXIsProcessTrusted(){
                if !UserDefaults.standard.bool(forKey:"guide.ax") {
                    UserDefaults.standard.set(true,forKey:"guide.ax")
                    _=AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
                }else{settings("Accessibility")}
            }
        }
        row("eject","Giriş İzleme","Fiziksel Eject tuşunu algılar. Yazdıklarını kaydetmez.",CGPreflightListenEventAccess(),"Ayarları aç"){
            if !UserDefaults.standard.bool(forKey:"guide.input") && !CGPreflightListenEventAccess(){
                UserDefaults.standard.set(true,forKey:"guide.input")
                _=CGRequestListenEventAccess()
            }else{settings("ListenEvent")}
        }
        #endif
        row("record.circle","Ekran ve sistem sesi kaydı","OCR, alan görüntüsü ve isteğe bağlı video kaydı. Ada’ya izin ver. ChatGPT için çıkan istek ayrıdır.",screen.allowed,screen.restart ? "Yeniden aç":"Ayarla"){
            if screen.restart {screen.reopen()}else{screen.authorize(explicit:true)}
        }
        row("mic","Mikrofon","Yalnızca kayıtta mikrofonu seçtiğinde sesini ekler.",AVCaptureDevice.authorizationStatus(for:.audio) == .authorized,av(.audio)){
            if AVCaptureDevice.authorizationStatus(for:.audio) == .notDetermined {AVCaptureDevice.requestAccess(for:.audio){_ in changed()}}else{settings("Microphone")}
        }
    }
    @ViewBuilder private var devices:some View {
        row("headphones","Bluetooth","Kulaklık bağlantısını ve pil düzeyini takip eder.",audio && CBManager.authorization == .allowedAlways,CBManager.authorization == .denied ? "Reddedildi":CBManager.authorization == .restricted ? "Kısıtlı":"Etkinleştir"){
            if CBManager.authorization == .denied || CBManager.authorization == .restricted {settings("BluetoothAlways")}
            else {audio=true;event("enableBluetooth")}
        }
        row("video","Kamera","Ayna modunda yerel önizleme gösterir.",AVCaptureDevice.authorizationStatus(for:.video) == .authorized,av(.video)){
            if AVCaptureDevice.authorizationStatus(for:.video) == .notDetermined {AVCaptureDevice.requestAccess(for:.video){_ in changed()}}else{settings("Camera")}
        }
        let calendar=EKEventStore.authorizationStatus(for:.event)
        row("calendar","Takvim","Sıradaki toplantıyı ve katılım bağlantısını gösterir.",agenda && calendar == .authorized,calendar == .denied ? "Reddedildi":calendar == .restricted ? "Kısıtlı":"Etkinleştir"){
            if calendar == .denied || calendar == .restricted {settings("Calendars")}else{event("setupAgenda")}
        }
        #if !APP_STORE
        row("play.rectangle","Otomasyon tercihi","Medya kontrolünü açar. macOS açık oynatıcı ve tarayıcılar için ayrı ayrı onay isteyebilir.",media,"Etkinleştir"){media=true;event("setupMedia")}
        #endif
    }
    private var data:some View {
        VStack(alignment:.leading,spacing:10){
            row("doc.on.clipboard","Pano geçmişi","Yeni kopyaları yerel olarak saklar. İşaretlenmemiş parolalar da kaydedilebilir. Pano’daki Aktif anahtarıyla durdur.",opted && !paused,"Etkinleştir"){event("setupBoard")}
            row("folder","Belgeler","Videolar Belgeler → Ada → Ekran kaydı içine yazılır. macOS ilk erişimde onay isteyebilir.",false,"Klasörü hazırla"){
                do {
                    let fm=FileManager.default
                    let root=try fm.url(for:.documentDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
                    let dest=root.appendingPathComponent("Ada/Ekran kaydı",isDirectory:true)
                    try fm.createDirectory(at:dest,withIntermediateDirectories:true)
                    NSWorkspace.shared.open(dest)
                } catch {settings("FilesAndFolders")}
            }
            Text("Şifreli pano arşivi Anahtar Zinciri kullanır. Hava durumu ve güncelleme denetimi internet bağlantısı için ayrıca onay ister.").font(.callout)
            Text("İzin açık göründüğü halde çalışmıyorsa Ada’yı yeniden aç. Sistem Ayarları’nda eski kopya kayıtlıysa aşağıdaki uygulamayı seç.").font(.callout)
            Button(Bundle.main.bundlePath){NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])}.buttonStyle(.link)
            Button("Ada’dan çık ve yeniden aç"){screen.reopen()}
        }
    }
    var body:some View{
        VStack(alignment:.leading,spacing:14){
            HStack{Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:48,height:48)
                Text(["Masaüstünü düzenle","Aygıtlar ve toplantılar","Verilerini yönet"][page]).font(.title.bold())
                Spacer();Text("\(page+1) / 3").foregroundColor(.secondary)}
            Text("Tüm izinler isteğe bağlı. Daha sonra Ada → Tercihler → Gizlilik veya Sistem Ayarları → Gizlilik ve Güvenlik’ten değiştirebilirsin.").fixedSize(horizontal:false,vertical:true)
            ScrollView{
                Group {
                    VStack(alignment:.leading,spacing:10){
                        if page==0 {desktop}else if page==1 {devices}else{data}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }.id(revision).id(page)
            Divider()
            HStack{
                Button("Daha sonra",action:finish)
                Spacer()
                if page>0 {Button("Geri"){page-=1}}
                Button(page==2 ? "Bitti":"Devam et"){if page<2 {page+=1}else{finish()}}.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }.padding(24).frame(width:630,height:575).animation(reduced ? nil:.easeOut(duration:0.2),value:page)
        .onAppear{screen.refresh()}
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)){_ in changed()}
        .onReceive(NotificationCenter.default.publisher(for:Notification.Name("AdaPermissionChanged"))){_ in changed()}
        .onReceive(NotificationCenter.default.publisher(for:NSWindow.willCloseNotification)){note in
            if (note.object as? NSWindow)?.title=="Ada’yı ayarla" {page=0}
        }
    }
}
