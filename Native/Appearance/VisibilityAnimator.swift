import AppKit
import QuartzCore

/// Animate the complete host (WebKit and SwiftUI together). The actual window
/// never changes its hit-test bounds or trips the panel's layout state machine.
final class VisibilityAnimator {
    private var timer: Timer?
    private var amount: CGFloat = 1
    private(set) var hiding = false

    func move(_ panel: NSPanel, visible: Bool, completion: @escaping () -> Void) {
        if timer != nil && hiding == !visible { return }
        timer?.invalidate()
        timer = nil
        hiding = !visible
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let duration = reduced ? 0.13 : (visible ? 0.38 : 0.24)
        let target: CGFloat = visible ? 1 : 0
        let start = amount
        if start == target {
            panel.alphaValue = target
            panel.ignoresMouseEvents = !visible
            if visible && !panel.isVisible {panel.orderFrontRegardless()}
            completion()
            return
        }
        let begun = ProcessInfo.processInfo.systemUptime
        panel.ignoresMouseEvents = true
        if visible && !panel.isVisible { panel.orderFrontRegardless() }
        let layer = panel.contentView?.layer
        let clock = Timer(timeInterval:1/60.0,repeats:true) { [weak self,weak panel] tick in
            guard let self=self,let panel=panel else {tick.invalidate();return}
            let t = min(1,(ProcessInfo.processInfo.systemUptime-begun)/duration)
            let k = reduced ? t : visible ? 1-pow(1-t,4) : t*t*t*(10+t*(-15+6*t))
            let progress = start+(target-start)*CGFloat(k)
            self.amount=progress
            panel.alphaValue=min(1,progress*1.18)
            if !reduced, let layer=layer {
                let lift=(layer.isGeometryFlipped ? -1.0 : 1.0) * layer.bounds.height * 0.44
                let anchor=layer.anchorPoint
                let shiftX=(0.5-anchor.x)*layer.bounds.width
                let shiftY=(0.5-anchor.y)*layer.bounds.height
                let sx=0.25+progress*0.75, sy=0.10+progress*0.90
                var transform=CGAffineTransform(translationX:shiftX*(1-sx), y:shiftY*(1-sy)+lift*(1-progress))
                transform=transform.scaledBy(x:sx,y:sy)
                CATransaction.begin();CATransaction.setDisableActions(true)
                layer.setAffineTransform(t>=1 ? .identity : transform)
                CATransaction.commit()
            }
            if t>=1 {
                tick.invalidate();self.timer=nil
                panel.ignoresMouseEvents = !visible
                completion()
            }
        }
        timer=clock
        RunLoop.main.add(clock,forMode:.common)
    }
}
