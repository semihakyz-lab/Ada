#if !APP_STORE
import AppKit
import IOKit.hid

/// Discover interfaces independently. Only open those advertising Consumer/Eject.
/// Never seize a device, request raw reports or subscribe to text input.
final class EjectHardware {
    private var manager: IOHIDManager?
    private var devices=[ObjectIdentifier:IOHIDDevice]()
    private var failed=Set<ObjectIdentifier>()
    private var held=Set<ObjectIdentifier>()
    private let match=[kIOHIDElementUsagePageKey:12,kIOHIDElementUsageKey:184] as CFDictionary
    var pressed: () -> Void = {}
    var active: Bool { manager != nil }
    var count:Int {devices.count}
    var blocked:Int {failed.count}
    private func attach(_ device:IOHIDDevice){
        let id=ObjectIdentifier(device)
        guard manager != nil,devices[id]==nil,
              let found=IOHIDDeviceCopyMatchingElements(device,match,0),CFArrayGetCount(found)>0 else{return}
        guard IOHIDDeviceOpen(device,0)==kIOReturnSuccess else{failed.insert(id);return}
        failed.remove(id)
        devices[id]=device
        IOHIDDeviceSetInputValueMatching(device,match)
        IOHIDDeviceRegisterInputValueCallback(device,{ context,result,_,value in
            guard result==kIOReturnSuccess,let context=context else{return}
            let element=IOHIDValueGetElement(value)
            guard IOHIDElementGetUsagePage(element)==12,IOHIDElementGetUsage(element)==184 else{return}
            let origin=IOHIDElementGetDevice(element)
            let owner=Unmanaged<EjectHardware>.fromOpaque(context).takeUnretainedValue()
            let key=ObjectIdentifier(origin)
            guard owner.devices[key] != nil else{return}
            if IOHIDValueGetIntegerValue(value)==0 {owner.held.remove(key)}
            else if owner.held.insert(key).inserted {owner.pressed()}
        },Unmanaged.passUnretained(self).toOpaque())
        IOHIDDeviceScheduleWithRunLoop(device,CFRunLoopGetMain(),CFRunLoopMode.commonModes.rawValue)
    }
    private func detach(_ device:IOHIDDevice){
        let id=ObjectIdentifier(device)
        failed.remove(id);held.remove(id)
        guard devices.removeValue(forKey:id) != nil else{return}
        IOHIDDeviceUnscheduleFromRunLoop(device,CFRunLoopGetMain(),CFRunLoopMode.commonModes.rawValue)
        IOHIDDeviceClose(device,0)
    }
    func start(){
        guard !active,CGPreflightListenEventAccess() else{return}
        // kIOHIDManagerOptionIndependentDevices. A failure on a separate
        // interface must not close the keyboard's Eject control.
        let m=IOHIDManagerCreate(kCFAllocatorDefault,0x8)
        manager=m
        let pointer=Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(m,{ctx,result,_,device in
            guard result==kIOReturnSuccess,let ctx=ctx else{return}
            Unmanaged<EjectHardware>.fromOpaque(ctx).takeUnretainedValue().attach(device)
        },pointer)
        IOHIDManagerRegisterDeviceRemovalCallback(m,{ctx,_,_,device in
            guard let ctx=ctx else{return}
            Unmanaged<EjectHardware>.fromOpaque(ctx).takeUnretainedValue().detach(device)
        },pointer)
        IOHIDManagerSetDeviceMatching(m,nil)
        IOHIDManagerScheduleWithRunLoop(m,CFRunLoopGetMain(),CFRunLoopMode.commonModes.rawValue)
        if IOHIDManagerOpen(m,0) != kIOReturnSuccess {stop()}
    }
    func stop(){
        guard let m=manager else{return}
        manager=nil
        IOHIDManagerUnscheduleFromRunLoop(m,CFRunLoopGetMain(),CFRunLoopMode.commonModes.rawValue)
        for device in Array(devices.values){detach(device)}
        IOHIDManagerClose(m,0)
        failed.removeAll()
    }
    deinit {stop()}
}
#endif
