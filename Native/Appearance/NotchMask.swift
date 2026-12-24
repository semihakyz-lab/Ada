import AppKit
import QuartzCore

final class NotchMask {
    private let mask=CAShapeLayer()
    private var full:CGPath?,compact:CGPath?
    private var previous:CGRect?
    private var previousOrigin:CGFloat?
    private var shrinking=false

    private func path(_ body:CGRect,cap:CGFloat,in view:NSView)->CGPath{
        let p=NotchContour(body:body,cap:cap).points.map{
            CGPoint(x:$0.x,y:view.isFlipped ? $0.y:view.bounds.height-$0.y)
        }
        let outline=CGMutablePath()
        outline.move(to:p[0])
        for i in stride(from:1,through:13,by:4){
            outline.addLine(to:p[i])
            outline.addCurve(to:p[i+3],control1:p[i+1],control2:p[i+2])
        }
        outline.closeSubpath()
        return outline
    }

    func layout(view:NSView,body:CGRect,cap:CGFloat,smallX:CGFloat){
        let old=previous
        let origin=view.window?.frame.minX ?? 0
        let shift=(previousOrigin ?? origin)-origin
        previousOrigin=origin
        previous=body
        guard body.minX>0 else{
            if view.layer?.mask === mask {view.layer?.mask=nil}
            mask.removeAllAnimations();full=nil;compact=nil;shrinking=false
            return
        }
        let small=CGRect(x:smallX,y:0,width:198,height:36)
        let dest=path(body,cap:cap,in:view)
        let source=path(small,cap:cap,in:view)
        CATransaction.begin();CATransaction.setDisableActions(true)
        defer{CATransaction.commit()}
        mask.frame=view.bounds
        mask.contentsScale=view.window?.backingScaleFactor ?? 2
        if view.layer?.mask !== mask {view.layer?.mask=mask}
        if let full=full,let compact=compact,full==dest,compact==source {return}
        mask.removeAllAnimations()
        full=dest;compact=source;shrinking=false
        mask.path=dest
        if let old=old,old.minX>0,old.width<body.width,old.height<=body.height {
            let offset=old.minX+shift
            let x=old.width==198 ? small.minX:offset
            let start=CGRect(origin:CGPoint(x:x,y:0),size:old.size)
            animate(from:path(start,cap:cap,in:view),to:dest,duration:body.width==684 ? 0.49:0.42)
        }
    }

    func contract(_ flag:Bool){
        guard let full=full,let compact=compact,shrinking != flag else{return}
        shrinking=flag
        let from=mask.presentation()?.path ?? mask.path ?? full
        let to=flag ? compact:full
        CATransaction.begin();CATransaction.setDisableActions(true)
        mask.path=to
        animate(from:from,to:to,duration:flag ? 0.21:0.32)
        CATransaction.commit()
    }

    private func animate(from:CGPath,to:CGPath,duration:Double){
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else{return}
        let a=CABasicAnimation(keyPath:"path")
        a.fromValue=from;a.toValue=to;a.duration=duration
        a.timingFunction=shrinking ? CAMediaTimingFunction(name:.easeInEaseOut):CAMediaTimingFunction(controlPoints:0.19,0.85,0.24,1)
        mask.add(a,forKey:"notch")
    }
}
