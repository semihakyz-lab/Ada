import Foundation
@main enum WeatherGeometryTests {
    static func main(){
        let screen=CGRect(x:0,y:0,width:1200,height:900)
        let button=CGRect(x:350,y:200,width:110,height:26)
        let floor=CGRect(x:0,y:899,width:1200,height:20)
        let app=CGRect(x:200,y:100,width:600,height:510)
        var edges=WeatherLedge.build([(-1000,button),(-2000,button),(42,app),(-999,floor)],old:[],screen:screen)
        let compact=CGRect(x:430,y:23,width:185,height:34)
        let island=WeatherLedge.build([(WeatherLedge.islandID,compact)],old:[],screen:screen)
        assert(island.count==1 && island[0].visible(520))
        assert(WeatherLedge.build([(WeatherLedge.islandID,compact.offsetBy(dx:0,dy:-23))],old:[],screen:screen).count==1)
        let spans=SkySurface.spans(edges)
        assert(spans.count==1 && spans[0].id==42 && spans[0].span.w==1)
        assert(SnowRidge.segments(edges).isEmpty)
        edges[0].deposit(405,frozen:true)
        let ridge=SnowRidge.segments(edges)
        assert(ridge.count>2 && ridge.count%2==0)
        let loads=edges[0].clearSweep(from:CGPoint(x:320,y:100),to:CGPoint(x:470,y:100))
        assert(!loads.isEmpty && edges[0].profile[edges[0].slot(405)]==0)
        assert(edges[0].cooldown[edges[0].slot(405)]>3)
        let cover=CGRect(x:520,y:330,width:950,height:400)
        let exclusions=[app,cover,button,app]
        let open=ExteriorMask.openRects(in:screen,excluding:exclusions)
        for y in stride(from:0,to:900,by:7) {
            for x in stride(from:0,to:1200,by:7) {
                let p=CGPoint(x:x,y:y)
                let n=open.filter{$0.contains(p)}.count
                assert(n==(exclusions.contains{$0.contains(p)} ? 0:1))
            }
        }
        assert(ExteriorMask.openRects(in:screen,excluding:[screen]).isEmpty)
        assert(ExteriorMask.openRects(in:screen,excluding:[])==[screen])
        let icons=[CGRect(x:300,y:821,width:62,height:62),CGRect(x:374,y:821,width:62,height:62)]
        let dock=ExteriorMask.bottomDock(icons:icons,screen:screen,detected:nil)!
        assert(dock.contains(icons[1]) && dock.contains(icons[0]))
        assert(ExteriorMask.bottomDock(icons:[],screen:screen,detected:nil)==nil)
        let lipIDs=WeatherLedge.build([(-1,icons[0]),(-2,icons[1]),(-998,dock)],old:[],screen:screen).map{$0.id}
        assert(Set(lipIDs)==Set([-1,-2,-998]))
        assert(SkyMode.frost.frozen && SkyMode.autumn.wet && !SkyMode.autumn.frozen)
        for snow in [true,false] {
            let mesh=SkyMesh.make(snow:snow).data
            assert(mesh.count==288)
            assert(mesh.contains{$0.z>0.2} && mesh.contains{$0.z < -0.2})
            for p in mesh {assert(p.x.isFinite && p.y.isFinite && p.z.isFinite)}
        }
        assert(SkyDisplay.covered(screen,screen:screen))
        assert(!SkyDisplay.covered(screen.offsetBy(dx:1200,dy:0),screen:screen))
        assert(!SkyDisplay.covered(CGRect(x:0,y:25,width:1200,height:875),screen:screen))
        let finder=CGRect(x:995,y:212,width:68,height:68)
        var lip=WeatherLedge.build([(-3000,finder)],old:[],screen:screen)[0]
        assert(lip.corner(0)>10 && lip.corner(34)==0)
        for _ in 0..<180 {
            lip.deposit(1028,frozen:true)
            lip.settle(frozen:true)
        }
        assert(lip.edgeHeight(0)==0 && lip.edgeHeight(lip.mask.count)==0)
        let curved=SnowRidge.segments([lip])
        assert(curved[0].y>Float(finder.minY) && curved[1].y<0)
        let center=lip.profile[lip.slot(1028)]
        let before=lip.profile.reduce(0,+)
        let spills=lip.spill()
        assert(abs(before-lip.profile.reduce(0,+)-spills.reduce(0){$0+$1.2})<0.00001)
        for frozen in [false,true] {
            var hill=WeatherLedge.build([(22,app)],old:[],screen:screen)[0]
            var light=hill
            for _ in 0..<2400 {
                hill.deposit(500,frozen:frozen,intensity:0.9)
                light.deposit(500,frozen:frozen,intensity:0.1)
                hill.settle(frozen:frozen)
                _=hill.spill()
            }
            for _ in 0..<500 {hill.settle(frozen:frozen)}
            assert(hill.height>24 && hill.profile.reduce(0,+)>light.profile.reduce(0,+))
            let slope=hill.width*(frozen ? 0.48:0.155)
            for i in 1..<hill.profile.count {assert(abs(hill.profile[i]-hill.profile[i-1])<slope+0.05)}
            let layers=SkySurface.spans([hill])
            assert(layers.first!.span.z<80)
            for i in 1..<layers.count {assert(layers[i].span.z>=layers[i-1].span.z)}
            let top=hill.surface(500)
            assert(hill.catches(CGPoint(x:500,y:top-1),CGPoint(x:500,y:top+1)))
            assert(!hill.clearSweep(from:CGPoint(x:485,y:top),to:CGPoint(x:510,y:top)).isEmpty)
        }
        let tips=IceCluster.make(id:44,width:1800)
        assert(tips.map{$0.offset}==IceCluster.make(id:44,width:1800).map{$0.offset})
        for range in [8.0...18.0,20.0...38.0,40.0...70.0] {
            assert(tips.contains{range.contains(Double($0.length))})
        }
        assert(tips.allSatisfy{$0.length<40 || (5...10).contains($0.width)})
        assert(spills.count==2 && spills[0].1 == -1 && spills[1].1==1)
        assert(lip.spill().isEmpty && lip.profile[lip.slot(1028)]==center)
        let occluded=WeatherLedge.build([(13,CGRect(x:910,y:130,width:240,height:330)),(-3000,finder)],old:[],screen:screen)
        assert(!occluded.contains{$0.id == -3000})
        print("Overlapping dry windows, legacy exclusions, Dock, cooldown, frame ridges and 3D meshes passed")
    }
}
