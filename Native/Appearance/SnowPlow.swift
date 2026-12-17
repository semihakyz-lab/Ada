import AppKit
import QuartzCore

/// A perspective tool anchored beside the system cursor. The macOS hotspot
/// and every mouse event still belong to the application underneath.
final class WeatherTool {
    enum Head {case shovel,wiper,scraper,brush}
    let root=CATransformLayer()
    private var facing:CGFloat=1
    private var head:Head?
    private let model=CATransformLayer()
    private let chrome=[NSColor.darkGray,.white,.lightGray,.gray,.white]
    init(){root.addSublayer(model);root.isHidden=true}
    func build(_ kind:SkyMode){
        let next:Head=kind == .autumn ? .brush:kind == .snow ? .shovel:kind.frozen ? .scraper:.wiper
        if head==next {return}
        head=next
        model.sublayers?.forEach{$0.removeFromSuperlayer()}
        func part(_ w:CGFloat,_ h:CGFloat,_ y:CGFloat,_ z:CGFloat,_ colors:[NSColor],_ round:CGFloat=2){
            let l=CAGradientLayer()
            l.bounds=CGRect(x:0,y:0,width:w,height:h);l.position=CGPoint(x:0,y:y)
            l.startPoint=CGPoint(x:0,y:0.5);l.endPoint=CGPoint(x:1,y:0.5)
            l.colors=colors.map{$0.cgColor};l.cornerRadius=round;l.zPosition=z
            l.borderWidth=0.55;l.borderColor=NSColor.black.withAlphaComponent(0.45).cgColor
            model.addSublayer(l)
        }
        let grip:[NSColor]=[.black,.gray,.darkGray,.black]
        part(5,26,-17,0,chrome)
        part(8,18,-30,1,next == .shovel ? [.brown,.systemOrange,.brown]:grip,4)
        switch next {
        case .shovel:
            for j in 0...3 {part(25,21,-10,CGFloat(j),j==3 ? chrome:grip,4)}
            for x:CGFloat in [-7,0,7] {
                let rib=CALayer();rib.frame=CGRect(x:x,y:-17,width:1.4,height:14)
                rib.zPosition=4;rib.backgroundColor=NSColor.white.withAlphaComponent(0.72).cgColor
                model.addSublayer(rib)
            }
            part(27,3,0,5,chrome)
        case .wiper:
            part(44,6,-5,2,chrome)
            part(46,3,-1,1,[.black,.darkGray,.black])
            part(10,11,-11,3,chrome)
        case .scraper:
            for i in 0...9 {part(CGFloat(10+i*2),2,CGFloat(i)-11,CGFloat(i)*0.25,[.systemTeal,.white,.systemBlue],0.5)}
            part(32,3,-1,3,chrome)
        case .brush:
            for j in 0..<16 {
                let l=CAGradientLayer()
                l.bounds=CGRect(x:0,y:0,width:2,height:14)
                l.position=CGPoint(x:CGFloat(j)*2-15,y:-7)
                l.colors=[NSColor.brown.cgColor,NSColor.systemOrange.cgColor,NSColor.systemYellow.cgColor]
                l.setAffineTransform(CGAffineTransform(rotationAngle:(8-CGFloat(j))*0.025))
                model.addSublayer(l)
            }
            part(32,6,-15,3,[.brown,.systemOrange,.brown]);part(21,3,-19,3,chrome)
        }
    }
    func follow(_ point:CGPoint,dx:CGFloat,visible:Bool,dt:CGFloat){
        root.isHidden = !visible
        guard visible else{return}
        if abs(dx)>0.4 {facing=dx<0 ? -1:1}
        root.position=CGPoint(x:point.x,y:point.y-2)
        var t=CATransform3DIdentity;t.m34 = -1/115
        t=CATransform3DRotate(t,-facing*0.58,0,0,1)
        t=CATransform3DRotate(t,min(0.6,0.2+abs(dx)*0.012),1,0,0)
        model.transform=t
    }
}
