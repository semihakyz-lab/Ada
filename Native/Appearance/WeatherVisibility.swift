import AppKit
import ApplicationServices

// Keep only this lightweight probe running while precipitation is suspended.
final class WeatherVisibility:NSObject {
    private var timer:Timer?
    private var frame=CGRect.zero
    private var generation=0
    private var busy=false
    private var blocked=true
    private var changed:(()->Void)?
    private let worker=DispatchQueue(label:"ada.weather.display",qos:.utility)
    override init(){
        super.init()
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(spaceChanged),name:NSWorkspace.activeSpaceDidChangeNotification,object:nil)
    }
    deinit {timer?.invalidate();NSWorkspace.shared.notificationCenter.removeObserver(self)}
    func allows(_ screen:NSScreen?,changed:@escaping()->Void)->Bool {
        guard let screen=screen,let primary=NSScreen.screens.first else{
            guard timer != nil else{return false}
            timer?.invalidate();timer=nil;self.changed=nil;frame = .zero
            blocked=true;generation+=1;return false
        }
        self.changed=changed
        let next=CGRect(x:screen.frame.minX,y:primary.frame.maxY-screen.frame.maxY,width:screen.frame.width,height:screen.frame.height)
        if next != frame {
            generation+=1;frame=next;blocked=true
            timer?.invalidate()
            let t=Timer(timeInterval:0.45,repeats:true){[weak self] _ in self?.probe()}
            RunLoop.main.add(t,forMode:.common);timer=t;probe()
        }
        return !blocked
    }
    @objc private func spaceChanged(){
        guard timer != nil else{return}
        generation+=1;blocked=true;changed?();probe()
    }
    private func probe(){
        guard !busy,timer != nil else{return}
        busy=true
        let id=generation,display=frame
        let pid=NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
        worker.async {
            let hide=Self.check(display,pid)
            DispatchQueue.main.async { [weak self] in
                guard let self=self else{return}
                self.busy=false
                if self.generation != id {self.probe();return}
                if self.blocked != hide {self.blocked=hide;self.changed?()}
            }
        }
    }
    private static func check(_ screen:CGRect,_ pid:pid_t)->Bool {
        let list=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] ?? []
        for item in list {
            guard item["kCGWindowLayer"] as? Int == 0,
                  item["kCGWindowOwnerPID"] as? Int32 != getpid(),
                  (item["kCGWindowAlpha"] as? Double ?? 1)>0.05,
                  let b=item["kCGWindowBounds"] as? NSDictionary,
                  let r=CGRect(dictionaryRepresentation:b as CFDictionary) else{continue}
            if SkyDisplay.covered(r,screen:screen){return true}
        }
#if !APP_STORE
        guard pid>0,pid != getpid(),AXIsProcessTrusted() else{return false}
        let app=AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app,0.035)
        var value:CFTypeRef?
        guard AXUIElementCopyAttributeValue(app,kAXFocusedWindowAttribute as CFString,&value) == .success,
              let v=value,CFGetTypeID(v)==AXUIElementGetTypeID() else{return false}
        let window=v as! AXUIElement
        AXUIElementSetMessagingTimeout(window,0.035)
        guard AXUIElementCopyAttributeValue(window,"AXFullScreen" as CFString,&value) == .success,value as? Bool == true,
              AXUIElementCopyAttributeValue(window,kAXPositionAttribute as CFString,&value) == .success,
              let pos=value,CFGetTypeID(pos)==AXValueGetTypeID() else{return false}
        var point=CGPoint.zero
        return AXValueGetValue(pos as! AXValue,.cgPoint,&point) && screen.contains(point)
#else
        return false
#endif
    }
}
