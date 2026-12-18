import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif
@main enum ReleaseTests {
    static func main()throws{
        precondition(ReleasePolicy.title("4.0.1")=="Ada Gökçeada 4.0.1")
        precondition(ReleasePolicy.title("3.9.2")=="Ada Bozcaada 3.9.2")
        let digest=String(repeating:"a",count:64)
        let message="ADA1 35 3.10.0 "+digest
        #if canImport(CryptoKit)
        let key=Curve25519.Signing.PrivateKey()
        let signature=try key.signature(for:Data(message.utf8))
        #else
        let signature=Data(repeating:7,count:64)
        #endif
        let line=message+" "+signature.base64EncodedString()
        func parse(_ body:String,tag:String="v3.10.0",preview:Bool=false)throws->ReleasePolicy{
            let json:[String:Any]=["body":body,"tag_name":tag,"draft":false,"prerelease":preview]
            return try ReleasePolicy.parse(JSONSerialization.data(withJSONObject:json)){sig,payload in
                #if canImport(CryptoKit)
                return key.publicKey.isValidSignature(sig,for:payload)
                #else
                return payload==Data(message.utf8) && sig==signature
                #endif
            }
        }
        let wrapped=try parse("<!--\n"+line+"\n-->")
        precondition(wrapped.digest==digest)
        let next=try parse("Notes\r\n"+line)
        precondition(next.newer(than:34,version:"3.9.0"))
        precondition(!next.newer(than:35,version:"3.9.0"))
        precondition(!next.newer(than:33,version:"4.0.0"))
        precondition((try? parse(line,preview:true))==nil)
        precondition((try? parse(line,tag:"v9.0.0"))==nil)
        for corrupted in [line+"\n"+line,String(line.dropLast()),line.replacingOccurrences(of:"35 ",with:"36 "),line.replacingOccurrences(of:digest,with:String(repeating:"b",count:64)),""]{
            precondition((try? parse(corrupted))==nil)
        }
        for bad in ["http://release-assets.githubusercontent.com","https://release-assets.githubusercontent.com.example.com","https://evil.com@release-assets.githubusercontent.com","https://github.com","https://release-assets.githubusercontent.com:123"]{
            precondition(!ReleasePolicy.allowedRedirect(URL(string:bad)!))
        }
        precondition(ReleasePolicy.allowedRedirect(URL(string:"https://release-assets.githubusercontent.com/x")!))
        print("Release metadata, signature policy, version ordering and redirect checks passed")
    }
}
