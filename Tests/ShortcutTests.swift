import Foundation

@main enum ShortcutTests {
    static func main(){
        let name="AdaTests."+UUID().uuidString
        let store=UserDefaults(suiteName:name)!
        defer{store.removePersistentDomain(forName:name)}
        let defaults=ShortcutMap.load(store)
        assert(defaults.map{$0.label}==["⏏ Eject","⌃⌥V","⌃⌥S","⌃⌥C","⌃⌥B","⌃⌥A"])
        assert(ShortcutMap.conflict(defaults[3],at:5,in:defaults)==3)
        assert(ShortcutMap.conflict(defaults[3],at:3,in:defaults)==nil)
        store.set(1,forKey:"wheelMode")
        assert(ShortcutMap.load(store)[3].label=="⌃⌥⇧C")
        store.set(2,forKey:"wheelMode")
        assert(ShortcutMap.load(store).suffix(3).allSatisfy{$0 == .off})
        let binding=KeyChoice(key:40,modifiers:4352,label:"⌃⌘K")
        ShortcutMap.save(binding,index:0,store:store)
        ShortcutMap.save(.off,index:2,store:store)
        ShortcutMap.save(defaults[4],index:4,store:store)
        let loaded=ShortcutMap.load(store)
        assert(loaded==[binding,defaults[1],.off,.off,defaults[4],.off])
        assert(ShortcutMap.conflict(.off,at:3,in:loaded)==nil)
        assert(ShortcutMap.conflict(KeyChoice(key:40,modifiers:4352,label:"K"),at:4,in:loaded)==0)
        for label in ["Eject","⏏︎","⏏  Eject"]{
            ShortcutMap.save(KeyChoice(key:nil,modifiers:0,label:label),index:0,store:store)
            assert(ShortcutMap.load(store)[0] == .eject)
            assert(ShortcutMap.load(store)[4] == defaults[4])
        }
        ShortcutMap.save(.off,index:0,store:store)
        assert(ShortcutMap.load(store)[0] == .off)
        print("Shortcut migration, persistence and conflict tests passed")
    }
}
