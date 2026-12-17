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
    static let islandID=1 << 40
    let id:Int
    let rect:CGRect
    var profile=[CGFloat]()
    var cooldown=[CGFloat]()
    var shake=WindowShake()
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
        return (left+right)*0.5*taper
    }
    // Two opposite sweeps per tick keep the cost independent of particle count.
    mutating func settle(frozen:Bool) {
        guard profile.count>1 else{return}
        let slope=width*(frozen ? 0.48:0.155)
        for pass in 0...1 {
            for j in 1..<profile.count {
                let i=pass==0 ? j:profile.count-j
                guard mask[i-1],mask[i],cooldown[i]<=0,cooldown[i-1]<=0 else{continue}
                let delta=profile[i]-profile[i-1]
                if abs(delta)<=slope {continue}
                let shift=(delta-(delta>0 ? slope:-slope))*0.5
                profile[i]-=shift
                profile[i-1]+=shift
            }
        }
    }
    mutating func spill()->[(CGPoint,CGFloat,CGFloat)] {
        guard profile.count>1 else{return []}
        var result=[(CGPoint,CGFloat,CGFloat)]()
        for i in [0,profile.count-1] where mask[i] && cooldown[i]<=0 {
            let excess=profile[i]-5
            guard excess>0 else{continue}
            profile[i]-=excess
            let right=i != 0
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
    mutating func deposit(_ x:CGFloat, frozen:Bool,intensity:CGFloat=1){
        guard visible(x) else{return}
        let center=slot(x)
        if cooldown[center]>0 {return}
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
    mutating func clearSweep(from:CGPoint,to:CGPoint,radius:CGFloat=64)->[CGPoint] {
        guard max(from.y,to.y)>=rect.minY-height-radius,min(from.y,to.y)<=rect.minY+68 else{return []}
        let dx=to.x-from.x,dy=to.y-from.y,d2=dx*dx+dy*dy
        guard d2>1 else{return []}
        var loose=[CGPoint]()
        for i in profile.indices where mask[i] {
            let x=rect.minX+(CGFloat(i)+0.5)*width,y=max(rect.minY-profile[i],min(rect.minY,from.y+dy*max(0,min(1,dx == 0 ? 0.5:(x-from.x)/dx))))
            let u=max(0,min(1,((x-from.x)*dx+(y-from.y)*dy)/d2))
            let distance=hypot(x-from.x-u*dx,y-from.y-u*dy)
            if distance<radius {
                cooldown[i]=3.2
                if profile[i]>0.12 {loose.append(CGPoint(x:x,y:y))}
                profile[i]*=max(0,(distance-radius*0.75)/(radius*0.25))
            }
        }
        return loose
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
            guard id > -999 || id <= -3000 else{continue}
            defer {above.append(r)}
            guard r.minY<screen.maxY,id==islandID || (r.minY>8 && (id<0 || (r.width>=110 && r.height>=48))) else{continue}
            let count=(id<0 && id > -998) || id <= -3000 ? 12:min(360,max(5,Int(r.width/7))),unit=r.width/CGFloat(count)
            let previous=old.first(where:{$0.id==id})
            var edge=Self(id:id,rect:r)
            let icon=(id<0 && id > -998) || id <= -3000
            let estimate:CGFloat=icon ? r.width*0.22:id>0 ? 14:7
            edge.radius=min(r.width/2,r.height/2,estimate)
            edge.cooldown=Array(repeating:0,count:count)
            if let values=previous?.cooldown,values.count==count {edge.cooldown=values}
            edge.shake=previous?.shake ?? WindowShake()
            if let values=previous?.profile,values.count==count {edge.profile=values}
            else if let previous=previous,!previous.profile.isEmpty {
                edge.profile=(0..<count).map{previous.profile[$0*previous.profile.count/count]}
            } else {edge.profile=Array(repeating:0,count:count)}
            for i in 0..<count {
                let test=CGRect(x:r.minX+CGFloat(i)*unit,y:r.minY-13,width:unit,height:14)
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
        var vx=speed, vy:CGFloat=0
        for r in boxes {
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
        return CGPoint(x:min(speed*1.65,vx),y:max(-speed*1.6,min(speed*1.6,vy)))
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
