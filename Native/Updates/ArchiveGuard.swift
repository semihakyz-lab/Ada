import Foundation

// Accept only the simple ZIP dialect emitted by Release/pack.py.
// All offsets and lengths are checked before invoking the system extractor.
enum ArchiveGuard {
    enum Failure: Error { case invalid }
    static func validate(_ data:Data,root:String)throws {
        let bad=Failure.invalid
        guard data.count>=22,data.count<=32*1024*1024 else{throw bad}
        let b=[UInt8](data),end=data.count-22
        func u(_ i:Int,_ size:Int=2)->Int {
            (0..<size).reduce(0){$0 | Int(b[i+$1]) << (8*$1)}
        }
        let count=u(end+10)
        guard u(end,4)==0x06054b50,u(end+4,4)==0,u(end+8)==count,
              (1...512).contains(count),u(end+20)==0 else{throw bad}
        let directory=u(end+16,4)
        guard directory+u(end+12,4)==end else{throw bad}
        var p=directory,offset=0,total=0,seen=Set<String>()
        for _ in 0..<count {
            guard p+46<=end,u(p,4)==0x02014b50,u(p+42,4)==offset,
                  u(p+30)==0,u(p+32)==0,u(p+34)==0,
                  u(p+8)==0,[0,8].contains(u(p+10)) else{throw bad}
            let n=u(p+28),size=u(p+24,4),compressed=u(p+20,4)
            total+=size
            guard total<=64*1024*1024,n>0,p+46+n<=end,
                  offset+30+n+compressed<=directory,u(offset,4)==0x04034b50,
                  u(offset+28)==0,b[(offset+6)..<(offset+28)]==b[(p+8)..<(p+30)],
                  b[(offset+30)..<(offset+30+n)]==b[(p+46)..<(p+46+n)] else{throw bad}
            let raw=b[(p+46)..<(p+46+n)]
            guard raw.allSatisfy({$0>=32 && $0<127 && $0 != 92 && $0 != 58}) else{throw bad}
            let name=String(decoding:raw,as:UTF8.self)
            let isDir=name.hasSuffix("/")
            let key=isDir ? String(name.dropLast()):name
            let parts=key.components(separatedBy:"/")
            guard parts.first==root,parts.allSatisfy({!$0.isEmpty && !$0.hasPrefix(".")}),
                  seen.insert(key.lowercased()).inserted,
                  (u(p+40)&0xf000)==(isDir ? 0x4000:0x8000),
                  u(p+40)&0xe00==0,!isDir || size==0 else{throw bad}
            offset+=30+n+compressed;p+=46+n
        }
        guard offset==directory,p==end,seen.contains(root.lowercased()+"/contents/info.plist") else{throw bad}
    }
}
