import Foundation

enum SkyMode:String,CaseIterable {
    case live="Güncel hava",sun="Güneş",night="Yıldızlı gece",partly="Parçalı bulut",cloud="Bulut",fog="Sis",wind="Rüzgâr",drizzle="Çisenti",rain="Yağmur",snow="Kar",ice="Donan yağmur",hail="Dolu",storm="Fırtına",frost="Buz ve kırağı",autumn="Sonbahar"
    static func current(_ code:Int,day:Bool,wind:Int)->Self? {
        switch code {
        case 0:return wind>=32 ? .wind : day ? .sun : .night
        case 1,2:return .partly
        case 3:return .cloud
        case 45,48:return .fog
        case 51,53,55:return .drizzle
        case 56,57,66,67:return .ice
        case 61,63,65,80,81,82:return .rain
        case 71,73,75,77,85,86:return .snow
        case 95:return .storm
        case 96,99:return .hail
        default:return nil
        }
    }
    var frozen:Bool { self == .snow || self == .ice || self == .frost || self == .hail }
    var wet:Bool {self == .autumn || frozen || self == .rain || self == .drizzle || self == .storm}
    var speed:CGFloat {
        switch self {
        case .snow:return 72
        case .frost:return 118
        case .autumn:return 380
        case .drizzle:return 250
        case .storm:return 810
        case .hail:return 490
        case .rain,.ice:return 570
        default:return 0
        }
    }
}

struct WeatherLedge {
    static let floorID = -2999
    static let islandID=1 << 40
    let id:Int
    let rect:CGRect
    var profile=[CGFloat]()
    var cooldown=[CGFloat]()
    var shake=WindowShake()
    var clearance=[CGFloat]()
    var fracture=[CGFloat](repeating:0,count:2)
    var cycles=[Int](repeating:0,count:2)
    // A ledge under another window fills the gap, then feeds its exposed sides.
    mutating func conform() {
        guard !clearance.isEmpty else{return}
        var i=0
        while i<profile.count {
            if !mask[i] || cooldown[i]>0 || !clearance[i].isFinite {i+=1;continue}
            let start=i
            while i<profile.count && mask[i] && cooldown[i]<=0 && clearance[i].isFinite {i+=1}
            let left=start>0 && mask[start-1] && cooldown[start-1]<=0
            let right=i<profile.count && mask[i] && cooldown[i]<=0
            guard left || right else{continue}
            for j in start..<i where profile[j]>clearance[j] {
                let target=left && (!right || j-start<i-j) ? start-1:i
                profile[target]+=profile[j]-clearance[j]
                profile[j]=clearance[j]
            }
        }
    }
    var radius:CGFloat=0
    func corner(_ x:CGFloat)->CGFloat {
        let d=max(0,radius-min(x,rect.width-x))
        return radius-sqrt(max(0,radius*radius-d*d))
    }
    func edgeHeight(_ i:Int)->CGFloat {
        let left=i>0 && mask[i-1] ? profile[i-1]:0
        let right=i<mask.count && mask[i] ? profile[i]:0
        let distance=min(CGFloat(i)*width,rect.width-CGFloat(i)*width)
        let taper=min(1,sqrt(max(0,distance/max(1,radius))))
        let h=(left+right)*0.5*taper
        if clearance.isEmpty {return h}
        return min(h,clearance[max(0,i-1)],clearance[min(i,mask.count-1)])
    }
    // Pool adjacent violations on the slope-adjusted heights in both directions.
    // Each merged ramp preserves area. Cooldown blocks fresh snowfall, not gravity.
    mutating func settle(frozen:Bool) {
        guard profile.count>1 else{return}
        let slope=width*(frozen ? 0.48:0.155)
        var needsWork=false
        for i in 1..<profile.count where mask[i] && mask[i-1] {
            if abs(profile[i]-profile[i-1])>slope+0.00001 {needsWork=true;break}
        }
        guard needsWork else{return}
        var blocks=[(mean:CGFloat,count:Int)]()
        blocks.reserveCapacity(profile.count)
        for rev in [false,true] {
            func index(_ j:Int,_ count:Int)->Int {rev ? count-1-j:j}
            var j=0
            let n=profile.count
            while j<n {
                if !mask[index(j,n)] {j+=1;continue}
                let first=j
                blocks.removeAll(keepingCapacity:true)
                while j<n && mask[index(j,n)] {
                    var mean=profile[index(j,n)]-CGFloat(j-first)*slope
                    var size=1
                    while let last=blocks.last,last.mean<mean {
                        blocks.removeLast()
                        mean=(mean*CGFloat(size)+last.mean*CGFloat(last.count))/CGFloat(size+last.count)
                        size+=last.count
                    }
                    blocks.append((mean,size))
                    j+=1
                }
                var k=first
                for block in blocks {
                    for _ in 0..<block.count {
                        profile[index(k,n)]=max(0,block.mean+CGFloat(k-first)*slope)
                        k+=1
                    }
                }
            }
        }
    }
    mutating func spill(snow:Bool=false,dt:CGFloat=1/30)->[(CGPoint,CGFloat,CGFloat)] {
        guard profile.count>1 else{return []}
        var result=[(CGPoint,CGFloat,CGFloat)]()
        for i in [0,profile.count-1] where mask[i] && cooldown[i]<=0 {
            let right=i != 0
            let k=right ? 1:0
            var excess:CGFloat=0
            if snow {
                // Cohesive slab: failure depends on sustained load, not each new flake.
                let n=min(profile.count/2,max(2,Int(24/width)))
                let direction=right ? -1:1
                var cells=[Int]()
                for j in 0..<n {
                    let index=i+j*direction
                    guard mask[index],cooldown[index]<=0 else{break}
                    cells.append(index)
                }
                let phase=CGFloat(id%197)*2.37+CGFloat(cycles[k])*3.71+CGFloat(k)*1.81
                let strength=(rect.width<100 ? 11.0:19.0)+3.5*sin(phase)
                let load=cells.reduce(CGFloat.zero){$0+profile[$1]}/CGFloat(cells.count)
                guard load>strength else{fracture[k]=max(0,fracture[k]-dt);continue}
                fracture[k]+=dt*min(2,0.52+(load-strength)/strength)
                guard fracture[k]>=1 else{continue}
                fracture[k]=0;cycles[k]+=1
                for (j,index) in cells.enumerated() {
                    let part=profile[index]*(0.64+0.1*cos(phase))*(1-CGFloat(j)/CGFloat(cells.count))
                    profile[index]-=part;excess+=part
                }
            } else {
                excess=profile[i]-5
                guard excess>0.15 else{continue}
                profile[i]-=excess
            }
            let pt=CGPoint(x:right ? rect.maxX:rect.minX,y:rect.minY+radius*0.35)
            result.append((pt,right ? 1:-1,excess))
        }
        return result
    }
    var height:CGFloat {profile.max() ?? 0}
    func slot(_ x:CGFloat)->Int {max(0,min(mask.count-1,Int((x-rect.minX)/width)))}
    func surface(_ x:CGFloat)->CGFloat {
        let local=max(0,min(rect.width,x-rect.minX)),i=slot(x)
        let t=local/width-CGFloat(i)
        return max(0,rect.minY+corner(local)-edgeHeight(i)*(1-t)-edgeHeight(i+1)*t)
    }
    // Project the final few centimetres of flight onto a stagnation zone.
    // Concentrate the incoming flux without duplicating flakes or crossing a mask.
    func driftSlot(_ index:Int,wind:CGFloat)->Int {
        guard abs(wind)>0.01 else{return index}
        let direction=wind>0 ? 1:-1
        let distance=CGFloat(wind>0 ? index:profile.count-1-index)*width+width/2
        let reach=min(rect.width*0.66,65+abs(wind)*0.45)
        guard distance<reach else{return index}
        let core=min(reach*0.38,radius+reach*0.12)
        let capture=abs(wind)/(abs(wind)+44)
        let weight=capture*exp(-pow((distance-core)/(reach*0.48),2))
        let shift=Int(((core-distance)*weight/width).rounded())*direction
        let target=index+shift
        guard shift != 0,mask.indices.contains(target) else{return index}
        for i in min(index,target)...max(index,target) where !mask[i] || cooldown[i]>0 {return index}
        return target
    }
    // Thresholded saltation. Traverse upwind so a grain only moves once per tick.
    mutating func transportSnow(wind:CGFloat,dt:CGFloat){
        let speed=abs(wind)
        guard speed>38,dt>0,profile.count>1 else{return}
        let sign=wind>0 ? 1:-1
        let flux=min(0.45,dt*(speed-38)*0.006/width)
        for j in 1..<profile.count {
            let from=wind>0 ? profile.count-1-j:j
            let to=from+sign
            guard mask[from],mask[to],cooldown[from]<=0,cooldown[to]<=0 else{continue}
            let d=CGFloat(profile.count-1-j)*width
            let shelter=min(1,d/max(1,radius*2+8))
            let slope=(profile[from]-profile[to])/width
            let moved=min(2,max(0,profile[from]-0.65))*flux*shelter*min(1.5,max(0,1+slope*2))
            profile[from]-=moved
            profile[to]+=moved
        }
    }
    mutating func deposit(_ x:CGFloat, frozen:Bool,intensity:CGFloat=1,wind:CGFloat=0){
        guard visible(x) else{return}
        let source=slot(x)
        if cooldown[source]>0 {return}
        let center=frozen ? driftSlot(source,wind:wind):source
        let range=frozen ? 3:5
        let mass=(frozen ? 0.36:0.075)*max(0.01,min(1,intensity))
        profile[center]+=mass
        for step in [-1,1] {
            for d in 1...range {
                let i=center+d*step
                guard mask.indices.contains(i),mask[i],cooldown[i]<=0 else{break}
                profile[i]+=mass*(1-CGFloat(d)/CGFloat(range+1))
            }
        }
    }
    // Volume in square screen points, independent of each ledge's sampling pitch.
    mutating func clearSweep(from:CGPoint,to:CGPoint,radius:CGFloat=64,frozen:Bool=true)->[SweepLoad] {
        guard max(from.y,to.y)>=rect.minY-height-radius,min(from.y,to.y)<=rect.minY+radius else{return []}
        let dx=to.x-from.x,dy=to.y-from.y,d2=dx*dx+dy*dy
        guard d2>0.15 else{return []}
        var runs=[SweepLoad]()
        var i=0
        while i<profile.count {
            if !mask[i] {i+=1;continue}
            let first=i
            var lo=profile.count,hi = -1,volume:CGFloat=0
            while i<profile.count && mask[i] {
                defer {i+=1}
                let x=rect.minX+(CGFloat(i)+0.5)*width
                let base=rect.minY+corner(x-rect.minX)
                let y=max(base-profile[i],min(base,from.y+dy*max(0,min(1,dx == 0 ? 0.5:(x-from.x)/dx))))
                let u=max(0,min(1,((x-from.x)*dx+(y-from.y)*dy)/d2))
                let distance=hypot(x-from.x-u*dx,y-from.y-u*dy)
                guard distance<radius else{continue}
                lo=min(lo,i);hi=max(hi,i)
                // A pass over the crest only takes the layer within blade reach.
                let bladeBottom=from.y+u*dy+sqrt(max(0,radius*radius-pow(x-from.x-u*dx,2)))
                let reachable=max(0,profile[i]-max(0,base-bladeBottom))
                let cut=reachable*min(1,(radius-distance)/(radius*0.25))
                volume+=cut*width;profile[i]-=cut
                cooldown[i]=3.2
            }
            guard volume>0 else{continue}
            // Downward strokes part the bank. A sideways stroke rolls it ahead.
            let right=0.5+0.5*max(-1,min(1,dx*2/sqrt(d2)))
            for side in [-1,1] {
                let mass=volume*(side>0 ? right:1-right)
                guard mass>0 else{continue}
                let start=side>0 ? hi+1:lo-1
                let count=min(frozen ? 5:9,side>0 ? i-start:start-first+1)
                let x=rect.minX+CGFloat(side>0 ? hi+1:lo)*width
                let point=CGPoint(x:x,y:surface(x))
                if count>0 {
                    let total=CGFloat(count*(count+1))/2
                    for n in 0..<count {
                        let k=start+n*side
                        profile[k]+=mass/width*CGFloat(count-n)/total
                        cooldown[k]=0
                    }
                }
                runs.append(SweepLoad(p:point,side:CGFloat(side),area:mass,falling:count==0))
            }
        }
        if !runs.isEmpty {settle(frozen:frozen)}
        return runs
    }
    var mask=[Bool]()
    var width:CGFloat {rect.width/CGFloat(mask.count)}
    func visible(_ x:CGFloat)->Bool {
        guard x>=rect.minX,x<rect.maxX,!mask.isEmpty else{return false}
        return mask[min(mask.count-1,Int((x-rect.minX)/width))]
    }
    // Top-left coordinates. Windows arrive front to back. Never draw a
    // deposit on an edge covered by another app.
    static func build(_ windows:[(Int,CGRect)],old:[Self],screen:CGRect)->[Self] {
        var result=[Self](),above=[CGRect]()
        for (id,r) in windows where r.intersects(screen) && (id<0 ? min(r.width,r.height)>=12 : r.width>=30 && r.height>=20) {
            // Retired IDs represented WebKit/AX controls and the screen floor.
            guard id > -999 || id <= -3000 || id == floorID else{continue}
            defer {above.append(r)}
            guard r.minY<screen.maxY,id==islandID || (r.minY>8 && (id<0 || (r.width>=110 && r.height>=48))) else{continue}
            let count=(id<0 && id > -998) || id <= -3000 ? 12:min(360,max(5,Int(r.width/7))),unit=r.width/CGFloat(count)
            let previous=old.first(where:{$0.id==id})
            var edge=Self(id:id,rect:r)
            let icon=(id<0 && id > -998) || id <= -3000
            let estimate:CGFloat=id == floorID ? 0:icon ? r.width*0.22:id>0 ? 14:7
            edge.radius=min(r.width/2,r.height/2,estimate)
            edge.cooldown=Array(repeating:0,count:count)
            if let values=previous?.cooldown,values.count==count {edge.cooldown=values}
            edge.shake=previous?.shake ?? WindowShake()
            if let old=previous {edge.fracture=old.fracture;edge.cycles=old.cycles}
            let roofs=windows.compactMap { key,box -> CGRect? in
                guard key != id,box.maxY<=r.minY,box.maxX>r.minX,box.minX<r.maxX else{return nil}
                return box
            }
            if let values=previous?.profile,values.count==count {edge.profile=values}
            else if let previous=previous,!previous.profile.isEmpty {
                edge.profile=(0..<count).map{previous.profile[$0*previous.profile.count/count]}
            } else {edge.profile=Array(repeating:0,count:count)}
            for i in 0..<count {
                let test=CGRect(x:r.minX+CGFloat(i)*unit,y:r.minY-13,width:unit,height:14)
                if !roofs.isEmpty {
                    var gap=CGFloat.infinity
                    for roof in roofs where roof.minX<test.maxX && roof.maxX>test.minX {
                        gap=min(gap,r.minY-roof.maxY)
                    }
                    edge.clearance.append(gap)
                }
                edge.mask.append(!above.contains{$0.intersects(test)})
            }
            if edge.mask.contains(true){result.append(edge)}
        }
        return result.sorted{$0.rect.minY<$1.rect.minY}
    }
    func catches(_ from:CGPoint,_ to:CGPoint)->Bool {
        guard from.y<=rect.minY+radius,!mask.isEmpty else{return false}
        guard max(from.x,to.x)>=rect.minX,min(from.x,to.x)<rect.maxX else{return false}
        let top=surface(to.x)
        guard from.y<=top,to.y>=top,to.y>from.y else{return false}
        return visible(from.x+(top-from.y)*(to.x-from.x)/(to.y-from.y))
    }
}

struct SkyParticle {
    var p:CGPoint
    var drift:CGFloat=0
    var lift:CGFloat=0
    var phase:CGFloat
    var bounced=false
    mutating func step(dt:CGFloat,t:CGFloat,cursor:CGPoint,motion:CGFloat,fall:CGFloat,breeze:CGFloat) {
        let dx=p.x-cursor.x,dy=p.y-cursor.y
        let distance=max(1,hypot(dx,dy))
        if motion>0 && distance<172 {
            let push=(1-distance/172)*motion*dt*5400
            drift+=dx/distance*push
            lift+=dy/distance*push
        }
        let drag=exp(-dt*3.8)
        drift*=drag;lift*=drag
        let wave=sin(t*1.6+phase)
        p.x+=(breeze+drift+wave*(fall>150 ? 2:17))*dt
        p.y+=(fall+lift+(fall==0 ? wave*6:0))*dt
    }
}

struct WindowShake {
    private var pivot:CGFloat?
    private var direction:CGFloat=0
    private var reversals=0
    private var last:Double=0
    mutating func sample(_ x:CGFloat,now:Double,dragging:Bool)->Bool {
        guard dragging,let start=pivot,now-last<0.52 else{
            pivot=x;last=now;direction=0;reversals=0;return false
        }
        let d=x-start
        guard abs(d)>=32 else{return false}
        let next:CGFloat=d>0 ? 1:-1
        if direction != 0 && next != direction {reversals+=1}
        direction=next;pivot=x;last=now
        if reversals<2 {return false}
        reversals=0;direction=0;return true
    }
}

// Left-to-right airflow. Split before a leading face, accelerate over
// exposed edges and roll back into the low-speed wake behind them.
enum SkyFlow {
    static func velocity(at p:CGPoint, boxes:[CGRect], time:CGFloat, speed:CGFloat, screen:CGFloat)->CGPoint {
        let flip:CGFloat=speed<0 ? -1:1
        let speed=abs(speed)
        let p=CGPoint(x:p.x*flip,y:p.y)
        var vx=speed, vy:CGFloat=0
        for box in boxes {
            let r=flip>0 ? box:CGRect(x:-box.maxX,y:box.minY,width:box.width,height:box.height)
            let span=min(155,max(24,r.height*0.48))
            let gap=r.minX-p.x
            if gap>span || p.x>r.maxX+span*1.5 || p.y<r.minY-span || p.y>r.maxY+span {continue}
            let up=r.maxY>=screen-6 || (r.minY>6 && p.y<r.midY)
            let edge=up ? r.minY:r.maxY
            let side:CGFloat=up ? -1:1
            let outside=(p.y-edge)*side
            if gap>=0 {
                let weight=(1-gap/span)*max(0,1-max(0,outside)/span)
                vx*=1-weight*(outside<2 ? 0.96:0.18)
                vy+=side*speed*weight*1.35
            } else if p.x<=r.maxX {
                let proximity=max(0,1-abs(outside)/span)
                vx+=speed*0.37*proximity
                vy+=side*speed*max(0,1-abs(outside)/14)*0.4
            } else {
                let x=(p.x-r.maxX)/span
                let fade:CGFloat=exp(-x*1.8)
                let roll:CGFloat=fade*max(0,1-abs(outside)/span)
                vy-=side*speed*roll*(0.8+0.48*sin(time*4-x*6))
                vx*=1-0.62*roll
            }
        }
        return CGPoint(x:flip*min(speed*1.65,vx),y:max(-speed*1.6,min(speed*1.6,vy)))
    }

    // Keep even fast particles outside solid faces between timer ticks.
    static func slide(_ start:CGPoint,_ end:CGPoint,boxes:[CGRect])->CGPoint {
        var p=end
        for r in boxes where r.contains(p) && !r.contains(start) {
            if start.x<r.minX {p.x=r.minX-0.25}
            else if start.x>=r.maxX {p.x=r.maxX+0.25}
            else if start.y<r.minY {p.y=r.minY-0.25}
            else {p.y=r.maxY+0.25}
        }
        return p
    }
}

enum SkyDisplay {
    static func covered(_ window:CGRect,screen:CGRect)->Bool {
        !screen.isEmpty && window.contains(screen.insetBy(dx:2,dy:2))
    }
}

struct IceCluster {
    struct Tip {
        let offset,length,width,lean,rate:CGFloat
    }
    static func make(id:Int,width:CGFloat)->[Tip] {
        var state=UInt64(truncatingIfNeeded:id)
        func random()->CGFloat {
            state=state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(state>>32)/CGFloat(UInt32.max)
        }
        var tips=[Tip]()
        var x=10+random()*26
        while x<width-6 {
            let n=3+Int(random()*4),main=Int(random()*CGFloat(n-1))
            for j in 0..<n where x<width-6 {
                let big=j==main,mid=abs(j-main)==1 || random()>0.72
                let length=big ? 40+30*random():mid ? 20+18*random():8+10*random()
                let w=big ? 5+5*random():mid ? 3+3*random():2+2*random()
                tips.append(Tip(offset:x,length:length,width:w,lean:(random()-0.5)*length*0.16,rate:0.5+random()))
                x+=w+1+random()*6
            }
            x+=22+random()*82
        }
        return tips
    }
}

struct SweepLoad {
    let p:CGPoint,side:CGFloat,area:CGFloat,falling:Bool
}

struct FallingLoad {
    var p:CGPoint,v:CGPoint
    let area:CGFloat
    var shard:CGFloat=0
    var angle:CGFloat=0
    var fluffy=false
    mutating func advance(dt:CGFloat,wind:CGFloat,edges:inout [WeatherLedge],height:CGFloat)->Bool {
        let old=p
        v.x+=(wind-v.x)*(1-exp(-dt*(shard>0 ? 0.22:0.65)))
        let gravity:CGFloat=fluffy ? 480:980
        p.x+=dt*v.x;p.y+=dt*(v.y+gravity*dt/2)
        v.y+=dt*gravity
        if fluffy {v.y=min(280,v.y)}
        angle+=dt*v.x*0.055
        for j in edges.indices where edges[j].catches(old,p) {
            let top=edges[j].surface(p.x)
            let x=old.x+(p.x-old.x)*(top-old.y)/(p.y-old.y)
            let k=edges[j].slot(x)
            guard edges[j].mask[k] else{continue}
            let gain=area/edges[j].width
            edges[j].profile[k]+=gain
            edges[j].cooldown[k]=0
            return false
        }
        return p.y<=height+shard+15
    }
}

enum IceBreak {
    static func cut(base:CGPoint,length:CGFloat,lean:CGFloat,from:CGPoint,to:CGPoint,radius:CGFloat)->CGFloat {
        guard length>0 else{return 0}
        let dx=to.x-from.x,dy=to.y-from.y
        let n=max(1,Int(ceil(length/2)))
        for i in 0...n {
            let t=CGFloat(i)/CGFloat(n)
            let x=base.x+lean*t-from.x,y=base.y+length*t-from.y
            let u=max(0,min(1,(x*dx+y*dy)/max(0.001,dx*dx+dy*dy)))
            if hypot(x-u*dx,y-u*dy)<radius {return t}
        }
        return 1
    }
}
