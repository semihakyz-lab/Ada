import Foundation

@main enum SetupTests {
    static func main()throws {
        let f=FileManager.default
        let home=f.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let shared=home.appendingPathComponent("System")
        defer{try? f.removeItem(at:home)}
        let fresh=Destination(home:home,system:shared)
        func prepare(_ stage:URL)throws{
            let folder=stage.appendingPathComponent("Ada.app/Contents")
            try f.createDirectory(at:folder,withIntermediateDirectories:true)
            let data=try PropertyListSerialization.data(fromPropertyList:["CFBundleIdentifier":"local.ada.island"],format:.xml,options:0)
            try data.write(to:folder.appendingPathComponent("Info.plist"))
        }
        func fails(_ work:()throws->Void){
            do{try work();fatalError("Expected refusal")}catch{}
        }
        func valid(_ path:URL,_ old:Bool)throws {
            guard f.fileExists(atPath:path.appendingPathComponent("Contents/Info.plist").path) else{throw InstallError("missing")}
        }
        fails{try fresh.install(accepted:false,prepare:prepare,verify:valid,stop:{})}
        try fresh.install(accepted:true,prepare:prepare,verify:valid,stop:{})
        let update=Destination(home:home,system:shared)
        let termsDir=update.target.appendingPathComponent("Contents/Resources")
        try f.createDirectory(at:termsDir,withIntermediateDirectories:true)
        try "ADA 2.8\nTerms".write(to:termsDir.appendingPathComponent("Sozlesme.txt"),atomically:true,encoding:.utf8)
        assert(update.sameTerms("ADA 2.9\nTerms"))
        assert(!update.sameTerms("ADA 2.9\nNew terms"))
        assert(!update.sameTerms(""))
        let marker=update.target.appendingPathComponent("old")
        try Data().write(to:marker)
        var stopped=false
        fails{try update.install(accepted:true,prepare:{_ in},verify:valid,stop:{stopped=true})}
        fails{try update.install(accepted:true,prepare:prepare,verify:{_,old in if old {throw InstallError("unknown")}},stop:{stopped=true})}
        precondition(!stopped)
        fails{try update.install(accepted:true,prepare:prepare,verify:valid,stop:{throw InstallError("running")})}
        fails{try update.install(accepted:true,prepare:prepare,verify:{path,old in
            if !old && path==update.target {throw InstallError("post-check")}
        },stop:{stopped=true})}
        precondition(stopped && f.fileExists(atPath:marker.path))
        try update.install(accepted:true,prepare:prepare,verify:valid,stop:{})
        precondition(!f.fileExists(atPath:marker.path))
        let items=try f.contentsOfDirectory(atPath:update.target.deletingLastPathComponent().path)
        precondition(items==["Ada.app"])
        try f.createDirectory(at:shared,withIntermediateDirectories:true)
        try f.copyItem(at:update.target,to:update.alternate)
        fails{try update.validate()}
        try f.removeItem(at:update.alternate)
        try Data().write(to:update.target.appendingPathComponent("Contents/Info.plist"))
        fails{try update.validate()}
        try f.removeItem(at:update.target)
        try f.createSymbolicLink(at:update.target,withDestinationURL:shared)
        fails{try update.validate()}
        print("Consent, bad package, unknown identity, quit timeout, post-check rollback, cleanup, duplicate and symlink checks passed")
    }
}
