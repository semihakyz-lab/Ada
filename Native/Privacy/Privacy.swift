import ApplicationServices
import CoreBluetooth
import SwiftUI
import AppKit

enum Consent {
    static func ask(_ title:String,_ detail:String)->Bool {
        let a=NSAlert()
        a.messageText=title
        a.informativeText=detail
        a.addButton(withTitle:"Vazgeç")
        a.addButton(withTitle:"İzin ver")
        NSApp.activate(ignoringOtherApps:true)
        return a.runModal() == .alertSecondButtonReturn
    }
    static let weather="Seçtiğin şehrin sabit koordinatları şimdi, Ada açıldığında ve 30 dakikada bir api.open-meteo.com adresine HTTPS ile gönderilir. Sunucu IP adresini görür. GPS, pano ve notlar gönderilmez. Şehir seçimini Kapalı yaparak durdurabilirsin."
    static let rates="Güncel referans kurlarını almak için www.ecb.europa.eu adresine tek HTTPS isteği gönderilir. Sunucu IP adresini görür. Hesaplama ve pano içeriğin gönderilmez."
}

// No shared cookies, cache, credentials or redirection to another destination.
final class DirectHTTPS:NSObject,URLSessionTaskDelegate {
    static let session:URLSession = {
        let c=URLSessionConfiguration.ephemeral
        c.httpShouldSetCookies=false
        c.httpCookieStorage=nil
        c.urlCredentialStorage=nil
        c.urlCache=nil
        c.timeoutIntervalForResource=20
        return URLSession(configuration:c,delegate:DirectHTTPS(),delegateQueue:nil)
    }()
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void){completionHandler(nil)}
}

struct PrivacyPane:View {
    @ObservedObject var tools:QuickTools
    @ObservedObject var keys:EjectKeyManager
    @ObservedObject var windows:WindowTilingManager
    @AppStorage("allowContrast") var contrast=false
    @AppStorage("pixelLens") var pixelLens=false
    @AppStorage("allowMedia") var media=false
    @AppStorage("allowHeadset") var audio=false
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            Text("Ağ bağlantıları").font(.headline)
            Text("Analiz ve takip yok. Hava, kurlar ve Gemini ayrı onay ister.")
            Text(Consent.weather).font(.caption)
            if !tools.city.isEmpty {
                Button("Hava durumunu kapat · "+tools.city){tools.city="";tools.refreshWeather()}
            }
            Text(Consent.rates).font(.caption)
            #if !APP_STORE
            Text("Güncellemeler · Menüden onay verdiğinde GitHub son sürümü bildirir. İndirme ayrıca onaylanır. GitHub IP adresini görür.").font(.caption)
            #endif
            Text("Gemini · Her gönderimde yalnızca yazdığın metin ve tek kullanımlık giriş alanındaki API anahtarı Google’a iletilir.").font(.caption)
            Toggle("HEX büyüteci · Seçim sırasında tek ekran karesi",isOn:$pixelLens)
            Divider()
            Text("İzinler ve kullanım amaçları").font(.headline)
            Toggle("Bluetooth · Kulaklık durumunu izle",isOn:Binding(get:{audio},set:{value in
                if !value || CBManager.authorization != .notDetermined || Consent.ask("Bluetooth erişimi açılsın mı?","Eşleşmiş kulaklıkların bağlantısı izlenir. Doğrudan sürümde pil bilgisi için cihaz özellikleri ve yerel Bluetooth raporu okunur.") {
                    audio=value
                    if value {
                        DispatchQueue.main.async {NotificationCenter.default.post(name:Notification.Name("AdaNative"),object:"enableBluetooth")}
                    }
                }
            }))
            #if !APP_STORE
            Toggle("Otomasyon · Üzerine gelince medya bilgisi ve kontrolü",isOn:$media)
            Text("Açık oynatıcılar ve desteklenen tarayıcının etkin sekmesindeki video sorgulanır. macOS her uygulama için izin isteyebilir.").font(.caption)
            Toggle("Ekran Kaydı · Cam kontrastını otomatik ayarla",isOn:Binding(get:{contrast},set:{ enabled in
                if !enabled {contrast=false;return}
                if CGPreflightScreenCaptureAccess(){contrast=true;return}
                guard Consent.ask("Arka plan parlaklığı ölçülsün mü?","Menü açıkken iki saniyede bir Ada altından 48 × 12 puanlık alan okunur. Görüntü diske yazılmaz. Bu ayarı kapatarak durdurabilirsin.") else{return}
                contrast=CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess()
            }))
            if !AXIsProcessTrusted() {
                Button("Erişilebilirlik izni ver"){windows.requestPermission()}
            }
            if keys.binding == .eject && !keys.inputAllowed {
                Button("Eject için Giriş İzleme’yi aç"){keys.enableHardware()}
            }
            Text("Giriş İzleme · Yalnızca fiziksel Eject sinyali. Erişilebilirlik · Pencereleri taşıma, eğlence modunda Dock ve masaüstü simgelerinin konumu ile tam ekran durumu, Eject ve sistem medya tuşları. Ekran Kaydı · Alan seçerek görüntü alma ve yerel OCR.").font(.caption)
            #endif
            Text("Pano · Pano’yu etkinleştirdiğinde son kopyaları tutar. Anahtar Zinciri · Yerel şifreleme anahtarını korur. Renk seçici · Sistem damlalığı seçilen rengi iletir. HEX büyüteci tek kareyi seçim bitene kadar bellekte tutar.")
            Text("Kamera · Ayna açıkken canlı görüntü. Takvim · Önümüzdeki 24 saatteki toplantı bağlantıları. AirDrop ve bağlantılar yalnızca sen başlatınca açılır.")
            Text("macOS izinlerini Sistem Ayarları → Gizlilik ve Güvenlik bölümünden geri alabilirsin.").font(.caption)
            Button("Kurulum sözleşmesini oku"){
                if let url=Bundle.main.url(forResource:"Sozlesme",withExtension:"txt"){NSWorkspace.shared.open(url)}
            }
        }.font(.callout)
    }
}
