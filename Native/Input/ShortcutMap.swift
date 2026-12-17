import Foundation

struct KeyChoice: Codable, Equatable {
    let key: UInt32?
    let modifiers: UInt32
    let label: String
    static let eject=Self(key:nil,modifiers:0,label:"⏏ Eject")
    static let off=Self(key:nil,modifiers:0,label:"Kapalı")
    func overlaps(_ other:Self)->Bool {
        key != nil && key==other.key && modifiers==other.modifiers
    }
}

enum ShortcutMap {
    static let names=["Ada’yı göster / gizle","Panoyu aç / kapat","Ekran görüntüsü","Renk çemberi","Son 5 kopya","Araçlar çemberi"]
    static let icons=["capsule","doc.on.clipboard","camera.viewfinder","eyedropper","square.stack.3d.up","square.grid.2x2"]
    // Carbon virtual key codes and modifier masks, also used by the 2.7 shortcuts.
    static func defaults(wheelMode:Int=0)->[KeyChoice] {
        var result:[KeyChoice]=[.eject]
        for (i,entry) in [(9,"V"),(1,"S"),(8,"C"),(11,"B"),(0,"A")].enumerated(){
            let shift=i>=2 && wheelMode==1
            result.append(i>=2 && wheelMode==2 ? .off :
              KeyChoice(key:UInt32(entry.0),modifiers:6144+(shift ? 512:0),label:(shift ? "⌃⌥⇧":"⌃⌥")+entry.1))
        }
        return result
    }
    static func load(_ store:UserDefaults)->[KeyChoice]{
        var values=defaults(wheelMode:store.integer(forKey:"wheelMode"))
        for i in values.indices {
            let key=i==0 ? "Ada.visibility.binding":"AdaWheelKeys.\(i)"
            if let data=store.data(forKey:key),let choice=try? JSONDecoder().decode(KeyChoice.self,from:data){
                // A legacy Eject label can differ in whitespace or emoji presentation.
                let label=choice.label.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
                let legacyEject=i==0 && choice.key==nil && (label.unicodeScalars.contains { $0.value == 0x23CF } || label=="eject")
                values[i]=legacyEject ? .eject : choice
            }
        }
        return values
    }
    static func save(_ choice:KeyChoice,index:Int,store:UserDefaults){
        store.set(try? JSONEncoder().encode(choice),forKey:index==0 ? "Ada.visibility.binding":"AdaWheelKeys.\(index)")
    }
    static func conflict(_ choice:KeyChoice,at index:Int,in values:[KeyChoice])->Int?{
        values.indices.first{$0 != index && values[$0].overlaps(choice)}
    }
}
