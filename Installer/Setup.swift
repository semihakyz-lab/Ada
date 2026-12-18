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
    let digest=SHA256.hash(data:try Data(contentsOf:zip)).map{String(format:"%02x",$0)}.joined()
    guard digest==payloadDigest else {throw InstallError("Kurulum paketi bozuk.")}
    try run("/usr/bin/ditto",["-x","-k",zip.path,stage.path])
    let app=stage.appendingPathComponent("Ada.app")
    try run("/usr/bin/codesign",["--verify","--strict",app.path])
    guard Bundle(url:app)?.bundleIdentifier=="local.ada.island",
          try String(contentsOf:app.appendingPathComponent("Contents/Resources/Sozlesme.txt"),encoding:.utf8)==terms else {throw InstallError("Paket veya sözleşme uyuşmuyor.")}
}
final class Model:ObservableObject {
    @Published var step=0
    let unchanged=destination.sameTerms(terms)
    @Published var accepted=false
    @Published var problem=""
    @Published var backup:URL?
    func start(){
        guard step==1,(accepted || unchanged),!terms.isEmpty else{return}
        problem=""; step=2
        let consent=accepted || (unchanged && destination.sameTerms(terms))
        let rememberAcceptance=accepted
        DispatchQueue.global(qos:.userInitiated).async{
            do {
                let previous=try destination.install(accepted:consent,running:{
                    !NSRunningApplication.runningApplications(withBundleIdentifier:"local.ada.island").isEmpty
                },prepare:extract)
                if rememberAcceptance {
                    // A user may finish the installer and open Ada later in Finder.
                    let folder=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/AdaIsland")
                    try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
                    try? terms.write(to:folder.appendingPathComponent("accepted-terms.txt"),atomically:true,encoding:.utf8)
                }
                DispatchQueue.main.async{self.backup=previous;self.step=3}
            }catch{DispatchQueue.main.async{self.problem=error.localizedDescription;self.step=1}}
        }
    }
    func open(){
        let config=NSWorkspace.OpenConfiguration()
        config.arguments=accepted ? ["--terms-4.0.1"] : []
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
                    Text("Ada").font(.title.bold())
                    Text("Ada Gökçeada   /   4.0").foregroundColor(.secondary)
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
                    if destination.updating {Text("Eski sürüm aynı klasöre yedeklenecek. Ada’dan çıkınca yalnızca bellekte tutulan pano geçmişi silinir.").fixedSize(horizontal:false,vertical:true)}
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
                    if let backup=model.backup {
                        Button("Önceki sürümü Finder’da göster"){NSWorkspace.shared.activateFileViewerSelecting([backup])}
                    }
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
                    Button(model.step==0 ? "Devam et":model.step==3 ? "Ada’yı aç":destination.updating ? "Yedekle ve güncelle":"Kur"){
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
        window.title="Ada Kurulumu"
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
