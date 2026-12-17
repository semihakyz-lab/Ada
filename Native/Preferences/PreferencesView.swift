import SwiftUI
import ApplicationServices

struct PreferencesView: View {
    @ObservedObject var keys: EjectKeyManager
    @ObservedObject var glass: GlassModel
    @ObservedObject var windows: WindowTilingManager
    @ObservedObject var tools: QuickTools
    @ObservedObject var login: LoginItem
    @AppStorage("ambient") var line=true
    @AppStorage("adaHaptics") var haptics=true
    @AppStorage("contextTools") var contextTools=false
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var preset=""
    @ObservedObject var placement:PositionSettings
    var body: some View {
        VStack(alignment:.leading,spacing:14){
            PreferencesHeader(toggle:keys.onToggle)
            Picker("",selection:$placement.section){
                Text("Genel").tag(2);Text("Görünüm").tag(0)
#if !APP_STORE
                Text("Pencereler").tag(1)
#endif
                Text("Kısayollar").tag(5);Text("Konum").tag(3);Text("Gizlilik").tag(4)
            }.pickerStyle(.segmented).labelsHidden()
            ScrollView {
                VStack(alignment:.leading,spacing:15){
                    if placement.section==5 {ShortcutsPane(keys:keys)} else if placement.section==0 {appearance} else if placement.section==2 {productivity} else if placement.section==3 {PositionPane(settings:placement)} else if placement.section==4 {PrivacyPane(tools:tools,keys:keys,windows:windows)} else {layouts}
                }.id(placement.section).transition(.opacity.combined(with:.offset(y:reduceMotion ? 0:6))).padding(5).frame(maxWidth:.infinity,alignment:.leading)
            }
        }.animation(reduceMotion ? nil : .easeOut(duration:0.21),value:placement.section).padding(.horizontal,22).padding(.vertical,16).frame(width:516,height:558)
        .background(MenuGlass(model:glass))
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .onAppear { login.refresh() }
        .onChange(of:placement.section){ _ in keys.cancel() }
        .onDisappear{ keys.cancel() }
    }
    private var appearance: some View {
        Group {
            Toggle("Gizliyken ince ışık çizgisi bırak",isOn:$line)
            Toggle("Trackpad titreşimi",isOn:$haptics)
            Divider()
            Picker("Yüzey",selection:$glass.mode){
                ForEach(GlassMode.allCases){mode in Text(mode.rawValue).tag(mode)}
            }
            Slider(value:$glass.intensity,in:0...1){Text("Bulanıklık")}
            Slider(value:$glass.edge,in:0...1){Text("Kenar ışığı")}
            Text("Ada ve genişlemeleri siyah kalır. Otomatik mod çentiksiz ekranlarda menüleri cam yapar.").font(.caption)

        }
    }
    private var layouts: some View {
        VStack(alignment:.leading,spacing:12){
#if !APP_STORE
            Toggle("Pencereyi Ada’ya sürükleyerek yerleştir",isOn:$windows.enabled)
                .onChange(of:windows.enabled){if $0 {windows.requestPermission()}}
            Slider(value:$windows.gap,in:0...16,step:1){Text("Boşluk  \(Int(windows.gap)) pt")}
            HStack {
                Button("Yan yana diz"){windows.arrange([.left,.right])}
                Button("Üç sütun"){windows.arrange([.first,.middle,.last])}
                Button("Geri al"){windows.undo()}
            }
            HStack{
                Button("⅔ + ⅓"){windows.arrange([.leftWide,.last])}
                Button("⅓ + ⅔"){windows.arrange([.first,.rightWide])}
                Button("Odak"){windows.arrange([.focus])}
                Button("Tam alan"){windows.arrange([.full])}
            }
            Divider()
            HStack{
                TextField("Düzen adı",text:$preset)
                Button("Yerleşimi kaydet"){windows.save(preset)}
            }
            Text(windows.status).foregroundColor(.secondary)
            ForEach(windows.names,id:\.self){name in
                HStack{Text(name);Spacer();Button("Uygula"){windows.restore(name)};Button("Sil"){windows.remove(name)}}
            }
#endif
        }
    }
    private var productivity: some View {
        VStack(alignment:.leading,spacing:12){
            VStack(alignment:.leading,spacing:4){
                Toggle("Oturum açıldığında Ada’yı başlat",isOn:Binding(get:{login.enabled},set:{login.set($0)}))
                if login.needsApproval {
                    Button("Giriş Öğeleri’nde onayla"){login.set(true)}
                }
                if !login.error.isEmpty {Text(login.error).font(.caption)}
            }
            Toggle("Uygulama açılınca ilgili aracı öne çıkar",isOn:$contextTools)
            Picker("Hava durumu",selection:Binding(get:{tools.city},set:{choice in
                guard choice.isEmpty || Consent.ask(choice+" için hava durumu alınsın mı?",Consent.weather) else{return}
                tools.city=choice;tools.refreshWeather()
            })){
                Text("Kapalı").tag("")
                ForEach(tools.cities.keys.sorted(),id:\.self){name in Text(name).tag(name)}
            }
            Text("Open-Meteo · Seçilen şehir için 30 dakikada bir güncellenir. Kapalı seçimi bağlantıyı durdurur.").font(.caption)
            Divider()
            Toggle("Eğlence modu",isOn:$tools.desktopFX)
            Text("Hava efektlerini Ada’nın bulunduğu ekrana yayar.").font(.caption).foregroundColor(.secondary)
            if tools.desktopFX {
                Picker("Ekran efekti",selection:$tools.fxMode){
                    ForEach(SkyMode.allCases,id:\.self){kind in Text(kind.rawValue).tag(kind)}
                }
                SkySliders(tools:tools)
                if reduceMotion {Text("Hareketi Azalt açıkken efektler sabit kalır.").font(.caption)}
                if tools.desktopMode == nil {
                    Text(tools.city.isEmpty ? "Güncel hava için şehir seç veya hazır bir efekt dene." : "Güncel hava verisi bekleniyor.").font(.caption)
                }
                Text("Karı imleçle süpür veya pencereyi salla. Dock ve masaüstü simgeleri için mevcut Erişilebilirlik izni kullanılır. Pencere konumları yalnızca bellekte kullanılır.").font(.caption)
            }
#if !APP_STORE
            DisclosureGroup("Özel komutlar") {
            VStack(alignment:.leading,spacing:8){
            Text("Örneğin, görselleri topluca dönüştürmek için kendi hazırladığın bir dosyayı ekle. Araçlar → Otomasyonlar bölümünden çalıştırabilirsin.").font(.caption)
            Button("Komut dosyası ekle…"){tools.addScript()}
            Text("Yalnızca güvendiğin dosyaları ekle. Komutlar düğmeye bastığında hesabının yetkileriyle çalışır.").font(.caption)
            ForEach(tools.scripts,id:\.self){path in
                HStack{Text(URL(fileURLWithPath:path).lastPathComponent).help(path);Spacer()
                    Button("Kaldır"){tools.scripts.removeAll{$0==path};tools.saveScripts()}}
            }
            }.padding(.top,6)
            }
#endif
            Text(tools.result).foregroundColor(.secondary)
        }
    }
}
