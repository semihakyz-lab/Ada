import Foundation

@main enum SetupTests {
    static func main()throws{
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
        fails{_=try fresh.install(accepted:false,running:{false},prepare:prepare)}
        fails{_=try fresh.install(accepted:true,running:{true},prepare:prepare)}
        assert(!f.fileExists(atPath:home.path))
        let first=try fresh.install(accepted:true,running:{false},prepare:prepare)
        assert(first==nil)
        let update=Destination(home:home,system:shared)
        let termsDir=update.target.appendingPathComponent("Contents/Resources")
        assert(!update.sameTerms("ADA 2.9\nTerms"))
        try f.createDirectory(at:termsDir,withIntermediateDirectories:true)
        try "ADA 2.8\nTerms".write(to:termsDir.appendingPathComponent("Sozlesme.txt"),atomically:true,encoding:.utf8)
        assert(update.sameTerms("ADA 2.9\nTerms"))
        assert(!update.sameTerms("ADA 2.9\nNew terms"))
        assert(!update.sameTerms(""))
        let marker=update.target.appendingPathComponent("old")
        try Data().write(to:marker)
        fails{_=try update.install(accepted:true,running:{false},prepare:{_ in throw InstallError("bad signature")})}
        fails{_=try update.install(accepted:true,running:{false},prepare:{_ in})}
        assert(f.fileExists(atPath:marker.path))
        let backup=try update.install(accepted:true,running:{false},prepare:prepare)
        assert(f.fileExists(atPath:backup!.appendingPathComponent("old").path))
        assert(!f.fileExists(atPath:marker.path))
        try Data().write(to:update.target.appendingPathComponent("Contents/Info.plist"))
        fails{try update.validate()}
        try f.moveItem(at:update.target,to:shared)
        try f.createSymbolicLink(at:update.target,withDestinationURL:shared)
        fails{try update.validate()}
        print("Installer checks passed")
    }
}
