import Foundation

struct EjectPress {
    enum Result { case pass, consume, toggle }
    private var down=false
    private var last:TimeInterval = -10
    private var lastRelease:TimeInterval = -10
    private var lastDedicated:TimeInterval = -10
    mutating func process(subtype:Int,data:Int,time:TimeInterval)->Result {
        // IOKit IOLLEvent.h: NX_SUBTYPE_EJECT_KEY is a standalone
        // event. Its payload need not contain NX_KEYTYPE_EJECT.
        if subtype==10 {
            if time-lastDedicated < 0.18 || time-last < 0.85 {return .consume}
            lastDedicated=time
            return .toggle
        }
        // NX_SUBTYPE_AUX_CONTROL_BUTTONS uses the packed key code.
        guard subtype==8,(data>>16)&0xffff==14 else{return .pass}
        let phase=(data>>8)&0xff
        if phase==0x0b {
            // Some keyboards only deliver the release after the OS delay.
            let orphan = !down && time-lastRelease>0.18 && time-lastDedicated>0.85 && time-last>0.18
            down=false;lastRelease=time
            if orphan {last=time;return .toggle}
            return .consume
        }
        guard phase==0x0a else{return .pass}
        if time-lastDedicated < 0.18 {down=true;return .consume}
        if time<=last {return .consume}
        if down && (data&1 != 0 || time-last < 0.45){return .consume}
        down=true;last=time
        return .toggle
    }
}

// Some Apple keyboards deliver a delayed system event after the HID press.
struct EjectGate {
    private var hardwareTime = -10.0
    private var systemTime = -10.0
    mutating func accept(hardware:Bool,now:TimeInterval)->Bool {
        if hardware {
            guard now-hardwareTime > 0.09 else{return false}
            hardwareTime=now
            return now-systemTime > 0.12
        }
        guard now-hardwareTime > 1.1 else{return false}
        systemTime=now
        return true
    }
}
