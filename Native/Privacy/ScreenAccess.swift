import AppKit
import SwiftUI
import CoreGraphics

final class ScreenAccess:ObservableObject {
    static let shared=ScreenAccess()
    @Published var allowed=CGPreflightScreenCaptureAccess()
    @Published var restart=false
    func refresh(){
        let current=CGPreflightScreenCaptureAccess()
        if current != allowed {allowed=current}
        if allowed && restart {restart=false}
    }
    @discardableResult func authorize(explicit:Bool=false)->Bool {
        refresh()
        if allowed {return true}
        let defaults=UserDefaults.standard
        let key="permission.screen.requested"
        if !explicit {
            if restart {
                let alert=NSAlert()
                alert.messageText=L("Ekran kaydı için Ada’yı yeniden aç")
                alert.addButton(withTitle:L("Daha sonra"))
                alert.addButton(withTitle:L("Yeniden aç"))
                if alert.runModal() == .alertSecondButtonReturn {reopen()}
                return false
            }
            guard Consent.ask(L("Ekran ve sistem sesi kaydı"),L("Ada seçtiğin ekranı veya pencereyi kaydetmek ve tek kare yakalamak için ekran erişimi kullanır. Gizlilik ve Güvenlik → Ekran ve Sistem Sesi Kaydı bölümünde Ada’yı aç. Zaten açıksa Ada’yı yeniden başlat.")) else{return false}
        }
        let alreadyRequested=defaults.bool(forKey:key)
        if !alreadyRequested {
            defaults.set(true,forKey:key)
            let granted=CGRequestScreenCaptureAccess()
            refresh();restart=granted && !allowed
        }
        if !allowed && !restart && (explicit || alreadyRequested),let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"){NSWorkspace.shared.open(url)}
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
                Label(L("Ekran Kaydı"),systemImage:"rectangle.dashed.badge.record")
                Spacer()
                if access.allowed {Image(systemName:"checkmark.circle.fill").foregroundColor(.green)}
                Text(access.allowed ? L("Verildi"):access.restart ? L("Yeniden Başlatma Gerekli"):L("Eksik")).font(.caption).foregroundColor(access.allowed ? .mint:.orange)
            }
            Text(L("Metin yakalama, ekran görüntüsü, renk büyüteci ve isteğe bağlı video kaydı.")).font(.caption).foregroundColor(.secondary)
            Toggle(L("Cam kontrastını otomatik ayarla"),isOn:Binding(get:{contrast && access.allowed},set:{on in contrast=on && access.authorize()}))
            HStack{
                if !access.allowed && !access.restart {Button(L("Sistem Ayarları")){access.authorize(explicit:true)}}
                Button(L("Çık ve Yeniden Aç")){access.reopen()}
            }
        }
    }
}
