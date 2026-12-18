import Foundation

enum AdaLanguage {
    static let choices=[("tr","Türkçe"),("en","English"),("zh-Hans","简体中文"),("ja","日本語"),("es","Español"),("fr","Français"),("de","Deutsch"),("ko","한국어")]
    static func resolve(_ choice:String,system:String)->String {
        let tag=(choice=="system" ? system:choice).replacingOccurrences(of:"_",with:"-").lowercased()
        let parts=tag.split(separator:"-")
        let base=String(parts.first ?? "")
        if base=="zh" {
            return parts.contains("hant") || (!parts.contains("hans") && !Set(parts).isDisjoint(with:["tw","hk","mo"])) ? "en":"zh-Hans"
        }
        return choices.contains{$0.0==base} ? base:"en"
    }
    static let systemTag=Locale.preferredLanguages.first ?? "en"
    static var selected:String {
        resolve(UserDefaults.standard.string(forKey:"ada.language") ?? "system",system:systemTag)
    }
    static let launchCode=selected
    static let bundles:[String:Bundle]=Dictionary(uniqueKeysWithValues:choices.compactMap{ pair in
        guard let path=Bundle.main.path(forResource:pair.0,ofType:"lproj"),let bundle=Bundle(path:path) else{return nil}
        return (pair.0,bundle)
    })
    static func text(_ source:String,_ code:String)->String {
        let key=source.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !key.isEmpty,let bundle=bundles[code] else{return source}
        return source.replacingOccurrences(of:key,with:bundle.localizedString(forKey:key,value:key,table:nil))
    }
}
func L(_ source:String)->String {AdaLanguage.text(source,AdaLanguage.selected)}
