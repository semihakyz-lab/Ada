import Foundation

// Normalized top-left coordinates are shared by the preview and AX placement.
enum Mosaic {
    static func patterns(_ count:Int)->[[CGRect]] {
        guard (1...6).contains(count) else{return []}
        let unit=CGRect(x:0,y:0,width:1,height:1)
        if count==1 {return [[unit]]}
        var result=[[CGRect]](),seen=Set<[Int]>()
        func append(_ cells:[CGRect]){
            let sorted=cells.sorted{ a,b in
                abs(a.minY-b.minY)<0.00001 ? a.minX<b.minX:a.minY<b.minY
            }
            let key=sorted.flatMap{[$0.minX,$0.minY,$0.width,$0.height]}.map{Int(($0*10000).rounded())}
            if seen.insert(key).inserted {result.append(sorted)}
        }
        func strip(_ sizes:[Int],_ horizontal:Bool){
            var boxes=[CGRect]()
            for (i,n) in sizes.enumerated(){
                for j in 0..<n {
                    let w=1/CGFloat(sizes.count),h=1/CGFloat(n)
                    let x=CGFloat(i)*w,y=CGFloat(j)*h
                    boxes.append(horizontal ? CGRect(x:y,y:x,width:h,height:w):CGRect(x:x,y:y,width:w,height:h))
                }
            }
            append(boxes)
        }
        for k in [3,2] where count%k==0 && count>k {strip(Array(repeating:count/k,count:k),false)}
        for mirror in [false,true] {strip(Array(repeating:1,count:count),mirror)}
        for mask in 0..<(1<<(count-1)){
            var sizes=[1]
            for i in 0..<(count-1){
                if mask & (1<<i) != 0 {sizes.append(1)}else{sizes[sizes.count-1]+=1}
            }
            for mirror in [false,true]{strip(sizes,mirror)}
        }
        if count==2 {
            for split:CGFloat in [1/3,2/3] {
                append([CGRect(x:0,y:0,width:split,height:1),CGRect(x:split,y:0,width:1-split,height:1)])
                append([CGRect(x:0,y:0,width:1,height:split),CGRect(x:0,y:split,width:1,height:1-split)])
            }
        }
        // All recursive equal-band cuts, including mixed subdivisions.
        func divide(_ r:CGRect,_ n:Int,_ axis:Bool)->[[CGRect]]{
            if n==1{return [[r]]}
            var all=[[CGRect]]()
            for mask in 1..<(1<<(n-1)){
                let bands=CGFloat(mask.nonzeroBitCount+1)
                var start=0,idx:CGFloat=0,partial=[[CGRect]()]
                for i in 1...n where i==n || mask & (1<<(i-1)) != 0 {
                    let w=axis ? r.width/bands:r.width,h=axis ? r.height:r.height/bands
                    let box=CGRect(x:r.minX+(axis ? idx*w:0),y:r.minY+(axis ? 0:idx*h),width:w,height:h)
                    let choices=divide(box,i-start,!axis)
                    partial=partial.flatMap{prev in choices.map{prev+$0}}
                    idx+=1;start=i
                }
                all+=partial
            }
            return all
        }
        for axis in [true,false]{for layout in divide(unit,count,axis){append(layout)}}
        return result
    }
    static func frames(_ boxes:[CGRect],in area:CGRect,gap:CGFloat)->[CGRect]{
        // Round the same absolute boundary once in AX points, never cell sizes.
        func boundary(_ f:CGFloat,_ length:CGFloat)->CGFloat {
            if f<=0{return 0}
            if f>=1{return length}
            return ((f*1e9).rounded()/1e9*length).rounded()
        }
        return boxes.map{r in
            let left=boundary(r.minX,area.width),right=boundary(r.maxX,area.width)
            let top=boundary(r.minY,area.height),bottom=boundary(r.maxY,area.height)
            return CGRect(x:area.minX+left,y:area.maxY-bottom,width:right-left,height:bottom-top)
        }
    }
}

struct PlacementPlan {
    private(set) var slots:[Int?]
    init(_ count:Int){slots=Array(repeating:nil,count:count)}
    mutating func place(_ window:Int,in index:Int,actual:CGRect?,target:CGRect)->Bool{
        guard slots.indices.contains(index),Self.matches(actual,target) else{return false}
        if let old=slots.firstIndex(of:window){slots[old]=nil}
        slots[index]=window
        return true
    }
    var complete:Bool {!slots.isEmpty && !slots.contains(nil)}
    static func matches(_ actual:CGRect?,_ target:CGRect)->Bool {
        guard let r=actual else{return false}
        return abs(r.minX-target.minX)<0.01 && abs(r.minY-target.minY)<0.01 &&
               abs(r.width-target.width)<0.01 && abs(r.height-target.height)<0.01
    }
}
