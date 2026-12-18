import Foundation
@main enum MosaicTests {
    static func main(){
        var plan=PlacementPlan(3)
        plan.assign(2,to:0);plan.assign(1,to:1);plan.assign(2,to:1)
        precondition(plan.slots == [1,2,nil] && !plan.complete)
        plan.assign(0,to:2)
        precondition(plan.complete && !PlacementPlan.matches(nil,.zero))
        precondition(!PlacementPlan.matches(CGRect(x:0,y:0,width:100,height:50),.zero))
        let area=CGRect(x:-1920,y:55,width:1920,height:1001)
        for n in 1...6 {
            let patterns=Mosaic.patterns(n)
            precondition(!patterns.isEmpty)
            for boxes in patterns {
                precondition(boxes.count==n)
                precondition(abs(boxes.reduce(0){$0+$1.width*$1.height}-1)<0.00001)
                let frames=Mosaic.frames(boxes,in:area,gap:8)
                for (i,rect) in frames.enumerated(){
                    precondition(area.contains(rect) && !rect.isEmpty)
                    for other in frames.prefix(i){precondition(!rect.intersects(other))}
                }
            }
            print(n,patterns.count)
        }
        precondition(Mosaic.patterns(4)[0].allSatisfy{$0.size==CGSize(width:0.5,height:0.5)})
        precondition(Mosaic.patterns(7).isEmpty)
    }
}
