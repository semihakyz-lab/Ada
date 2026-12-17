import AppKit
import ApplicationServices

// Only walk the desktop list, never Finder windows or file names.
final class FinderIcons {
    private var next=0.0
    private var pending=false
    private var generation=0
    private var icons=[CGRect]()
    func reset(){generation+=1;icons=[];next=0}
    func frames(_ now:Double)->[CGRect] {
#if !APP_STORE
        if !pending && now>=next {
            next=now+1.1
            guard AXIsProcessTrusted(),let pid=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.finder").first?.processIdentifier else {icons=[];return []}
            pending=true
            let token=generation
            DispatchQueue.global(qos:.utility).async {
                let result=Self.read(pid)
                DispatchQueue.main.async { [weak self] in
                    guard let self=self else{return}
                    self.pending=false
                    if self.generation==token {self.icons=result}
                }
            }
        }
#endif
        return icons
    }
#if !APP_STORE
    private static func read(_ pid:pid_t)->[CGRect] {
        let app=AXUIElementCreateApplication(pid)
        let deadline=ProcessInfo.processInfo.systemUptime+0.35
        let keys=[kAXRoleAttribute,kAXPositionAttribute,kAXSizeAttribute] as CFArray
        func children(_ e:AXUIElement)->[AXUIElement] {
            var out:CFArray?
            AXUIElementSetMessagingTimeout(e,0.03)
            guard AXUIElementCopyAttributeValues(e,kAXChildrenAttribute as CFString,0,192,&out) == .success else{return []}
            return out as? [AXUIElement] ?? []
        }
        var queue=children(app).map{($0,0)},index=0
        var desktop:CFTypeRef?
        if AXUIElementCopyAttributeValue(app,"AXDesktop" as CFString,&desktop) == .success,
           let desktop=desktop,CFGetTypeID(desktop)==AXUIElementGetTypeID() {
            queue.insert((desktop as! AXUIElement,0),at:0)
        }
        var frames=[CGRect]()
        while index<queue.count && index<360 && ProcessInfo.processInfo.systemUptime<deadline {
            let (node,depth)=queue[index];index+=1
            var data:CFArray?
            AXUIElementSetMessagingTimeout(node,0.025)
            guard AXUIElementCopyMultipleAttributeValues(node,keys,[],&data) == .success,
                  let a=data as? [AnyObject],a.count==3,let role=a[0] as? String else{continue}
            if role=="AXWindow" {
                var sub:CFTypeRef?
                if AXUIElementCopyAttributeValue(node,kAXSubroleAttribute as CFString,&sub) == .success,
                   (sub as? String)=="AXDesktop" {queue+=children(node).map{($0,depth+1)}}
                continue
            }
            if depth<7 && ["AXDesktop","AXScrollArea","AXList","AXGroup","AXBrowser","AXLayoutArea","AXGrid"].contains(role) {
                queue+=children(node).map{($0,depth+1)}
                continue
            }
            guard ["AXRow","AXLayoutItem","AXImage","AXIcon","AXButton","AXCell"].contains(role),
                  CFGetTypeID(a[1])==AXValueGetTypeID(),CFGetTypeID(a[2])==AXValueGetTypeID() else{continue}
            var p=CGPoint.zero,s=CGSize.zero
            guard AXValueGetValue(a[1] as! AXValue,.cgPoint,&p),AXValueGetValue(a[2] as! AXValue,.cgSize,&s),
                  min(s.width,s.height)>=16,max(s.width,s.height)<=300 else{continue}
            let side=min(s.width,s.height)*0.86
            let frame=CGRect(x:p.x+(s.width-side)/2,y:p.y+2,width:side,height:side)
            if !frames.contains(frame){frames.append(frame)}
        }
        return frames
    }
#endif
}
