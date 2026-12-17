import Foundation

enum WeatherPanelBounds {
    static func origin(_ proposed:CGPoint,size:CGSize,area:CGRect)->CGPoint {
        let inset=area.insetBy(dx:8,dy:8)
        let x=max(inset.minX,min(proposed.x,inset.maxX-size.width))
        // Keep the title and close control reachable even on a short display.
        let y=min(inset.maxY-size.height,max(proposed.y,inset.minY))
        return CGPoint(x:x,y:y)
    }
}
