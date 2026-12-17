import Foundation
import CryptoKit
import Security

enum Vault {
    private static let keyLock=NSLock()
    private static var cached: SymmetricKey?
    private static func key(create: Bool, interactive: Bool) -> SymmetricKey? {
        keyLock.lock();defer {keyLock.unlock()}
        if let cached = cached {return cached}
        let base:[String:Any] = [
            kSecClass as String:kSecClassGenericPassword,
            kSecAttrService as String:Bundle.main.bundleIdentifier ?? "local.ada.island",
            kSecAttrAccount as String:"Ada.Vault.v1",
            kSecAttrSynchronizable as String:false
        ]
        var query=base
        query[kSecReturnData as String]=true
        if !interactive {query[kSecUseAuthenticationUI as String]=kSecUseAuthenticationUIFail}
        var value:CFTypeRef?
        let status=SecItemCopyMatching(query as CFDictionary,&value)
        if status==errSecSuccess, let bytes=value as? Data,bytes.count==32 {
            cached=SymmetricKey(data:bytes)
        } else if status==errSecItemNotFound && create {
            let fresh=SymmetricKey(size:.bits256)
            var item=base
            if !interactive {item[kSecUseAuthenticationUI as String]=kSecUseAuthenticationUIFail}
            item[kSecValueData as String]=fresh.withUnsafeBytes {Data($0)}
            item[kSecAttrAccessible as String]=kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(item as CFDictionary,nil)==errSecSuccess else{return nil}
            cached=fresh
        }
        return cached
    }
    static func transform(_ data:Data, seal:Bool, note:Bool, interactive:Bool) -> Data? {
        guard let secret=key(create:seal,interactive:interactive) else{return nil}
        let kind=Data((note ? "Ada.Note.v1":"Ada.History.v1").utf8)
        do {
            if seal {return try AES.GCM.seal(data,using:secret,authenticating:kind).combined}
            return try AES.GCM.open(AES.GCM.SealedBox(combined:data),using:secret,authenticating:kind)
        } catch {return nil}
    }
}
@_cdecl("AdaVault")
public func vault(_ pointer:UnsafeRawPointer,_ seal:Int32,_ note:Int32,_ interactive:Int32)->UnsafeMutableRawPointer? {
    let data=Unmanaged<NSData>.fromOpaque(pointer).takeUnretainedValue() as Data
    guard let output=Vault.transform(data,seal:seal != 0,note:note != 0,interactive:interactive != 0) else{return nil}
    return Unmanaged.passRetained(output as NSData).toOpaque()
}
