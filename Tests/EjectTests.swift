import Foundation
@main enum EjectTests {
    static func main(){
        var key=EjectPress()
        let eject=14<<16
        assert(key.process(subtype:8,data:(16<<16)|0xa00,time:1) == .pass)
        assert(key.process(subtype:0,data:eject|0xa00,time:1) == .pass)
        assert(key.process(subtype:8,data:eject|0xa00,time:1) == .toggle)
        assert(key.process(subtype:8,data:eject|0xa00,time:1.05) == .consume)
        assert(key.process(subtype:8,data:eject|0xa01,time:2) == .consume)
        assert(key.process(subtype:8,data:eject|0xb00,time:2.01) == .consume)
        assert(key.process(subtype:8,data:eject|0xa01,time:2.04) == .toggle)
        assert(key.process(subtype:8,data:eject|0xa00,time:4) == .toggle)
        var dedicated=EjectPress()
        assert(dedicated.process(subtype:10,data:0,time:1) == .toggle)
        assert(dedicated.process(subtype:10,data:0,time:1.04) == .consume)
        assert(dedicated.process(subtype:8,data:eject|0xa00,time:1.05) == .consume)
        assert(dedicated.process(subtype:10,data:0,time:1.34) == .toggle)
        assert(dedicated.process(subtype:11,data:0,time:2) == .pass)
        assert(dedicated.process(subtype:8,data:eject|0xa00,time:3) == .toggle)
        assert(dedicated.process(subtype:10,data:0,time:3.5) == .consume)
        var shared=EjectPress()
        let on=eject|0xa00,off=eject|0xb00
        for n in 0..<25 {
            let time=Double(n)*0.3+1
            assert(shared.process(subtype:8,data:on,time:time) == .toggle)
            assert(shared.process(subtype:8,data:on,time:time) == .consume)
            assert(shared.process(subtype:8,data:off,time:time+0.08) == .consume)
            assert(shared.process(subtype:8,data:off,time:time+0.08) == .consume)
            assert(shared.process(subtype:8,data:on,time:time) == .consume)
        }
        var onlyUp=EjectPress()
        assert(onlyUp.process(subtype:8,data:off,time:1) == .toggle)
        assert(onlyUp.process(subtype:8,data:off,time:1.03) == .consume)
        assert(onlyUp.process(subtype:8,data:off,time:1.6) == .toggle)
        var held=EjectPress()
        assert(held.process(subtype:10,data:0,time:1) == .toggle)
        assert(held.process(subtype:8,data:on,time:1.01) == .consume)
        assert(held.process(subtype:8,data:off,time:2.7) == .consume)
        var gate=EjectGate()
        assert(gate.accept(hardware:true,now:1))
        assert(!gate.accept(hardware:false,now:1.55))
        assert(gate.accept(hardware:true,now:1.65))
        assert(!gate.accept(hardware:false,now:1.7))
        assert(gate.accept(hardware:false,now:3))
        assert(!gate.accept(hardware:true,now:3.02))
        assert(gate.accept(hardware:true,now:3.25))
        print("Eject event filtering and repeat tests passed")
    }
}
