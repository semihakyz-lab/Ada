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
        for list in children(dock).prefix(2) {
            for (i,item) in children(list).prefix(96).enumerated() {
                var values:CFArray?
                AXUIElementSetMessagingTimeout(item,0.04)
                let status=AXUIElementCopyMultipleAttributeValues(item,keys,[],&values)
                if status == .cannotComplete {return []}
                guard status == .success, let pair=values as? [AnyObject],pair.count==2,
                      CFGetTypeID(pair[0])==AXValueGetTypeID(), CFGetTypeID(pair[1])==AXValueGetTypeID() else{continue}
                var p=CGPoint.zero,s=CGSize.zero
                guard AXValueGetValue(pair[0] as! AXValue,.cgPoint,&p), AXValueGetValue(pair[1] as! AXValue,.cgSize,&s),
                      min(s.width,s.height)>=16,max(s.width,s.height)<=240 else{continue}
                let r=CGRect(origin:p,size:s).insetBy(dx:s.width*0.1,dy:s.height*0.1)
                frames.append((-1-i,r))
            }
            if !frames.isEmpty {break}
        }
        return frames
    }
#else
    func refresh(now:Double,near:Bool){}
#endif
}
