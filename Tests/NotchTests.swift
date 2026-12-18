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
        print("18 notch configurations passed")
    }
}
