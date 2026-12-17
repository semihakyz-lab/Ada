import Foundation

// All depths stop at the first exterior edge.
struct SkySurface {
    let id:Int
    let ends:SIMD4<Float>
    let span:SIMD4<Float> // left, right, y, front depth
    static func spans(_ edges:[WeatherLedge])->[Self] {
        var result=[Self]()
        for e in edges {
            let depth:Float=e.id == -998 ? 0.3:1
            let loaded=e.height>0.1
            var i=0
            while i<e.mask.count {
                guard e.mask[i] else{i+=1;continue}
                let a=e.rect.minX+CGFloat(i)*e.width
                let y=loaded ? e.surface(a+e.width/2):e.rect.minY
                i+=1
                while i<e.mask.count && e.mask[i] {
                    if loaded && abs(e.surface(e.rect.minX+(CGFloat(i)+0.5)*e.width)-y)>2 {break}
                    i+=1
                }
                let b=e.rect.minX+CGFloat(i)*e.width
                result.append(Self(id:e.id,ends:SIMD4(a==e.rect.minX ? 1:0,i==e.mask.count ? 1:0,0,0),span:SIMD4(Float(a),Float(b),Float(y),depth)))
            }
        }
        return result.sorted{$0.span.z<$1.span.z}
    }
}

struct SkyMesh {
    typealias Point=SIMD3<Float>
    var data=[SIMD4<Float>]()
    mutating func face(_ a:Point,_ b:Point,_ c:Point,smooth:Bool=false){
        let u=b-a,v=c-a
        let n=Point(u.y*v.z-u.z*v.y,u.z*v.x-u.x*v.z,u.x*v.y-u.y*v.x)
        for p in [a,b,c] {
            data.append(SIMD4(p,1));data.append(SIMD4(smooth ? p:n,0))
        }
    }
    static func make(snow:Bool)->Self {
        var m=Self()
        if snow {
            // Six double pyramids, with alternating facets along each rib.
            for i in 0..<6 {
                let t=Float(i)*Float.pi/3
                let d=Point(cos(t),sin(t),0),s=Point(-d.y,d.x,0)
                let top=Point(0,0,0.29),bottom = -top
                let ring=[d*0.3-s*0.18,d,d*0.3+s*0.18,Point.zero]
                for j in 0..<4 {
                    let a=ring[j],b=ring[(j+1)%4]
                    m.face(top,a,b);m.face(bottom,b,a)
                }
            }
        } else {
            func point(_ i:Int,_ j:Int)->Point {
                let a=Float(i)*Float.pi/4,b=Float(j-2)*Float.pi/4
                return Point(cos(a)*cos(b),sin(b),sin(a)*cos(b))
            }
            for i in 0..<8 {for j in 0..<4 {
                let a=point(i,j),b=point(i+1,j),c=point(i,j+1),d=point(i+1,j+1)
                if j>0 {m.face(a,b,c,smooth:true)}
                if j<3 {m.face(c,b,d,smooth:true)}
            }}
        }
        return m
    }
}

// A ridge is a set of adjacent sloped segments. The GPU extrudes each
// segment across the screen normal into a rounded, lit bank.
enum SnowRidge {
    static func segments(_ edges:[WeatherLedge])->[SIMD4<Float>] {
        var lines=[SIMD4<Float>]()
        for e in edges where e.height>0.12 {
            let heights=(0...e.profile.count).map{e.edgeHeight($0)}
            func slope(_ i:Int)->Float {
                let lo=max(0,i-1),hi=min(e.profile.count,i+1)
                let dh=heights[lo]-heights[hi]
                let dy=e.corner(CGFloat(hi)*e.width)-e.corner(CGFloat(lo)*e.width)
                return Float((dh+dy)/(CGFloat(hi-lo)*e.width))
            }
            for i in e.profile.indices where e.mask[i] {
                let left=CGFloat(i)*e.width
                let steps=min(left,e.rect.width-left-e.width)<e.radius ? 5:1
                let h0=heights[i],h1=heights[i+1]
                guard max(h0,h1)>0.12 else{continue}
                let width=e.width/CGFloat(steps)
                let a=slope(i),ds=(slope(i+1)-a)/Float(steps)
                for k in 0..<steps {
                    let x=left+CGFloat(k)*width
                    let y=e.rect.minY+e.corner(x)
                    let rise=(h1-h0)/CGFloat(steps)
                    let h=h0+rise*CGFloat(k)
                    lines.append(SIMD4(Float(e.rect.minX+x),Float(y),Float(width),Float(h)))
                    lines.append(SIMD4(Float(h+rise),Float(e.rect.minY+e.corner(x+width)-y),a+ds*Float(k),a+ds*Float(k+1)))
                }
            }
        }
        return lines
    }
}

/// Subtract the union of the windows. Even-odd holes alone would leak
/// precipitation where two or more windows overlap.
enum ExteriorMask {
    static func openRects(in bounds:CGRect,excluding windows:[CGRect])->[CGRect] {
        let boxes=windows.map{$0.integral.intersection(bounds)}.filter{!$0.isEmpty}.sorted{$0.minX<$1.minX}
        let cuts=Set(boxes.flatMap{[$0.minY,$0.maxY]}+[bounds.minY,bounds.maxY]).sorted()
        var visible=[CGRect]()
        for (top,bottom) in zip(cuts,cuts.dropFirst()) {
            var x=bounds.minX
            for r in boxes where r.minY<bottom && r.maxY>top {
                if x<r.minX {visible.append(CGRect(x:x,y:top,width:r.minX-x,height:bottom-top))}
                x=max(x,r.maxX)
                if x>=bounds.maxX {break}
            }
            if x<bounds.maxX {visible.append(CGRect(x:x,y:top,width:bounds.maxX-x,height:bottom-top))}
        }
        return visible
    }
    static func bottomDock(icons:[CGRect],screen:CGRect,detected:CGRect?)->CGRect? {
        if let r=detected,r.height>12,r.width>100{return r}
        let row=icons.filter{$0.maxY>screen.maxY-80 && screen.contains(CGPoint(x:$0.midX,y:$0.midY))}
        guard row.count>1 else{return nil}
        let b=row.reduce(CGRect.null){$0.union($1)}
        guard b.width>b.height*1.5 else{return nil}
        return b.insetBy(dx:-12,dy:-8).intersection(screen)
    }
}
