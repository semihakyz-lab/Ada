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
    @State private var search=""
    private var categories:[(Int,String,String)] {
        var rows=[(2,"Genel","gearshape"),(0,"Görünüm","paintpalette"),(5,"Kısayollar","keyboard"),(3,"Konum","display"),(4,"Gizlilik","hand.raised"),(6,"Eğlence modu","cloud.snow")]
        #if !APP_STORE
        rows.insert((1,"Pencereler","rectangle.split.2x1"),at:2)
        #endif
        return rows.filter{search.isEmpty || $0.1.localizedCaseInsensitiveContains(search)}
    }
    private var sidebar:some View {
        VStack(alignment:.leading){
            TextField("Ayar ara",text:$search).textFieldStyle(.roundedBorder).padding(.bottom,8)
            ForEach(categories,id:\.0){item in
                Button{placement.section=item.0}label:{
                    HStack{Image(systemName:item.2).frame(width:23,height:23).background(Color.mint.opacity(0.18),in:RoundedRectangle(cornerRadius:6));Text(item.1);Spacer()}
                        .padding(6).background(placement.section==item.0 ? Color.accentColor.opacity(0.48):Color.clear,in:RoundedRectangle(cornerRadius:8))
                }.buttonStyle(.plain)
            }
            if categories.isEmpty {Text("Kategori bulunamadı").font(.caption)}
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
            Toggle("Eğlence modu",isOn:$tools.desktopFX)
            Picker("Hava",selection:$tools.fxMode){ForEach(SkyMode.allCases,id:\.self){Text($0.rawValue).tag($0)}}
            SkySliders(tools:tools)
            IconAccessStatus()
            PlayControls()
        }
    }
    var body: some View {
        VStack(spacing:8){
            PreferencesHeader(toggle:keys.onToggle)
            if #available(macOS 13,*) {
                NavigationSplitView { sidebar.navigationSplitViewColumnWidth(192) } detail:{
                    Form {details}.formStyle(.grouped).id(placement.section)
                }.navigationSplitViewStyle(.balanced)
            } else {
                HStack{sidebar.frame(width:194);Divider();ScrollView{details.padding(12)}}
            }
        }.padding(16).frame(width:748,height:600).background(MenuGlass(model:glass)).ignoresSafeArea()
        .preferredColorScheme(.dark).onAppear{login.refresh()}
        .onChange(of:placement.section){_ in keys.cancel()}.onDisappear{keys.cancel()}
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
                Button("2 × 2"){windows.grid()}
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
