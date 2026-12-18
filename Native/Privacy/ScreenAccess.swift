import AppKit
import SwiftUI
import CoreGraphics

final class ScreenAccess:ObservableObject {
    static let shared=ScreenAccess()
    @Published var allowed=CGPreflightScreenCaptureAccess()
    @Published var restart=false
    func refresh(){
        allowed=CGPreflightScreenCaptureAccess()
        if allowed {restart=false}
    }
    @discardableResult func authorize(explicit:Bool=false)->Bool {
        refresh()
        if allowed {return true}
        let defaults=UserDefaults.standard
        let key="permission.screen.requested"
        if !explicit {
            guard !defaults.bool(forKey:key) else{return false}
            guard Consent.ask("Ekran ve sistem sesi kaydı","Metin yakalama ve ekran görüntüsü tek kare okur. Video yalnızca kaydı başlattığında alınır. İzni Tercihler → Gizlilik’ten yönetebilirsin.") else{return false}
        }
        if !defaults.bool(forKey:key) {
            defaults.set(true,forKey:key)
            let granted=CGRequestScreenCaptureAccess()
            refresh();restart=granted && !allowed
        }
        if !allowed && !restart,let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"){NSWorkspace.shared.open(url)}
        return allowed
    }
    func reopen(){
        let config=NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance=true
        NSWorkspace.shared.openApplication(at:Bundle.main.bundleURL,configuration:config){ app,error in
            if app != nil && error==nil {DispatchQueue.main.async {NSApp.terminate(nil)}}
        }
    }
}
struct ScreenAccessRow:View {
    @ObservedObject var access=ScreenAccess.shared
    @AppStorage("allowContrast") var contrast=false
    var body:some View{
        VStack(alignment:.leading,spacing:8){
            HStack{
                Label("Ekran Kaydı",systemImage:"rectangle.dashed.badge.record")
                Spacer()
                Text(access.allowed ? "Verildi":access.restart ? "Yeniden Başlatma Gerekli":"Eksik").font(.caption).foregroundColor(access.allowed ? .mint:.orange)
            }
            Text("Metin yakalama, ekran görüntüsü, renk büyüteci ve isteğe bağlı video kaydı.").font(.caption).foregroundColor(.secondary)
            Toggle("Cam kontrastını otomatik ayarla",isOn:Binding(get:{contrast && access.allowed},set:{on in contrast=on && access.authorize()}))
            HStack{
                if !access.allowed && !access.restart {Button("Sistem Ayarları"){access.authorize(explicit:true)}}
                Button("Çık ve Yeniden Aç"){access.reopen()}
            }
        }.onAppear{access.refresh()}
    }
}
