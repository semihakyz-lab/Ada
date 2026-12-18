import Foundation
@main enum MosaicTests {
    static func main(){
        for width in [1511,1921,2560] {
            let display=CGRect(x:-CGFloat(width),y:31,width:CGFloat(width),height:977)
            let frames=Mosaic.frames(Mosaic.patterns(3)[0],in:display,gap:0)
            precondition(frames[0].maxX==frames[1].minX && frames[1].maxX==frames[2].minX)
            var plan=PlacementPlan(3)
            var actual=Array(repeating:display,count:3)
            actual[2]=frames[0]
            precondition(plan.place(2,in:0,actual:actual[2],target:frames[0]))
            precondition(actual[0]==display && actual[1]==display && !plan.complete)
            plan=PlacementPlan(2)
            precondition(!plan.place(1,in:0,actual:display,target:frames[0]))
            precondition(!plan.place(1,in:0,actual:nil,target:frames[0]))
            precondition(!plan.place(1,in:0,actual:frames[0].offsetBy(dx:0.5,dy:0),target:frames[0]))
            precondition(actual[2]==frames[0])
            print("Shared edges",frames[0].maxX,frames[1].maxX)
        }
        let area=CGRect(x:-1920,y:55,width:1920,height:1001)
        for n in 1...6 {
            let patterns=Mosaic.patterns(n)
            precondition(!patterns.isEmpty)
            for boxes in patterns {
                precondition(boxes.count==n)
                precondition(abs(boxes.reduce(0){$0+$1.width*$1.height}-1)<0.00001)
                let frames=Mosaic.frames(boxes,in:area,gap:0)
                precondition(frames.reduce(0){$0+$1.width*$1.height}==area.width*area.height)
                for (i,rect) in frames.enumerated(){
                    precondition(area.contains(rect) && !rect.isEmpty)
                    for other in frames.prefix(i){precondition(rect.intersection(other).isEmpty)}
                }
            }
            print(n,patterns.count)
        }
        precondition(Mosaic.patterns(4)[0].allSatisfy{$0.size==CGSize(width:0.5,height:0.5)})
        precondition(Mosaic.patterns(7).isEmpty)
    }
}
