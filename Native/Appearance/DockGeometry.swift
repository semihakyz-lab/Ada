import AppKit
#if !APP_STORE
import ApplicationServices
#endif

// Read only the Dock list's item bounds. Never request a permission here.
final class DockGeometry {
    private(set) var items=[(Int,CGRect)]()
#if !APP_STORE
    private var pending=false
    private var next=0.0
    func refresh(now:Double,near:Bool) {
        guard !pending,now>=next else{return}
        next=now+(near ? 0.12:0.85)
        guard AXIsProcessTrusted(),let pid=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.dock").first?.processIdentifier else {items=[];return}
        pending=true
        DispatchQueue.global(qos:.utility).async {
            let frames=Self.read(pid)
            DispatchQueue.main.async { [weak self] in
                self?.items=frames
                self?.pending=false
            }
        }
    }
    private static func read(_ pid:pid_t)->[(Int,CGRect)] {
        let dock=AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(dock,0.06)
        func children(_ el:AXUIElement)->[AXUIElement] {
            var result:CFTypeRef?
            guard AXUIElementCopyAttributeValue(el,kAXChildrenAttribute as CFString,&result) == .success else{return []}
            return result as? [AXUIElement] ?? []
        }
        var frames=[(Int,CGRect)]()
        let keys=[kAXPositionAttribute,kAXSizeAttribute] as CFArray
        var queue=[dock],cursor=0
        let deadline=ProcessInfo.processInfo.systemUptime+0.32
        while cursor<queue.count && cursor<24 {
            let list=queue[cursor];cursor+=1
            for item in children(list).prefix(128) {
                if ProcessInfo.processInfo.systemUptime>deadline {return frames}
                var role:CFTypeRef?
                guard AXUIElementCopyAttributeValue(item,kAXRoleAttribute as CFString,&role) == .success,
                      let type=role as? String else{continue}
                if ["AXList","AXGroup","AXScrollArea","AXWindow","AXToolbar"].contains(type) {
                    queue.append(item);continue
                }
                guard type=="AXDockItem" || (cursor>1 && ["AXButton","AXImage"].contains(type)) else{continue}
                var values:CFArray?
                AXUIElementSetMessagingTimeout(item,0.04)
                let status=AXUIElementCopyMultipleAttributeValues(item,keys,[],&values)
                if status == .cannotComplete {continue}
                guard status == .success, let pair=values as? [AnyObject],pair.count==2,
                      CFGetTypeID(pair[0])==AXValueGetTypeID(), CFGetTypeID(pair[1])==AXValueGetTypeID() else{continue}
                var p=CGPoint.zero,s=CGSize.zero
                guard AXValueGetValue(pair[0] as! AXValue,.cgPoint,&p), AXValueGetValue(pair[1] as! AXValue,.cgSize,&s),
                      min(s.width,s.height)>=16,max(s.width,s.height)<=240 else{continue}
                let r=CGRect(origin:p,size:s).insetBy(dx:s.width*0.1,dy:s.height*0.1)
                if !frames.contains(where:{$0.1==r}) {frames.append((-1-frames.count,r))}
            }

        }
        return frames
    }
#else
    func refresh(now:Double,near:Bool){}
#endif
}
