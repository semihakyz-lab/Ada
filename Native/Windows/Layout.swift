import Foundation

enum SnapZone: String, CaseIterable, Codable {
    case left = "Sol ½", right = "Sağ ½", full = "Tam", focus = "Odak"
    case leftWide = "Sol ⅔", rightWide = "Sağ ⅔"
    case first = "Sol ⅓", middle = "Orta ⅓", last = "Sağ ⅓"

    func frame(in screen: CGRect, gap: CGFloat) -> CGRect {
        let g = min(16,max(0,gap))
        let area = screen.insetBy(dx:g,dy:g)
        func part(_ index: Int, _ count: Int, _ span: Int = 1) -> CGRect {
            let step = (area.width+g)/CGFloat(count)
            let x = (area.minX+step*CGFloat(index)).rounded()
            let right = (area.minX+step*CGFloat(index+span)-g).rounded()
            return CGRect(x:x,y:area.minY,width:right-x,height:area.height)
        }
        switch self {
        case .left: return part(0,2)
        case .right: return part(1,2)
        case .full: return area
        case .focus: return area.insetBy(dx:area.width*0.15,dy:area.height*0.085).integral
        case .leftWide: return part(0,3,2)
        case .rightWide: return part(1,3,2)
        case .first: return part(0,3)
        case .middle: return part(1,3)
        case .last: return part(2,3)
        }
    }
}
