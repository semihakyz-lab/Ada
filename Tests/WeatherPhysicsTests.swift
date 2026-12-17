import Foundation
@main enum WeatherTests {
 static func main(){
    let screen=CGRect(x:0,y:0,width:1200,height:900)
    let front=CGRect(x:180,y:30,width:250,height:260)
    let behind=CGRect(x:100,y:200,width:600,height:400)
    let list=WeatherLedge.build([(1,front),(2,behind)],old:[],screen:screen)
    assert(list.count==2 && !list[1].visible(300) && list[1].visible(540))
    assert(list[1].catches(CGPoint(x:530,y:174),CGPoint(x:540,y:226)))
    assert(!list[1].catches(CGPoint(x:290,y:174),CGPoint(x:300,y:226)))
    assert(!list[1].catches(CGPoint(x:540,y:205),CGPoint(x:540,y:226)))
    var snowy=list[1]
    for _ in 0..<60 {snowy.deposit(480,frozen:true);snowy.deposit(640,frozen:true)}
    assert(snowy.height>12)
    let removed=snowy.clearSweep(from:CGPoint(x:445,y:196),to:CGPoint(x:525,y:196))
    assert(!removed.isEmpty && snowy.profile[snowy.slot(480)]==0)
    assert(snowy.profile[snowy.slot(640)]>12)
    let moved=WeatherLedge.build([(2,behind.offsetBy(dx:25,dy:40))],old:[snowy],screen:screen)
    assert(moved[0].profile==snowy.profile)
    snowy.deposit(480,frozen:true)
    assert(snowy.profile[snowy.slot(480)]==0)
    let icon=CGRect(x:85,y:820,width:44,height:44)
    let dock=WeatherLedge.build([(-1,icon)],old:[],screen:screen)
    assert(dock.count==1 && dock[0].catches(CGPoint(x:107,y:810),CGPoint(x:109,y:840)))
    let wall=CGRect(x:200,y:200,width:300,height:300)
    func air(_ x:CGFloat,_ y:CGFloat)->CGPoint {
        SkyFlow.velocity(at:CGPoint(x:x,y:y),boxes:[wall],time:0,speed:150,screen:900)
    }
    assert(air(180,260).y<0 && air(180,430).y>0)
    assert(air(180,260).x<150 && air(270,185).x>150 && air(520,190).y>0)
    var gust=CGPoint(x:45,y:265)
    for _ in 0..<250 {
        let v=air(gust.x,gust.y)
        gust=SkyFlow.slide(gust,CGPoint(x:gust.x+v.x/30,y:gust.y+v.y/30),boxes:[wall])
        assert(!wall.contains(gust))
    }
    assert(gust.x>wall.maxX)
    for mode in [SkyMode.rain,.snow,.drizzle,.ice,.hail,.storm] {
        var drop=SkyParticle(p:.zero,phase:0)
        drop.step(dt:0.04,t:0,cursor:.zero,motion:0,fall:mode.speed,breeze:0)
        assert(drop.p.y>0 && screen.height-drop.p.y<screen.height)
    }
    var shake=WindowShake()
    for (n,x) in [100,145,190,240,262,250].enumerated(){
        assert(!shake.sample(CGFloat(x),now:Double(n)*0.1,dragging:true))
    }
    assert(!shake.sample(220,now:1,dragging:false))
    assert(!shake.sample(300,now:1.1,dragging:true))
    assert(!shake.sample(210,now:1.2,dragging:true))
    assert(shake.sample(305,now:1.3,dragging:true))
    assert(!shake.sample(230,now:2.5,dragging:true))
    var p=SkyParticle(p:CGPoint(x:135,y:120),phase:0)
    p.step(dt:0.04,t:0,cursor:CGPoint(x:110,y:120),motion:1,fall:0,breeze:0)
    assert(p.p.x>135)
    for c in [0,1,2,3,45,48,51,53,55,56,57,61,63,65,66,67,71,73,75,77,80,81,82,85,86,95,96,99] {
        assert(SkyMode.current(c,day:true,wind:0) != nil)
    }
    assert(SkyMode.current(-1,day:true,wind:10)==nil)
    assert(SkyMode.current(0,day:false,wind:0) == .night)
    print("Weather mapping, occlusion, impact and cursor checks passed")
 }
}
