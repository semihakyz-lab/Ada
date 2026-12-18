import Foundation

@main enum LanguageTests {
    static func main(){
        for (code,_) in AdaLanguage.choices {
            precondition(AdaLanguage.resolve(code,system:"it")==code)
            precondition(AdaLanguage.resolve("system",system:code)==code)
        }
        for tag in ["pt-BR","it","zh-Hant","zh-TW","ru-RU"] {
            precondition(AdaLanguage.resolve("system",system:tag)=="en")
        }
        precondition(AdaLanguage.resolve("system",system:"zh_CN")=="zh-Hans")
        precondition(AdaLanguage.resolve("system",system:"de-AT")=="de")
        print("Language resolution passed")
    }
}
