import AppKit

/// Only outer window frames. No accessibility tree or WebKit content inspection.
final class WeatherColliders {
    private let finder=FinderIcons()
    private var pending=false
    private var generation=0
    private var desktop=[(Int,CGRect)]()
    private(set) var ready=false
    private(set) var dockFrame:CGRect?
    func reset(){
        finder.reset();generation+=1;desktop=[];ready=false;dockFrame=nil
    }
    func icons(_ now:Double,screen:CGRect,primary:CGRect)->[(Int,CGRect)] {
        finder.frames(now).enumerated().compactMap { i,rect in
            let r=rect.offsetBy(dx:-screen.minX,dy:screen.maxY-primary.maxY)
            return CGRect(origin:.zero,size:screen.size).intersects(r) ? (-3000-i,r):nil
        }
    }
    func collect(screen:CGRect,primary:CGRect,panel:NSPanel?)->[(Int,CGRect)] {
        if !pending {
            pending=true
            let token=generation
            let dockPID=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.dock").first?.processIdentifier
            DispatchQueue.global(qos:.userInitiated).async {
                let info=CGWindowListCopyWindowInfo([.optionOnScreenOnly],kCGNullWindowID) as? [[String:Any]]
                var frames=[(Int,CGRect)](),dock:CGRect?
                let bounds=CGRect(origin:.zero,size:screen.size)
                for item in info ?? [] {
                    guard let level=item["kCGWindowLayer"] as? Int,
                          let id=item["kCGWindowNumber"] as? Int,
                          let b=item["kCGWindowBounds"] as? NSDictionary,
                          let r=CGRect(dictionaryRepresentation:b as CFDictionary),
                          (item["kCGWindowAlpha"] as? Double ?? 1)>0.01 else{continue}
                    let local=r.offsetBy(dx:-screen.minX,dy:screen.maxY-primary.maxY)
                    guard bounds.intersects(local) else{continue}
                    if let pid=dockPID,item["kCGWindowOwnerPID"] as? Int32==pid,
                       level==Int(CGWindowLevelForKey(.dockWindow)),local.width>110,
                       local.height>15,local.height<250,local.maxY>=bounds.maxY-15 {
                        dock=local.intersection(bounds)
                    } else if level>=0 && level<Int(CGWindowLevelForKey(.dockWindow)) {
                        frames.append((id,local))
                    }
                }
                let valid=info != nil
                DispatchQueue.main.async { [weak self] in
                    guard let self=self else{return}
                    self.pending=false
                    guard token==self.generation else{return}
                    self.desktop=frames;self.dockFrame=dock;self.ready=valid
                }
            }
        }
        var frames=desktop
        if let p=panel,p.isVisible,p.alphaValue>0.01 {
            let f=p.frame
            frames.insert((WeatherLedge.islandID,CGRect(x:f.minX-screen.minX,y:screen.maxY-f.maxY,width:f.width,height:f.height)),at:0)
        }
        return frames
    }
}
