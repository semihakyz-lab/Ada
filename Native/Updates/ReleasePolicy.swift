#if !APP_STORE
import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

enum UpdateError:Error {case invalid,unavailable}
struct ReleasePolicy {
    static let publicKey="XUA3caO5gddp8weymYTo+Ai2+4rXqR6LZ4ObXgBiEYQ="
    static let repository="semihakyz-lab/Ada"
    static func title(_ v:String)->String {
        if v=="6.0.0" {return "ADA v2.0"}
        return (v.hasPrefix("3.9.") ? "Ada Bozcaada ":v.hasPrefix("4.0.") ? "Ada Gökçeada ":"Ada ")+v
    }
    let build:Int
    let version:String
    let digest:String
    var archive:URL {URL(string:"https://github.com/\(Self.repository)/releases/download/v\(version)/Ada-Kur.zip")!}

    static func parse(_ data:Data,verify:(Data,Data)->Bool)throws->Self {
        struct Release:Decodable {let tag_name,body:String;let draft,prerelease:Bool}
        let release=try JSONDecoder().decode(Release.self,from:data)
        let records=release.body.split(whereSeparator:{$0.isNewline}).filter{$0.hasPrefix("ADA1 ")}
        guard !release.draft,!release.prerelease,records.count==1 else{throw UpdateError.invalid}
        let fields=records[0].components(separatedBy:" ")
        guard fields.count==5,let build=Int(fields[1]),build>0,String(build)==fields[1],
              fields[2].range(of:"^[0-9]{1,6}\\.[0-9]{1,6}\\.[0-9]{1,6}$",options:.regularExpression) != nil,
              release.tag_name=="v"+fields[2],fields[3].count==64,fields[3].allSatisfy({$0.isHexDigit}),
              let sig=Data(base64Encoded:fields[4]),sig.count==64,
              verify(sig,Data(fields.prefix(4).joined(separator:" ").utf8)) else{throw UpdateError.invalid}
        return Self(build:build,version:fields[2],digest:fields[3])
    }
    func newer(than current:Int,version installed:String)->Bool {
        build>current && version.compare(installed,options:.numeric) == .orderedDescending
    }
    static func allowedRedirect(_ url:URL)->Bool {
        url.scheme=="https" && url.host=="release-assets.githubusercontent.com" && url.port==nil && url.user==nil && url.password==nil
    }
    #if canImport(CryptoKit)
    static func verified(_ data:Data)throws->Self {
        guard let raw=Data(base64Encoded:publicKey) else{throw UpdateError.invalid}
        let key=try Curve25519.Signing.PublicKey(rawRepresentation:raw)
        return try parse(data){key.isValidSignature($0,for:$1)}
    }
    #endif
}
#endif
