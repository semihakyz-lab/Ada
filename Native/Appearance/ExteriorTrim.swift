import AppKit
import QuartzCore

/// Local moisture and ice samples along both jambs and the lower lip.
final class ExteriorTrim {
    let root=CALayer()
    private struct Cluster {
        let width:CGFloat
        let tips:[IceCluster.Tip]
        var growth,delay:[CGFloat]
        init(_ e:WeatherLedge){
            width=e.rect.width
            tips=IceCluster.make(id:e.id,width:e.rect.width)
            growth=Array(repeating:0,count:tips.count)
            delay=growth
        }
    }
    var falling=[FallingLoad]()
    private let chunks=CAShapeLayer(),splinters=CAShapeLayer(),facets=CAShapeLayer()
    func drop(_ point:CGPoint,area:CGFloat,vx:CGFloat,shard:CGFloat=0,fluffy:Bool=false) {
        guard area>0 else{return}
        falling.append(FallingLoad(p:point,v:CGPoint(x:vx,y:15),area:area,shard:shard,fluffy:fluffy))
    }
    func advance(dt:CGFloat,wind:CGFloat,height:CGFloat,edges:inout [WeatherLedge],kind:SkyMode){
        if falling.isEmpty {chunks.path=nil;splinters.path=nil;return}
        let path=CGMutablePath(),ice=CGMutablePath()
        var next=[FallingLoad]()
        for var f in falling {
            guard f.advance(dt:dt,wind:wind,edges:&edges,height:height) else{continue}
            next.append(f)
            let r=min(18,max(1,sqrt(f.area/CGFloat.pi)))
            if f.shard>0 {
                let w=min(6,max(1,f.area/f.shard))
                func point(_ x:CGFloat,_ y:CGFloat)->CGPoint {
                    CGPoint(x:f.p.x+x*cos(f.angle)-y*sin(f.angle),y:f.p.y+x*sin(f.angle)+y*cos(f.angle))
                }
                ice.move(to:point(-w,0));ice.addLine(to:point(w,-1))
                ice.addLine(to:point(w*0.5,f.shard*0.42));ice.addLine(to:point(0,f.shard));ice.closeSubpath()
            } else if f.fluffy {
                for i in 0..<6 {
                    let t=f.angle+CGFloat(i)*CGFloat.pi/3
                    let size=r*(1.22+0.18*sin(CGFloat(i)*4))
                    path.addEllipse(in:CGRect(x:f.p.x+r*0.6*cos(t)-size/2,y:f.p.y+r*0.43*sin(t)-size/2,width:size,height:size))
                }
            } else {
                let stretch:CGFloat=kind.frozen ? 1:1.65
                path.addEllipse(in:CGRect(x:f.p.x-r/stretch,y:f.p.y-r*stretch,width:2*r/stretch,height:2*r*stretch))
            }
        }
        falling=next
        chunks.fillColor=(kind.frozen ? NSColor.white:NSColor.systemCyan.withAlphaComponent(0.78)).cgColor
        chunks.path=path;splinters.path=ice
    }
    private var clusters=[Int:Cluster]()
    private var films=[Int:[CGFloat]]()
    private var dry=[Int:[CGFloat]]()
    private let sheen=CAShapeLayer(),crystals=CAShapeLayer(),tips=CAShapeLayer(),dew=CAShapeLayer()
    private let leaves=[CAShapeLayer(),CAShapeLayer(),CAShapeLayer()]
    static let colors=[NSColor.systemOrange,NSColor(calibratedRed:0.84,green:0.27,blue:0.09,alpha:1),NSColor.systemYellow]
    init(){
        for l in [sheen,crystals,tips,dew]+leaves {root.addSublayer(l);l.lineCap = .round}
        sheen.strokeColor=NSColor.systemCyan.withAlphaComponent(0.5).cgColor;sheen.fillColor=nil
        crystals.strokeColor=NSColor.white.withAlphaComponent(0.86).cgColor;crystals.fillColor=nil;crystals.lineWidth=0.8
        tips.fillColor=NSColor(calibratedRed:0.74,green:0.91,blue:1,alpha:0.8).cgColor
        tips.strokeColor=NSColor.white.withAlphaComponent(0.77).cgColor;tips.lineWidth=0.6
        root.insertSublayer(facets,above:tips)
        facets.fillColor=NSColor(calibratedRed:0.15,green:0.43,blue:0.65,alpha:0.45).cgColor
        root.insertSublayer(crystals,above:facets)
        root.addSublayer(chunks);root.addSublayer(splinters)
        splinters.fillColor=tips.fillColor;splinters.strokeColor=tips.strokeColor
        dew.fillColor=NSColor.white.withAlphaComponent(0.76).cgColor
        for (i,l) in leaves.enumerated(){l.fillColor=Self.colors[i].cgColor;l.strokeColor=NSColor.brown.cgColor;l.lineWidth=0.55}
    }
    func clear(){
        falling=[];facets.path=nil;chunks.path=nil;splinters.path=nil
        clusters.removeAll();films.removeAll();dry.removeAll()
        for l in [sheen,crystals,tips,dew]+leaves {l.path=nil}
    }
    static func blade(_ p:CGPoint,_ angle:CGFloat,_ size:CGFloat)->CGPath {
        let path=CGMutablePath()
        var t=CGAffineTransform(translationX:p.x,y:p.y).rotated(by:angle).scaledBy(x:size,y:size)
        path.move(to:CGPoint(x:-1,y:0))
        path.addCurve(to:CGPoint(x:1,y:0),control1:CGPoint(x:-0.35,y:-0.83),control2:CGPoint(x:0.6,y:-0.42))
        path.addQuadCurve(to:CGPoint(x:-1,y:0),control:CGPoint(x:0,y:0.85))
        path.move(to:CGPoint(x:-1.35,y:0.12));path.addLine(to:CGPoint(x:0.65,y:0))
        return path.copy(using:&t)!
    }
    func update(_ edges:[WeatherLedge],kind:SkyMode,dt:CGFloat,time:CGFloat,amount:CGFloat,
                from:CGPoint,to:CGPoint,clean:Bool,radius:CGFloat)->[CGPoint] {
        let wet=CGMutablePath(),rime=CGMutablePath(),ice=CGMutablePath(),dots=CGMutablePath()
        let shade=CGMutablePath()
        let litter=leaves.map{_ in CGMutablePath()}
        var loose=[CGPoint]()
        let cold=kind == .frost || kind == .ice
        let snow=kind == .snow
        let dx=to.x-from.x,dy=to.y-from.y,dist=dx*dx+dy*dy
        let keep=Set(edges.map{$0.id})
        clusters=clusters.filter{keep.contains($0.key)}
        films=films.filter{keep.contains($0.key)};dry=dry.filter{keep.contains($0.key)}
        for e in edges {
            let r=e.rect
            if kind == .autumn {
                for i in e.mask.indices where e.mask[i] && e.profile[i]>0.7 && i%3==1 {
                    let x=(CGFloat(i)+0.5)*e.width
                    let p=CGPoint(x:r.minX+x,y:r.minY+e.corner(x)-4)
                    litter[(i+abs(e.id))%3].addPath(Self.blade(p,sin(CGFloat(i)*6.9)*0.55,6+min(7,e.profile[i])))
                }
            }
            guard e.id>0 || e.id == -998 else{continue}
            if snow || cold {
                var group=clusters.removeValue(forKey:e.id) ?? Cluster(e)
                if group.width != r.width {group=Cluster(e)}
                for (j,tip) in group.tips.enumerated() {
                    let x=r.minX+tip.offset,y=r.maxY
                    let load=e.visible(x) ? e.profile[e.slot(x)]:0
                    let target=min(1,sqrt(load/16))
                    group.delay[j]=max(0,group.delay[j]-dt)
                    if clean && dist>0.15 && group.growth[j]>0 {
                        let length=tip.length*group.growth[j]
                        let keep=IceBreak.cut(base:CGPoint(x:x,y:y),length:length,lean:tip.lean*group.growth[j],from:from,to:to,radius:radius*0.52)
                        if keep<1 {
                            let cut=length*(1-keep)
                            let origin=CGPoint(x:x+tip.lean*group.growth[j]*keep,y:y+length*keep)
                            let area=cut*tip.width*sqrt(group.growth[j])*(1-keep)*0.5
                            drop(origin,area:area,vx:max(-145,min(145,dx*4)),shard:cut)
                            loose.append(origin)
                            group.growth[j]*=keep
                            group.delay[j]=3.2
                        }
                    }
                    if group.delay[j]<=0 {
                        let step=dt*tip.rate*(0.015+amount*0.095)
                        group.growth[j]+=max(-dt*0.18,min(step,target-group.growth[j]))
                    }
                    if group.growth[j]>0 {
                        for other in edges where other.rect.minY>=y && other.rect.minY<y+tip.length && other.visible(x) {
                            group.growth[j]=min(group.growth[j],max(0,(other.surface(x)-y)/tip.length))
                        }
                    }
                    let g=group.growth[j],length=g*tip.length,w=tip.width*sqrt(g)*0.5
                    if length<1 {continue}
                    func point(_ t:CGFloat,_ side:CGFloat)->CGPoint {
                        CGPoint(x:x+tip.lean*g*t+w*side,y:y+length*t)
                    }
                    ice.move(to:point(0,-1))
                    ice.addCurve(to:point(0.48,-0.48),control1:point(0.14,-1.1),control2:point(0.27,-0.37))
                    ice.addQuadCurve(to:point(0.96,-0.13),control:point(0.72,-0.23))
                    ice.addQuadCurve(to:point(0.96,0.13),control:point(1.04,0))
                    ice.addCurve(to:point(0.37,0.65),control1:point(0.7,0.46),control2:point(0.61,0.25))
                    ice.addQuadCurve(to:point(0,1),control:point(0.18,0.63))
                    ice.closeSubpath()
                    shade.move(to:point(0,0.88))
                    shade.addLine(to:point(0.42,0.57))
                    shade.addLine(to:point(0.96,0))
                    shade.addLine(to:point(0.32,-0.05))
                    shade.closeSubpath()
                    rime.move(to:point(0.06,-0.54))
                    rime.addQuadCurve(to:point(0.8,-0.06),control:point(0.28,-0.1))
                }
                clusters[e.id]=group
            }
            let rows=min(140,max(2,Int(r.height/14)))
            let cols=min(160,max(2,Int(r.width/14)))
            let count=2*rows+cols
            var strength=films[e.id] ?? [],wait=dry[e.id] ?? []
            if strength.count != count {strength=Array(repeating:0,count:count);wait=strength}
            let loaded=e.height>0.35
            for i in 0..<count {
                let bottom=i>=2*rows,sign:CGFloat=i<rows ? -1:1
                let pos=bottom ? CGFloat(i-2*rows)+0.5:CGFloat(i%rows)+0.5
                let x=bottom ? r.minX+r.width*pos/CGFloat(cols):sign<0 ? r.minX-2:r.maxX+2
                let y=bottom ? r.maxY+2:r.minY+r.height*pos/CGFloat(rows)
                let p=CGPoint(x:x,y:y)
                if clean && dist>0.15 {
                    let u=max(0,min(1,((x-from.x)*dx+(y-from.y)*dy)/dist))
                    if hypot(x-from.x-dx*u,y-from.y-dy*u)<radius {
                        if strength[i]>0 {
                            drop(p,area:strength[i]*14,vx:bottom ? dx*2:sign*14,shard:cold ? strength[i]*9:0)
                        }
                        strength[i]=0;wait[i]=3.2
                    }
                }
                wait[i]=max(0,wait[i]-dt)
                let seed=CGFloat(i)*2.399+CGFloat(e.id%97)
                let noise=(1+sin(seed))*0.5
                if loaded && wait[i]==0 {strength[i]=min(1,strength[i]+dt*(0.09+amount*0.4)*(0.4+noise))}
                else {strength[i]=max(0,strength[i]-dt*0.06)}
                let h=strength[i]
                if h<0.08 {continue}
                if cold {
                    let length=h*10
                    let axis=CGPoint(x:bottom ? 1:0,y:bottom ? 0:1)
                    wet.move(to:CGPoint(x:x-axis.x*length,y:y-axis.y*length))
                    wet.addLine(to:CGPoint(x:x+axis.x*length,y:y+axis.y*length))
                    for j in 0...3 {
                        let a=seed+CGFloat(j)*CGFloat.pi/4
                        rime.move(to:p);rime.addLine(to:CGPoint(x:x+cos(a)*length,y:y+sin(a)*length))
                    }
                }else if !snow && i%4==0 {
                    let phase=(time*(0.7+noise)+noise).truncatingRemainder(dividingBy:1)
                    let v=y+(bottom ? 6:38)*phase
                    wet.move(to:CGPoint(x:x,y:max(y-2,v-h*18)))
                    wet.addLine(to:CGPoint(x:x,y:v))
                    dots.addEllipse(in:CGRect(x:x-h*1.8,y:v-1,width:h*3.6,height:4*h))
                }
            }
            films[e.id]=strength;dry[e.id]=wait
        }
        facets.path=shade
        sheen.lineWidth=cold ? 4:1.2;sheen.path=wet;crystals.path=rime;tips.path=ice;dew.path=dots
        for (i,l) in leaves.enumerated(){l.path=litter[i]}
        return loose
    }
}

final class AutumnLeaves {
    struct Leaf {let layer:CAShapeLayer;var p:CGPoint;let angle:CGFloat}
    private var items=[Leaf]()
    func clear(){items.forEach{$0.layer.removeFromSuperlayer()};items=[]}
    func advance(stage:CALayer,edges:inout [WeatherLedge],amount:CGFloat,wind:CGFloat,dt:CGFloat,time:CGFloat,mouse:CGPoint,motion:CGFloat){
        let n=Int(10+amount*78),bounds=stage.bounds
        while items.count>n {items.removeLast().layer.removeFromSuperlayer()}
        while items.count<n {
            let l=CAShapeLayer()
            l.path=ExteriorTrim.blade(.zero,0,CGFloat.random(in:7...14))
            l.fillColor=ExteriorTrim.colors[items.count%3].cgColor;l.strokeColor=NSColor.brown.cgColor;l.lineWidth=0.7
            stage.addSublayer(l)
            items.append(Leaf(layer:l,p:CGPoint(x:CGFloat.random(in:0...bounds.width),y:CGFloat.random(in:0...bounds.height)),angle:CGFloat.random(in:0...6.28)))
        }
        for i in items.indices {
            var leaf=items[i]
            let old=leaf.p,a=time*1.8+leaf.angle
            leaf.p.x+=dt*(wind+sin(a)*47)
            leaf.p.y+=dt*(49+86*amount+cos(a)*21)
            let d=max(1,hypot(old.x-mouse.x,old.y-mouse.y))
            if d<120 {leaf.p.x+=dt*motion*550*(old.x-mouse.x)/d}
            for j in edges.indices where edges[j].catches(old,leaf.p) {
                edges[j].deposit(leaf.p.x,frozen:true);leaf.p.y=bounds.height+30;break
            }
            if leaf.p.y>bounds.height+18 {leaf.p=CGPoint(x:CGFloat.random(in:0...bounds.width),y:-15)}
            if leaf.p.x<(-18) {leaf.p.x=bounds.width+16}
            if leaf.p.x>bounds.width+18 {leaf.p.x = -16}
            var t=CATransform3DIdentity;t.m34 = -1/95
            t=CATransform3DRotate(t,a*0.6,0,0,1)
            leaf.layer.transform=CATransform3DRotate(t,a*1.4,1,0,0)
            leaf.layer.position=leaf.p;items[i]=leaf
        }
    }
}
