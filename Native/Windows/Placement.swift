import Foundation

struct IslandPosition {
    var alignment: String
    var x: CGFloat
    var y: CGFloat

    // A notch is anchored to the physical display, independent of the menu bar.
    // Keep the saved vertical offset for floating themes.
    func layout(on screen:CGRect, size:CGSize, safeTop:CGFloat, menu:CGFloat,
                shape:String, airPods:Bool) -> (rect:CGRect, cap:CGFloat, docked:Bool) {
        let manual = shape == "notch"
        let centered = alignment == "center" && x == 0 && (manual || y == 0)
        let hardware = safeTop > 0 && centered && (manual || shape == "auto")
        let docked = manual || hardware
        let cap:CGFloat = hardware ? safeTop : 0
        let inset:CGFloat = docked ? 0 : max(safeTop,menu) + 6
        var placement=self
        if docked { placement.y=0 }
        let bounds=placement.frame(on:screen,size:CGSize(width:size.width,height:size.height+cap),
                                   topInset:inset,airPods:airPods)
        return (bounds,cap,docked)
    }

    func frame(on screen: CGRect, size: CGSize, topInset: CGFloat, airPods: Bool) -> CGRect {
        let margin: CGFloat = 10
        let anchor: CGFloat
        switch alignment {
        case "left": anchor = screen.minX + margin + 99
        case "right": anchor = screen.maxX - margin - 99
        default: anchor = screen.midX
        }
        let wanted = anchor + x - size.width/2
        let edge = min(margin, max(0,(screen.width-size.width)/2))
        let left = max(screen.minX+edge,min(wanted,screen.maxX-edge-size.width))
        // Reserve space for the largest menu, keeping the same top edge in all states.
        let offset = min(max(0,y),max(0,screen.height-topInset-424-10))
        let top = screen.maxY-topInset-offset
        return CGRect(x:left.rounded(),y:(top-size.height).rounded(),width:size.width,height:size.height)
    }
}
