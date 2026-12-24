#if !APP_STORE
import AppKit
import CryptoKit

private final class ReleaseTransport:NSObject,URLSessionTaskDelegate {
    let download:Bool
    init(download:Bool){self.download=download}
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest,completionHandler:@escaping(URLRequest?)->Void){
        guard download,response.url?.host=="github.com",let url=request.url,ReleasePolicy.allowedRedirect(url) else{
            completionHandler(nil);return
        }
        completionHandler(URLRequest(url:url))
    }
    static func read(_ url:URL,archive:Bool=false) async throws -> Data {
        let config=URLSessionConfiguration.ephemeral
        config.httpCookieStorage=nil;config.urlCache=nil;config.urlCredentialStorage=nil
        config.timeoutIntervalForResource=archive ? 120:20
        let session=URLSession(configuration:config,delegate:ReleaseTransport(download:archive),delegateQueue:nil)
        defer{session.invalidateAndCancel()}
        var request=URLRequest(url:url)
        request.setValue("Ada-macOS",forHTTPHeaderField:"User-Agent")
        let (bytes,response)=try await session.bytes(for:request)
        let limit=archive ? 32*1024*1024:512*1024
        guard (response as? HTTPURLResponse)?.statusCode==200,response.expectedContentLength<=limit else{throw UpdateError.unavailable}
        var data=Data()
        for try await byte in bytes {
            guard data.count<limit else{throw UpdateError.invalid}
            data.append(byte)
        }
        return data
    }
    static func prepare(_ release:ReleasePolicy) async throws -> URL {
        let data=try await read(release.archive,archive:true)
        let digest=SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
        guard digest==release.digest else{throw UpdateError.invalid}
        try ArchiveGuard.validate(data,root:"Ada Kurulumu.app")
        let manager=FileManager.default
        let dir=manager.temporaryDirectory.appendingPathComponent("AdaUpdate-"+UUID().uuidString,isDirectory:true)
        try manager.createDirectory(at:dir,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        do {
            let archive=dir.appendingPathComponent("Ada-Kur.zip")
            try data.write(to:archive,options:.withoutOverwriting)
            func run(_ path:String,_ args:[String])throws{
                let task=Process()
                task.executableURL=URL(fileURLWithPath:path);task.arguments=args
                try task.run();task.waitUntilExit()
                guard task.terminationStatus==0 else{throw UpdateError.invalid}
            }
            try run("/usr/bin/ditto",["-x","-k",archive.path,dir.path])
            try manager.removeItem(at:archive)
            let app=dir.appendingPathComponent("Ada Kurulumu.app")
            guard try app.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink==false else{throw UpdateError.invalid}
            try run("/usr/bin/codesign",["--verify","--strict","--all-architectures",app.path])
            guard let bundle=Bundle(url:app),bundle.bundleIdentifier=="local.ada.setup",
                  bundle.infoDictionary?["CFBundleVersion"] as? String==String(release.build),
                  bundle.infoDictionary?["CFBundleShortVersionString"] as? String==release.version else{throw UpdateError.invalid}
            return app
        }catch{try? manager.removeItem(at:dir);throw error}
    }
}

final class UpdateController {
    private var busy=false
    @MainActor private static func launch(_ app:URL) async throws {
        try await withCheckedThrowingContinuation { (continuation:CheckedContinuation<Void,Error>) in
            NSWorkspace.shared.openApplication(at:app,configuration:NSWorkspace.OpenConfiguration()){ running,error in
                if running != nil {continuation.resume()}
                else {continuation.resume(throwing:error ?? UpdateError.invalid)}
            }
        }
    }
    func check(_ entry:NSMenuItem){
        guard !busy else{return}
        busy=true
        guard Consent.ask(L("Ada güncellemeleri denetlensin mi?"),L("GitHub’a son sürüm için bir istek gönderilir. GitHub IP adresini görür. Pano, not ve cihaz bilgilerin eklenmez. İndirme ayrıca onaylanır.")) else{busy=false;return}
        let title=entry.title
        entry.title=L("Güncellemeler denetleniyor…")
        Task { @MainActor in
            defer{entry.title=title;self.busy=false}
            @MainActor func alert(_ title:String,_ detail:String){
                let a=NSAlert();a.messageText=title;a.informativeText=detail
                NSApp.activate(ignoringOtherApps:true);a.runModal()
            }
            do {
                let url=URL(string:"https://api.github.com/repos/\(ReleasePolicy.repository)/releases/latest")!
                let release=try ReleasePolicy.verified(await ReleaseTransport.read(url))
                guard let build=Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""),
                      let version=Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String else{throw UpdateError.invalid}
                guard release.newer(than:build,version:version) else{
                    alert("\(ReleasePolicy.title(version))",L("Daha yeni bir kararlı sürüm bulunamadı."));return
                }
                guard Consent.ask(ReleasePolicy.title(release.version)+" · "+L("İndirilsin mi?"),L("Yüklü sürüm")+" "+version+". "+L("GitHub’dan doğrulanmış kurucu indirilecek. Kurucu açılınca Ada kapanacak. Kurulumu son adımda sen başlatırsın.")) else{return}
                entry.title=ReleasePolicy.title(release.version)+" · "+L("İndiriliyor…")
                let app=try await ReleaseTransport.prepare(release)
                try await Self.launch(app)
                NSApp.terminate(nil)
            }catch UpdateError.invalid{
                alert(L("Güncelleme doğrulanamadı"),L("İmza veya paket bilgileri geçersiz. Kurucu açılmadı."))
            }catch{
                alert(L("Güncelleme tamamlanamadı"),L("GitHub yayınına erişilemedi veya kurucu açılamadı. Mevcut sürüm korunuyor."))
            }
        }
    }
}
#endif
