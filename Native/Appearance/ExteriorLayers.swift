import AppKit
import QuartzCore

/// The main panel lives below all ordinary windows. This additional mask
/// protects translucent panes, including during low-power and static modes.
final class DryWorkspace {
    private var previous=[CGRect]()
    private let mask=CAShapeLayer()
    func apply(to layer:CALayer,windows:[CGRect],ready:Bool) {
        layer.isHidden = !ready
        guard ready,previous != windows || layer.mask == nil else{return}
        previous=windows
        let bounds=layer.bounds,path=CGMutablePath()
        for r in ExteriorMask.openRects(in:bounds,excluding:windows) {
            path.addRect(CGRect(x:r.minX,y:bounds.height-r.maxY,width:r.width,height:r.height))
        }
        mask.frame=bounds;mask.path=path;mask.fillColor=NSColor.black.cgColor
        layer.mask=mask
    }
}

/// A separate click-through strip draws only on the Dock. Its backing
/// window is never enlarged to the full screen.
final class DockCaps {
    let tool=WeatherTool()
    private var panel:NSPanel?
    private var layers=[Int:CAShapeLayer]()
    private let root=CALayer()
    private let protection=DryWorkspace()
    private let container=CALayer()
    private var bounds=CGRect.zero
    func hide(){panel?.orderOut(nil);bounds = .zero;container.isHidden=true}
    deinit {panel?.orderOut(nil)}
    func align(_ dock:CGRect?,screen:CGRect,windows:[CGRect]){
        guard let dock=dock,dock.height>10,dock.width>30 else{hide();return}
        let area=dock.insetBy(dx:-6,dy:-64).intersection(CGRect(origin:.zero,size:screen.size)).integral
        let frame=CGRect(x:screen.minX+area.minX,y:screen.maxY-area.maxY,width:area.width,height:area.height)
        if panel==nil {
            let p=NSPanel(contentRect:frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
            p.isOpaque=false;p.backgroundColor = .clear;p.hasShadow=false;p.ignoresMouseEvents=true
            p.isReleasedWhenClosed=false;p.hidesOnDeactivate=false;p.animationBehavior = .none
            p.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.dockWindow))+1)
            p.collectionBehavior=[.canJoinAllSpaces,.stationary,.fullScreenNone,.ignoresCycle]
            p.contentView?.wantsLayer=true;p.contentView?.layer?.addSublayer(container)
            container.addSublayer(root);container.masksToBounds=true
            root.addSublayer(tool.root);tool.root.zPosition=50
            root.setAffineTransform(CGAffineTransform(scaleX:1,y:-1))
            panel=p
        }
        if bounds != area || panel?.frame != frame {
            bounds=area;panel?.setFrame(frame,display:false)
            container.frame=CGRect(origin:.zero,size:area.size);container.mask=nil
            root.bounds=area;root.position=CGPoint(x:area.width/2,y:area.height/2)
        }
        protection.apply(to:container,windows:windows.map{$0.offsetBy(dx:-area.minX,dy:-area.minY)},ready:true)
        if panel?.isVisible != true {panel?.orderFrontRegardless()}
    }
    func paint(_ edges:[WeatherLedge],kind:SkyMode) {
        guard !bounds.isEmpty else{return}
        var used=Set<Int>()
        for e in edges where e.id<0 && e.id >= -998 && e.height>0.1 {
            used.insert(e.id)
            let l=layers[e.id] ?? CAShapeLayer()
            if l.superlayer==nil {root.addSublayer(l);layers[e.id]=l}
            let path=CGMutablePath()
            for i in e.profile.indices where e.mask[i] && e.profile[i]>0.1 {
                let x=CGFloat(i)*e.width
                let start=e.rect.minX+x,y=e.rect.minY+e.corner(x)
                let end=start+e.width,y2=e.rect.minY+e.corner(x+e.width)
                if kind == .autumn {
                    if i%3==1 {path.addEllipse(in:CGRect(x:start-4,y:y-5,width:10,height:5))}
                    continue
                }
                path.move(to:CGPoint(x:start,y:y))
                path.addLine(to:CGPoint(x:start,y:y-e.edgeHeight(i)))
                path.addQuadCurve(to:CGPoint(x:end,y:y2-e.edgeHeight(i+1)),control:CGPoint(x:(start+end)/2,y:min(y,y2)-e.profile[i]*1.22))
                path.addLine(to:CGPoint(x:end,y:y2));path.closeSubpath()
            }
            l.path=path
            l.shadowPath=path;l.shadowRadius=1.7;l.shadowOffset=CGSize(width:0.5,height:1.7)
            l.shadowOpacity=0.38;l.shadowColor=NSColor(calibratedRed:0.04,green:0.19,blue:0.34,alpha:1).cgColor
            l.fillColor=(kind == .autumn ? NSColor.systemOrange:kind == .snow ? NSColor.white:NSColor.systemCyan.withAlphaComponent(0.74)).cgColor
            l.strokeColor=NSColor.white.withAlphaComponent(0.52).cgColor;l.lineWidth=0.6
        }
        for id in Array(layers.keys) where !used.contains(id){layers.removeValue(forKey:id)?.removeFromSuperlayer()}
    }
}
