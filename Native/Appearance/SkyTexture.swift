import AppKit

// One transparent texture per scene shared by all the particle layers.
enum SkyTexture {
    static func make(_ mode:SkyMode)->CGImage? {
        guard mode.wet || mode == .wind || mode == .fog,
              let c=CGContext(data:nil,width:96,height:96,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{return nil}
        c.setLineCap(.round)
        if mode == .snow {
            c.translateBy(x:48,y:48)
            for _ in 0..<6 {
                for width:CGFloat in [11,6] {
                    c.setLineWidth(width)
                    c.setStrokeColor(width==11 ? NSColor.systemTeal.withAlphaComponent(0.35).cgColor:NSColor.white.cgColor)
                    c.move(to:.zero);c.addLine(to:CGPoint(x:0,y:41))
                    c.move(to:CGPoint(x:-11,y:32));c.addLine(to:CGPoint(x:0,y:21));c.addLine(to:CGPoint(x:11,y:32));c.strokePath()
                }
                c.rotate(by:.pi/3)
            }
        } else if mode == .wind || mode == .fog {
            for i in 0..<90 {
                let x=CGFloat(i)+3
                let f=sin(CGFloat(i)*CGFloat.pi/90)
                c.setLineWidth(1+f*6)
                c.setStrokeColor(NSColor.white.withAlphaComponent(f*0.93).cgColor)
                c.move(to:CGPoint(x:x,y:47+sin(x/15)*19))
                c.addLine(to:CGPoint(x:x+1,y:47+sin((x+1)/15)*19));c.strokePath()
            }
        } else {
            if mode == .hail {c.addEllipse(in:CGRect(x:3,y:3,width:90,height:90))}
            else {
                c.move(to:CGPoint(x:48,y:95))
                c.addCurve(to:CGPoint(x:48,y:2),control1:CGPoint(x:39,y:68),control2:CGPoint(x:-36,y:4))
                c.addCurve(to:CGPoint(x:48,y:95),control1:CGPoint(x:132,y:4),control2:CGPoint(x:57,y:68))
            }
            c.clip()
            let colors=[NSColor.white.cgColor,NSColor(red:0.64,green:0.88,blue:1,alpha:0.93).cgColor,NSColor(red:0.19,green:0.48,blue:0.8,alpha:0.73).cgColor,NSColor.white.cgColor]
            if let g=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors as CFArray,locations:[0,0.36,0.77,1]) {
                c.drawRadialGradient(g,startCenter:CGPoint(x:33,y:49),startRadius:1,endCenter:CGPoint(x:48,y:37),endRadius:43,options:[.drawsAfterEndLocation])
            }
            c.setFillColor(NSColor.white.cgColor);c.fillEllipse(in:CGRect(x:23,y:30,width:14,height:18))
        }
        return c.makeImage()
    }
}
