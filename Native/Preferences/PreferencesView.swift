import SwiftUI
import ApplicationServices

struct PreferencesView: View {
    @ObservedObject var keys: EjectKeyManager
    @ObservedObject var glass: GlassModel
    @ObservedObject var windows: WindowTilingManager
    @ObservedObject var tools: QuickTools
    @ObservedObject var login: LoginItem
    @AppStorage("ada.language") var language="system"
    @AppStorage("adaSounds") var sounds=true
    @AppStorage("ambient") var line=true
    @AppStorage("adaHaptics") var haptics=true
    @AppStorage("contextTools") var contextTools=false
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var preset=""
    @ObservedObject var placement:PositionSettings
    @State private var search=""
    private var categories:[(Int,String,String)] {
        var rows=[(2,L("Genel"),"gearshape"),(0,L("Görünüm"),"paintpalette"),(5,L("Kısayollar"),"keyboard"),(3,L("Konum"),"display"),(4,L("Gizlilik"),"hand.raised"),(6,L("Eğlence modu"),"cloud.snow")]
        #if !APP_STORE
        rows.insert((1,L("Pencereler"),"rectangle.split.2x1"),at:2)
        #endif
        return rows.filter{search.isEmpty || $0.1.localizedCaseInsensitiveContains(search)}
    }
    private var sidebar:some View {
        VStack(alignment:.leading){
            TextField(L("Ayar ara"),text:$search).textFieldStyle(.roundedBorder).padding(.bottom,8)
            ForEach(categories,id:\.0){item in
                Button{placement.section=item.0}label:{
                    HStack{Image(systemName:item.2).frame(width:23,height:23).background(Color.mint.opacity(0.18),in:RoundedRectangle(cornerRadius:6));Text(item.1);Spacer()}
                        .padding(6).background(placement.section==item.0 ? Color.accentColor.opacity(0.48):Color.clear,in:RoundedRectangle(cornerRadius:8))
                }.buttonStyle(.plain)
            }
            if categories.isEmpty {Text(L("Kategori bulunamadı")).font(.caption)}
            Spacer()
        }.padding(10)
    }
    @ViewBuilder private var details:some View {
        switch placement.section {
        case 0:appearance
        case 1:layouts
        case 2:productivity
        case 3:PositionPane(settings:placement)
        case 4:PrivacyPane(tools:tools,keys:keys,windows:windows)
        case 5:ShortcutsPane(keys:keys);FavoritesPane()
        default:fun
        }
    }
    private var fun:some View {
        VStack(alignment:.leading,spacing:12){
            Toggle(L("Eğlence modu"),isOn:$tools.desktopFX)
            Picker(L("Hava"),selection:$tools.fxMode){ForEach(SkyMode.allCases,id:\.self){Text(L($0.rawValue)).tag($0)}}
            SkySliders(tools:tools)
            IconAccessStatus()
            PlayControls()
        }
    }
    var body: some View {
        VStack(spacing:8){
            if #available(macOS 13,*) {
                NavigationSplitView { sidebar.navigationSplitViewColumnWidth(192) } detail:{
                    Form {details}.formStyle(.grouped).id(placement.section)
                }.navigationSplitViewStyle(.balanced)
            } else {
                HStack{sidebar.frame(width:194);Divider();ScrollView{details.padding(12)}}
            }
        }.frame(minWidth:680,minHeight:510)

        .environment(\.locale,Locale(identifier:AdaLanguage.selected))
        .id(language)
        .onChange(of:placement.section){_ in keys.cancel()}.onDisappear{keys.cancel()}
    }
    private var appearance: some View {
        Group {
            Toggle(L("Gizliyken ince ışık çizgisi bırak"),isOn:$line)
            Toggle(L("Trackpad titreşimi"),isOn:$haptics)
            Toggle(L("Kısa arayüz sesleri"),isOn:$sounds)
            Divider()
            Picker(L("Yüzey"),selection:$glass.mode){
                ForEach(GlassMode.allCases){mode in Text(L(mode.rawValue)).tag(mode)}
            }
            Slider(value:$glass.intensity,in:0...1){Text(L("Bulanıklık"))}
            Slider(value:$glass.edge,in:0...1){Text(L("Kenar ışığı"))}
            Text(L("Ada ve genişlemeleri siyah kalır. Otomatik mod çentiksiz ekranlarda menüleri cam yapar.")).font(.caption)

        }
    }
    private var layouts: some View {
        VStack(alignment:.leading,spacing:12){
#if !APP_STORE
            Toggle(L("Pencereyi Ada’ya sürükleyerek yerleştir"),isOn:$windows.enabled)
                .onChange(of:windows.enabled){if $0 {windows.requestPermission()}}

            HStack {
                Button(L("Tüm yerleşimler")){windows.showLayouts()}
                Button("2 × 2"){windows.grid()}
                Button(L("Üç sütun")){windows.arrange([.first,.middle,.last])}
            }
            HStack{
                Button("⅔ + ⅓"){windows.arrange([.leftWide,.last])}
                Button("⅓ + ⅔"){windows.arrange([.first,.rightWide])}
                Button(L("Odak")){windows.arrange([.focus])}
                Button(L("Tam alan")){windows.arrange([.full])}
            }
            Divider()
            HStack{
                TextField(L("Düzen adı"),text:$preset)
                Button(L("Yerleşimi kaydet")){windows.save(preset)}
            }
            Text(windows.status).foregroundColor(.secondary)
            ForEach(windows.names,id:\.self){name in
                HStack{Text(name);Spacer();Button(L("Uygula")){windows.restore(name)};Button(L("Sil")){windows.remove(name)}}
            }
#endif
        }
    }
    private var productivity: some View {
        VStack(alignment:.leading,spacing:12){
            Picker(L("Dil"),selection:$language){
                Text(L("Sistem dili")).tag("system")
                ForEach(AdaLanguage.choices,id:\.0){item in Text(verbatim:item.1).tag(item.0)}
            }
            if AdaLanguage.selected != AdaLanguage.launchCode {
                Text(L("Uygulanacak dil Ada yeniden açıldığında değişir.")).font(.caption)
                Button(L("Çık ve Yeniden Aç")){ScreenAccess.shared.reopen()}
            }
            VStack(alignment:.leading,spacing:4){
                Toggle(L("Oturum açıldığında Ada’yı başlat"),isOn:Binding(get:{login.enabled},set:{login.set($0)}))
                if login.needsApproval {
                    Button(L("Giriş Öğeleri’nde onayla")){login.set(true)}
                }
                if !login.error.isEmpty {Text(login.error).font(.caption)}
            }
            Toggle(L("Uygulama açılınca ilgili aracı öne çıkar"),isOn:$contextTools)
            Picker(L("Hava durumu"),selection:Binding(get:{tools.city},set:{choice in
                guard choice.isEmpty || Consent.ask(choice+L(" için hava durumu alınsın mı?"),Consent.weather) else{return}
                tools.city=choice;tools.refreshWeather()
            })){
                Text(L("Kapalı")).tag("")
                ForEach(tools.cities.keys.sorted(),id:\.self){name in Text(L(name)).tag(name)}
            }
            Text(L("Open-Meteo · Seçilen şehir için 30 dakikada bir güncellenir. Kapalı seçimi bağlantıyı durdurur.")).font(.caption)
            Divider()
#if !APP_STORE
            DisclosureGroup(L("Özel komutlar")) {
            VStack(alignment:.leading,spacing:8){
            Text(L("Örneğin, görselleri topluca dönüştürmek için kendi hazırladığın bir dosyayı ekle. Araçlar → Otomasyonlar bölümünden çalıştırabilirsin.")).font(.caption)
            Button(L("Komut dosyası ekle…")){tools.addScript()}
            Text(L("Yalnızca güvendiğin dosyaları ekle. Komutlar düğmeye bastığında hesabının yetkileriyle çalışır.")).font(.caption)
            ForEach(tools.scripts,id:\.self){path in
                HStack{Text(URL(fileURLWithPath:path).lastPathComponent).help(path);Spacer()
                    Button(L("Kaldır")){tools.scripts.removeAll{$0==path};tools.saveScripts()}}
            }
            }.padding(.top,6)
            }
#endif
            Text(tools.result).foregroundColor(.secondary)
        }
    }
}
