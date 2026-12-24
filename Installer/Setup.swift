import SwiftUI
import CryptoKit

private let destination=Destination(home:FileManager.default.homeDirectoryForCurrentUser,system:URL(fileURLWithPath:"/Applications"))
private let terms=(try? String(contentsOf:Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Sozlesme.txt"),encoding:.utf8)) ?? ""
private func run(_ path:String,_ arguments:[String])throws{
    let p=Process()
    p.executableURL=URL(fileURLWithPath:path)
    p.arguments=arguments
    try p.run()
    p.waitUntilExit()
    if p.terminationStatus != 0 {throw InstallError("Paket açılamadı veya imzası doğrulanamadı. Kurulum durduruldu.")}
}
private func extract(_ stage:URL)throws{
    let zip=Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Payload.zip")
    let data=try Data(contentsOf:zip)
    guard hash(data)==payloadDigest else {throw InstallError("Kurulum paketi bozuk.")}
    try ArchiveGuard.validate(data,root:"Ada.app")
    let verified=stage.appendingPathComponent("Payload.zip")
    try data.write(to:verified,options:.withoutOverwriting)
    try run("/usr/bin/ditto",["-x","-k",verified.path,stage.path])
}
private func hash(_ data:Data)->String {
    SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
}
private func verify(_ app:URL,_ old:Bool)throws {
    let fail=InstallError("Ada kimliği, sürümü veya imzası doğrulanamadı.\n"+app.path)
    let exe=app.appendingPathComponent("Contents/MacOS/Ada")
    guard exe.resolvingSymlinksInPath().path==exe.standardizedFileURL.path else{throw fail}
    let data=try Data(contentsOf:app.appendingPathComponent("Contents/Info.plist"))
    guard let p=try PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any],
          p["CFBundleIdentifier"] as? String=="local.ada.island",
          p["CFBundleExecutable"] as? String=="Ada",
          let v=p["CFBundleShortVersionString"] as? String,
          let b=p["CFBundleVersion"] as? String,let build=Int(b),
          let version=Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String,
          let number=Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String,
          let current=Int(number) else{throw fail}
    let actual=hash(try Data(contentsOf:exe))
    if old {
        guard build<current,v.compare(version,options:.numeric) == .orderedAscending,
              trustedExecutables[v+"/"+b]==actual else{throw fail}
    } else {
        guard v==version,b==number,actual==executableDigest,
              try String(contentsOf:app.appendingPathComponent("Contents/Resources/Sozlesme.txt"),encoding:.utf8)==terms else{throw fail}
    }
    try run("/usr/bin/codesign",["--verify","--strict","--all-architectures",app.path])
}
private func stopInstalled()throws {
    func running()->[NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier:"local.ada.island")
    }
    try DispatchQueue.main.sync {
        let apps=running()
        for app in apps {
            guard destination.updating,app.executableURL?.standardizedFileURL.path==destination.target.appendingPathComponent("Contents/MacOS/Ada").standardizedFileURL.path else {
                throw InstallError("Diğer Ada kopyasını kapat.\n"+(app.bundleURL?.path ?? "Finder"))
            }
        }
        for app in apps {_ = app.terminate()}
    }
    for _ in 0..<100 {
        if running().isEmpty {return}
        Thread.sleep(forTimeInterval:0.1)
    }
    throw InstallError("Ada kapanmadı. Kaydını tamamlayıp Ada’dan çık ve tekrar dene.")
}
final class Model:ObservableObject {
    @Published var step=0
    let unchanged=destination.sameTerms(terms)
    @Published var accepted=false
    @Published var problem=""

    func start(){
        guard step==1,(accepted || unchanged),!terms.isEmpty else{return}
        problem=""; step=2
        let consent=accepted || (unchanged && destination.sameTerms(terms))
        let rememberAcceptance=accepted
        DispatchQueue.global(qos:.userInitiated).async{
            do {
                try destination.install(accepted:consent,prepare:extract,verify:verify,stop:stopInstalled)
                if rememberAcceptance {
                    // A user may finish the installer and open Ada later in Finder.
                    let folder=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/AdaIsland")
                    try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
                    try? terms.write(to:folder.appendingPathComponent("accepted-terms.txt"),atomically:true,encoding:.utf8)
                }
                DispatchQueue.main.async{self.step=3}
            }catch{DispatchQueue.main.async{self.problem=error.localizedDescription;self.step=1}}
        }
    }
    func open(){
        let config=NSWorkspace.OpenConfiguration()

        NSWorkspace.shared.openApplication(at:destination.target,configuration:config){app,error in
            DispatchQueue.main.async{
                if app != nil {NSApp.terminate(nil)}
                else {self.problem="Ada kuruldu. Finder’dan açmayı dene.";NSWorkspace.shared.activateFileViewerSelecting([destination.target])}
            }
        }
    }
}
struct Setup:View {
    @ObservedObject var model:Model
    @Environment(\.accessibilityReduceMotion) var reduced
    let mint=Color(red:0.47,green:0.95,blue:0.79)
    var body:some View{
        VStack(alignment:.leading,spacing:16){
            HStack(spacing:12){
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:52,height:52)
                VStack(alignment:.leading,spacing:3){
                    Text("ADA v2.0").font(.title.bold())
                    Text("6.0.0   /   60").foregroundColor(.secondary)
                }
                Spacer()
                ForEach(0..<4){i in Capsule().fill(i<=model.step ? mint : Color.white.opacity(0.14)).frame(width:26,height:4)}
            }
            Divider()
            Group {
                if model.step==0 {
                    Text(destination.updating ? "Ada’yı güncelle":"Ada’ya hoş geldin").font(.largeTitle.bold())
                    Text("Renkleri seç, en son kopyalarına ulaş ve sık kullandığın araçları imlecin yanında aç.").font(.title3)
                    HStack(spacing:20){
                        Label("⌃⌥C   Renk",systemImage:"eyedropper")
                        Label("⌃⌥B   Pano",systemImage:"doc.on.doc")
                        Label("⌃⌥A   Araçlar",systemImage:"square.grid.2x2")
                    }.foregroundColor(mint).padding(.vertical,8)
                    Text("Yerleşim Erişilebilirlik, Eject Giriş İzleme, OCR ve video Ekran Kaydı iznini kullanır. Bluetooth kulaklık, Kamera ayna, Takvim toplantı, Mikrofon ses ve Otomasyon medya içindir.").font(.callout).fixedSize(horizontal:false,vertical:true)
                    Text("Kurulum konumu").font(.headline)
                    Text(destination.target.path).foregroundColor(.secondary).textSelection(.enabled)
                    if destination.updating {Text("Ada kapanacak. Bellekteki pano geçmişi silinir. Doğrulama sonrası eski uygulama kaldırılır.").fixedSize(horizontal:false,vertical:true)}
                } else if model.step==1 {
                    Text("Koşullar ve gizlilik").font(.title2.bold())
                    ScrollView{Text(terms.isEmpty ? "Sözleşme bulunamadı.":terms).textSelection(.enabled).lineSpacing(4).frame(maxWidth:.infinity,alignment:.leading).padding(13)}
                        .background(Color.white.opacity(0.055)).cornerRadius(12)
                    if model.unchanged {
                        Text("Koşullar değişmedi. Önceki onayın geçerli.").foregroundColor(mint)
                    } else {
                        Toggle("Sözleşmeyi okudum ve kabul ediyorum.",isOn:$model.accepted).toggleStyle(.checkbox)
                    }
                    Text("Ada oturum açıldığında başlar. Bu ayarı menü çubuğundan kapatabilirsin. Kurulum isteğe bağlı izinleri açmaz.").foregroundColor(.secondary).fixedSize(horizontal:false,vertical:true)
                } else if model.step==2 {
                    Spacer()
                    ProgressView().frame(maxWidth:.infinity)
                    Text("Ada doğrulanıyor ve kuruluyor…").frame(maxWidth:.infinity)
                } else {
                    Image(systemName:"checkmark.circle.fill").font(.system(size:54)).foregroundColor(mint)
                    Text("Ada hazır").font(.largeTitle.bold())
                    Text("Ada’yı açınca isteğe bağlı izinleri kurulu uygulamanın kendisinde ayarlayabilirsin. Daha sonra Tercihler → Gizlilik → İzin kurulumunu aç yolunu kullan.")
                }
            }.transition(.opacity)
            Spacer(minLength:0)
            if !model.problem.isEmpty {Text(model.problem).foregroundColor(.orange).lineLimit(3)}
            Divider()
            HStack{
                Button(model.step==3 ? "Bitir":"İptal"){NSApp.terminate(nil)}.disabled(model.step==2).keyboardShortcut(.cancelAction)
                Spacer()
                if model.step==1 {Button("Geri"){model.step=0;model.problem=""}}
                if model.step != 2 {
                    Button(model.step==0 ? "Devam et":model.step==3 ? "Ada’yı aç":destination.updating ? "Güncelle":"Kur"){
                        switch model.step {case 0:model.step=1;case 1:model.start();case 3:model.open();default:break}
                    }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                     .disabled(model.step==1 && ((!model.accepted && !model.unchanged) || terms.isEmpty))
                }
            }.controlSize(.large)
        }.padding(28).frame(width:578,height:508)
        .background(LinearGradient(colors:[Color(red:0.07,green:0.16,blue:0.16),Color(white:0.065)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .preferredColorScheme(.dark).animation(reduced ? nil:.easeOut(duration:0.24),value:model.step)
    }
}
@main final class Installer:NSObject,NSApplicationDelegate,NSWindowDelegate {
    let model=Model()
    var window:NSWindow!
    static func main(){
        let app=NSApplication.shared
        let installer=Installer()
        app.delegate=installer
        app.setActivationPolicy(.regular)
        withExtendedLifetime(installer){app.run()}
    }
    func applicationDidFinishLaunching(_ n:Notification){
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:578,height:508),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        window.appearance=NSAppearance(named:.darkAqua)
        window.title="ADA v2.0 Kurulumu"
        window.titlebarAppearsTransparent=true
        window.backgroundColor=NSColor(calibratedRed:0.07,green:0.15,blue:0.15,alpha:1)
        window.delegate=self;window.isReleasedWhenClosed=false
        window.contentView=NSHostingView(rootView:Setup(model:model))
        window.center();window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
    func windowShouldClose(_ sender:NSWindow)->Bool{model.step != 2}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{model.step==2 ? .terminateCancel:.terminateNow}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
}
