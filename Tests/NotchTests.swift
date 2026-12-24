import Foundation

@main enum NotchTests {
    static func main(){
        let sizes=[(198,36),(284,54),(344,54),(408,148),(480,64),(684,424)]
        for (width,height) in sizes {
            for cap:CGFloat in [0,32,38] {
                let w=CGFloat(width),h=CGFloat(height)
                let ear=NotchContour.shoulder
                let rect=CGRect(x:ear,y:0,width:w,height:h)
                let p=NotchContour(body:rect,cap:cap).points
                // A real side wall must remain between the reverse curve and
                // the bottom corner, including the short AirPods banner.
                precondition(p[5].y-p[4].y >= 8)
                precondition(abs(p[4].x-p[8].x - (p[8].y-p[5].y)) < 0.001)
                if width==480 {precondition(p[4].x-p[8].x < 25)}
                precondition(p.count==17 && p.first==p.last)
                precondition(p[0] == .zero && p[1]==CGPoint(x:w+2*ear,y:0))
                for k in 1...8 {
                    let a=p[k],b=p[17-k]
                    precondition(abs(a.x+b.x-w-2*ear)<0.001 && a.y==b.y)
                }
                precondition(p[2].y==0 && p[3].x==p[4].x && p[4].x==p[5].x)
                precondition(p[5].x==p[6].x && p[7].y==h+cap && p[8].y==h+cap)
                for i in 2...8 {precondition(p[i].y>=p[i-1].y && p[i].x<=p[i-1].x)}
            }
        }
        for cap:CGFloat in [0,32,38] {
            let contours=sizes.map { w,h in
                NotchContour(body:CGRect(x:360-CGFloat(w)/2,y:0,width:CGFloat(w),height:CGFloat(h)),cap:cap).points
            }
            for a in contours {
                for b in contours where a != b {
                    for frame in 0...60 {
                        let t=CGFloat(frame)/60
                        let p=zip(a,b).map { u,v in CGPoint(x:u.x+(v.x-u.x)*t,y:u.y+(v.y-u.y)*t) }
                        precondition(p[5].y-p[4].y >= 7.999)
                        precondition(p[0]==p[16] && p[2].y==0 && p[15].y==0)
                        precondition(p[3].x==p[4].x && p[4].x==p[5].x && p[5].x==p[6].x)
                        for i in 2...8 {
                            precondition(p[i].y>=p[i-1].y && p[i].x<=p[i-1].x)
                            precondition(abs(p[i].x+p[17-i].x-720)<0.001)
                        }
                    }
                }
            }
        }
        print("18 notch configurations, 5490 morph frames passed")
    }
}
