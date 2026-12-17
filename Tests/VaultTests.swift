import Foundation
import CryptoKit

@main struct VaultTests {
    static func main() throws {
        let key=SymmetricKey(size:.bits256)
        let input=Data("Ada test veri".utf8)
        let aad=Data("Ada.Note.v1".utf8)
        let box=try AES.GCM.seal(input,using:key,authenticating:aad)
        let result=try AES.GCM.open(box,using:key,authenticating:aad)
        precondition(result==input)
        precondition((try? AES.GCM.open(box,using:key,authenticating:Data("Ada.History.v1".utf8)))==nil)
        var bytes=box.combined!
        bytes[bytes.count-1] ^= 1
        precondition((try? AES.GCM.open(AES.GCM.SealedBox(combined:bytes),using:key,authenticating:aad))==nil)
    }
}
