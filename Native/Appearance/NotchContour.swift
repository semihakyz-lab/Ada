import Foundation

/// Top-down points. The two concave shoulders stay tangent to the display
/// and sides. The same eight segments are used throughout the morph.
struct NotchContour {
    static let shoulder:CGFloat=10
    let points:[CGPoint]
    init(body:CGRect,cap:CGFloat){
        let l=body.minX,r=body.maxX,b=body.height+cap
        let s=Self.shoulder
        // Grow gently from the idle contour. Short banners retain a
        // straight side below each shoulder instead of curling into a pill.
        let radius=max(0,min(30,18+(body.height-36)*0.20,b-s,body.width/2))
        // Longer handles soften the curvature change at the straight edges.
        let k:CGFloat=0.66
        points=[
            CGPoint(x:l-s,y:0),CGPoint(x:r+s,y:0),
            CGPoint(x:r+s-k*s,y:0),CGPoint(x:r,y:s-k*s),CGPoint(x:r,y:s),
            CGPoint(x:r,y:b-radius),
            CGPoint(x:r,y:b-radius+k*radius),CGPoint(x:r-radius+k*radius,y:b),CGPoint(x:r-radius,y:b),
            CGPoint(x:l+radius,y:b),
            CGPoint(x:l+radius-k*radius,y:b),CGPoint(x:l,y:b-radius+k*radius),CGPoint(x:l,y:b-radius),
            CGPoint(x:l,y:s),
            CGPoint(x:l,y:s-k*s),CGPoint(x:l-s+k*s,y:0),CGPoint(x:l-s,y:0)
        ]
    }
}
