import ApplicationServices
import CoreBluetooth
import SwiftUI
import AppKit

enum Consent {
    static func ask(_ title:String,_ detail:String)->Bool {
        let a=NSAlert()
        a.messageText=title
        a.informativeText=detail
        a.addButton(withTitle:L("Vazgeç"))
        a.addButton(withTitle:L("İzin ver"))
        NSApp.activate(ignoringOtherApps:true)
        return a.runModal() == .alertSecondButtonReturn
    }
    static let weather=L("Seçtiğin şehrin sabit koordinatları şimdi, Ada açıldığında ve 30 dakikada bir api.open-meteo.com adresine HTTPS ile gönderilir. Sunucu IP adresini görür. GPS, pano ve notlar gönderilmez. Şehir seçimini Kapalı yaparak durdurabilirsin.")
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
    @AppStorage("nearbyCase") var nearby=false
    @AppStorage("allowHeadset") var audio=false
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            Button(L("İzin kurulumunu aç")){SetupGuide.open()}
            Text(L("Ağ bağlantıları")).font(.headline)
            Text(L("Analiz ve takip yok. Hava durumu yalnızca şehir seçtiğinde bağlanır."))
            Text(Consent.weather).font(.caption)
            if !tools.city.isEmpty {
                Button(L("Hava durumunu kapat · ")+tools.city){tools.city="";tools.refreshWeather()}
            }
            #if !APP_STORE
            Text(L("Güncellemeler · Menüden onay verdiğinde GitHub son sürümü bildirir. İndirme ayrıca onaylanır. GitHub IP adresini görür.")).font(.caption)
            #endif
            Toggle(L("HEX büyüteci · Seçim sırasında tek ekran karesi"),isOn:$pixelLens)
            Divider()
            Text(L("İzinler ve kullanım amaçları")).font(.headline)
            Toggle(L("Bluetooth · Kulaklık durumunu izle"),isOn:Binding(get:{audio},set:{value in
                if !value || CBManager.authorization != .notDetermined || Consent.ask(L("Bluetooth erişimi açılsın mı?"),L("Eşleşmiş kulaklıkların bağlantısı izlenir. Doğrudan sürümde pil bilgisi için cihaz özellikleri ve yerel Bluetooth raporu okunur.")) {
                    audio=value
                    if value {
                        DispatchQueue.main.async {NotificationCenter.default.post(name:Notification.Name("AdaNative"),object:"enableBluetooth")}
                    }
                }
            }))
            #if !APP_STORE
            Toggle(L("Yakındaki kulaklık kutularını izle"),isOn:$nearby).disabled(!audio)
                .onChange(of:nearby){_ in NotificationCenter.default.post(name:Notification.Name("AdaNative"),object:"syncCase")}
            Text(L("Sürekli Bluetooth taraması ek güç tüketir. Yakındaki başka bir kutunun yaklaşık değeri görünebilir.")).font(.caption)
            Toggle(L("Otomasyon · Üzerine gelince medya bilgisi ve kontrolü"),isOn:$media)
            Text(L("Açık oynatıcılar ve desteklenen tarayıcının etkin sekmesindeki video sorgulanır. macOS her uygulama için izin isteyebilir.")).font(.caption)
            #endif
            ScreenAccessRow()
            #if !APP_STORE
            if !AXIsProcessTrusted() && !keys.axAllowed {
                Button(L("Erişilebilirlik izni ver")){windows.requestPermission()}
            }
            if keys.binding == .eject && !keys.inputAllowed {
                Button(L("Eject için Giriş İzleme’yi aç")){keys.enableHardware()}
            }
            Text(L("Giriş İzleme · Yalnızca fiziksel Eject sinyali. Erişilebilirlik · Pencereleri taşıma, eğlence modunda Dock ve masaüstü simgelerinin konumu ile tam ekran durumu, Eject ve sistem medya tuşları. Ekran Kaydı · Alan seçerek görüntü alma ve yerel OCR.")).font(.caption)
            #endif
            Text(L("Pano · Pano’yu etkinleştirdiğinde son kopyaları tutar. Anahtar Zinciri · Yerel şifreleme anahtarını korur. Renk seçici · Sistem damlalığı seçilen rengi iletir. HEX büyüteci tek kareyi seçim bitene kadar bellekte tutar."))
            Text(L("Kamera · Ayna açıkken canlı görüntü. Takvim · Önümüzdeki 24 saatteki toplantı bağlantıları. AirDrop ve bağlantılar yalnızca sen başlatınca açılır."))
            Text(L("macOS izinlerini Sistem Ayarları → Gizlilik ve Güvenlik bölümünden geri alabilirsin.")).font(.caption)
            Button(L("Kurulum sözleşmesini oku")){
                if let url=Bundle.main.url(forResource:"Sozlesme",withExtension:"txt"){NSWorkspace.shared.open(url)}
            }
        }.font(.callout)
    }
}
