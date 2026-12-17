import Foundation

struct InstallError: LocalizedError {
    let reason:String
    init(_ text:String){reason=text}
    var errorDescription:String? {reason}
}

struct Destination {
    let target:URL
    let updating:Bool
    let files=FileManager.default
    init(home:URL, system:URL){
        let local=home.appendingPathComponent("Applications/Ada.app")
        let shared=system.appendingPathComponent("Ada.app")
        target = !FileManager.default.fileExists(atPath:local.path) && FileManager.default.fileExists(atPath:shared.path) ? shared : local
        updating=FileManager.default.fileExists(atPath:target.path)
    }
    func validate() throws {
        if (try? files.destinationOfSymbolicLink(atPath:target.path)) != nil {throw InstallError("Hedef bir bağlantı. Kurulum durduruldu.")}
        guard files.fileExists(atPath:target.path)==updating else {throw InstallError("Hedef değişti. Kurucuyu yeniden aç.")}
        if updating {
            let info=target.appendingPathComponent("Contents/Info.plist")
            guard let data=try? Data(contentsOf:info),
                  let p=try? PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any],
                  p["CFBundleIdentifier"] as? String=="local.ada.island" else {throw InstallError("Bu konumda başka bir uygulama var. Dosyalarına dokunulmadı.")}
        }
    }
    func sameTerms(_ incoming:String)->Bool {
        guard updating, !incoming.isEmpty, (try? validate()) != nil,
              let previous=try? String(contentsOf:target.appendingPathComponent("Contents/Resources/Sozlesme.txt"),encoding:.utf8) else {return false}
        // Only the application version on the first line may differ.
        let before=previous.split(separator:"\n",maxSplits:1,omittingEmptySubsequences:false)
        let after=incoming.split(separator:"\n",maxSplits:1,omittingEmptySubsequences:false)
        return before.count==2 && after.count==2 && before[0].hasPrefix("ADA ") &&
            after[0].hasPrefix("ADA ") && !after[1].isEmpty && before[1]==after[1]
    }
    func install(accepted:Bool, running:()->Bool, prepare:(URL)throws->Void) throws -> URL? {
        guard accepted else {throw InstallError("Kurulum koşulları kabul edilmedi.")}
        let close=InstallError("Önce menü çubuğundan Ada’dan çık’ı seç. Ardından yeniden dene.")
        if running(){throw close}
        try validate()
        let folder=target.deletingLastPathComponent()
        try files.createDirectory(at:folder,withIntermediateDirectories:true)
        let stage=folder.appendingPathComponent(".Ada-"+UUID().uuidString)
        try files.createDirectory(at:stage,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        defer{try? files.removeItem(at:stage)}
        try prepare(stage)
        let source=stage.appendingPathComponent("Ada.app")
        if running(){throw close}
        try validate()
        var backup:URL?
        if updating {
            let path=folder.appendingPathComponent("Ada Yedek "+String(UUID().uuidString.prefix(8)))
            try files.createDirectory(at:path,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
            let previous=path.appendingPathComponent("Ada.app")
            try files.moveItem(at:target,to:previous)
            backup=previous
        }
        do {try files.moveItem(at:source,to:target)}
        catch {
            if let previous=backup {
                do {try files.moveItem(at:previous,to:target)}
                catch {throw InstallError("Önceki sürüm şu konumda korundu\n"+previous.path)}
            }
            throw error
        }
        return backup
    }
}
