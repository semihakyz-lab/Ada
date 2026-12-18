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
    @discardableResult func authorize()->Bool {
        refresh()
        if allowed {return true}
        guard !restart,Consent.ask("Ekran Kaydı","Metin yakalama, büyüteç ve kontrast yalnızca gerekli pikselleri okur. Video kaydı ayrıca Başlat düğmesiyle başlar. Görüntüler bir sunucuya gönderilmez.") else{return false}
        let granted=CGRequestScreenCaptureAccess()
        refresh();restart=granted && !allowed
        if !granted,let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"){NSWorkspace.shared.open(url)}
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
                if !access.allowed && !access.restart {Button("İzni denetle"){access.authorize()}}
                Button("Çık ve Yeniden Aç"){access.reopen()}
            }
        }.onAppear{access.refresh()}
    }
}
