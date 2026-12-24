import Foundation

@main enum Transition {
    static func main()throws {
        let f=FileManager.default
        let dir=URL(fileURLWithPath:CommandLine.arguments[1])
        let line=try String(contentsOf:dir.appendingPathComponent("ADA1.txt"),encoding:.utf8).trimmingCharacters(in:.whitespacesAndNewlines)
        let data=try JSONSerialization.data(withJSONObject:["tag_name":"v6.0.0","body":line,"draft":false,"prerelease":false])
        // The companion Python test verifies Ed25519 over this exact line.
        let r=try ReleasePolicy.parse(data){sig,msg in String(decoding:msg,as:UTF8.self)+" "+sig.base64EncodedString()==line}
        precondition(r.archive.lastPathComponent=="Ada-Kur.zip" && !r.newer(than:60,version:"6.0.0") && !r.newer(than:61,version:"6.0.1"))
        for (file,root) in [("Ada-Kur.zip","Ada Kurulumu.app"),("Payload.zip","Ada.app")] {
            let bytes=try Data(contentsOf:dir.appendingPathComponent(file))
            try ArchiveGuard.validate(bytes,root:root)
            precondition((try? ArchiveGuard.validate(bytes.dropLast(),root:root))==nil)
            precondition((try? ArchiveGuard.validate(bytes,root:"Other.app"))==nil)
        }
        let fixtures=URL(fileURLWithPath:CommandLine.arguments[2])
        for i in 0...5 {
            let version=i==5 ? "5.0.0" : "4.0."+String(i)
            precondition(r.newer(than:i==5 ? 50 : 37+i,version:version))
            let home=fixtures.appendingPathComponent(UUID().uuidString)
            defer {try? f.removeItem(at:home)}
            let dest=Destination(home:home,system:home.appendingPathComponent("System"))
            let target=i%2==0 ? dest.target:dest.alternate
            try f.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true)
            try f.copyItem(at:fixtures.appendingPathComponent(version+"/Ada.app"),to:target)
            let u=Destination(home:home,system:home.appendingPathComponent("System"))
            let paths=["Documents/Ada/record","Library/Preferences/local.ada.island.plist","Library/Application Support/AdaIsland/history","Downloads/Ada.app/user"]
            for path in paths {
                let file=home.appendingPathComponent(path)
                try f.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
                try Data(path.utf8).write(to:file)
            }
            try u.install(accepted:true,prepare:{stage in
                try f.copyItem(at:fixtures.appendingPathComponent("6.0.0/Ada.app"),to:stage.appendingPathComponent("Ada.app"))
            },verify:{app,old in
                let source=fixtures.appendingPathComponent((old ? version:"6.0.0")+"/Ada.app")
                precondition(f.contentsEqual(atPath:source.path,andPath:app.path))
            },stop:{})
            for path in paths {
                let actual=try Data(contentsOf:home.appendingPathComponent(path))
                precondition(actual==Data(path.utf8))
            }
            let names=try f.contentsOfDirectory(atPath:target.deletingLastPathComponent().path)
            precondition(names==["Ada.app"])
            print(version,"→",r.version,"PASS, offline fixture, single target, data preserved")
        }
    }
}
