import Foundation

@main struct LayoutTests {
    static func main() {
        for width in [1280,1513,1920,2560,5120] {
            for gap in 0...16 {
                let s=CGRect(x:-210,y:46,width:width,height:882)
                func rect(_ z:SnapZone)->CGRect {z.frame(in:s,gap:CGFloat(gap))}
                for z in SnapZone.allCases { precondition(s.contains(rect(z))) }
                for pair in [(SnapZone.left,SnapZone.right),(.leftWide,.last),(.first,.rightWide),(.first,.middle),(.middle,.last)] {
                    precondition(rect(pair.1).minX-rect(pair.0).maxX==CGFloat(gap))
                }
                precondition(rect(.full).width==s.width-CGFloat(gap*2))
                precondition(abs(rect(.focus).midX-s.midX)<1)
            }
        }
        print("85 screen and gap combinations passed")
    }
}
