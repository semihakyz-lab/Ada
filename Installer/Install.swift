import Foundation

struct InstallError: LocalizedError {
    let reason:String
    init(_ text:String){reason=text}
    var errorDescription:String? {reason}
}

struct Destination {
    let target:URL
    let alternate:URL
    let updating:Bool
    let files=FileManager.default
    init(home:URL, system:URL){
        let local=home.appendingPathComponent("Applications/Ada.app")
        let shared=system.appendingPathComponent("Ada.app")
        target = !FileManager.default.fileExists(atPath:local.path) && FileManager.default.fileExists(atPath:shared.path) ? shared : local
        alternate=target==local ? shared:local
        updating=FileManager.default.fileExists(atPath:target.path)
    }
    func validate() throws {
        if files.fileExists(atPath:alternate.path) || (try? files.destinationOfSymbolicLink(atPath:alternate.path)) != nil {
            throw InstallError("İki konumu kontrol et. Tek Ada.app bırak.\n"+target.path+"\n"+alternate.path)
        }
        if [target,target.deletingLastPathComponent()].contains(where:{(try? files.destinationOfSymbolicLink(atPath:$0.path)) != nil}) {throw InstallError("Hedef bir bağlantı. Kurulum durduruldu.")}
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
    func install(accepted:Bool, prepare:(URL)throws->Void,
                 verify:(URL,Bool)throws->Void, stop:()throws->Void) throws {
        guard accepted else {throw InstallError("Kurulum koşulları kabul edilmedi.")}
        try validate()
        let folder=target.deletingLastPathComponent()
        try files.createDirectory(at:folder,withIntermediateDirectories:true)
        let stage=folder.appendingPathComponent(".Ada-"+UUID().uuidString)
        try files.createDirectory(at:stage,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        var preserve=false
        defer { if !preserve {try? files.removeItem(at:stage)} }
        let incoming=stage.appendingPathComponent("Ada.app")
        try prepare(stage)
        try verify(incoming,false)
        try validate()
        if updating {try verify(target,true)}
        try stop()
        try validate()
        if updating {try verify(target,true)}
        func swap() throws {
            #if os(macOS)
            guard renamex_np(incoming.path,target.path,UInt32(RENAME_SWAP))==0 else {
                throw InstallError("Ada değiştirilemedi. Önceki sürüm korundu.")
            }
            #else
            // Portable test harness for the macOS atomic exchange.
            let tmp=stage.appendingPathComponent("swap")
            try files.moveItem(at:target,to:tmp)
            try files.moveItem(at:incoming,to:target)
            try files.moveItem(at:tmp,to:incoming)
            #endif
        }
        if updating {try swap()} else {try files.moveItem(at:incoming,to:target)}
        do {
            try verify(target,false)
            if updating {try verify(incoming,true)}
        } catch {
            do {
                if updating {try swap()} else {try files.moveItem(at:target,to:incoming)}
            } catch {
                preserve=true
                throw InstallError("Geri yükleme başarısız. Kurtarma klasörü\n"+stage.path)
            }
            throw error
        }
        do {try files.removeItem(at:stage)}
        catch {throw InstallError("Ada kuruldu ancak geçici klasör temizlenemedi.\n"+stage.path)}
    }
}
