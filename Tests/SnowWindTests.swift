import Foundation
@main enum SnowWindTests {
    static func main(){
        let screen=CGRect(x:0,y:0,width:1200,height:900)
        let rect=CGRect(x:100,y:400,width:700,height:320)
        let empty=WeatherLedge.build([(1,rect)],old:[],screen:screen)[0]
        func simulate(_ wind:CGFloat)->WeatherLedge {
            var bank=empty
            for _ in 0..<15 {
                for i in bank.profile.indices {
                    bank.deposit(rect.minX+(CGFloat(i)+0.5)*bank.width,frozen:true,intensity:0.5,wind:wind)
                }
                for _ in 0..<100 {bank.transportSnow(wind:wind,dt:1/30);bank.settle(frozen:true)}
                _=bank.spill()
            }
            return bank
        }
        let left=simulate(105),right=simulate(-105),still=simulate(0)
        func corner(_ bank:WeatherLedge,_ first:Bool)->CGFloat{
            let p=bank.profile
            return (first ? p.prefix(9):p.suffix(9)).reduce(0,+)
        }
        print("Wind →, left/right",corner(left,true),corner(left,false))
        print("Wind ←, left/right",corner(right,true),corner(right,false))
        precondition(corner(left,true)>corner(left,false)*1.1)
        precondition(corner(right,false)>corner(right,true)*1.1)
        precondition(abs(corner(still,true)-corner(still,false))<0.001)
        var bank=empty
        bank.profile[22]=5
        bank.cooldown[23]=3
        bank.transportSnow(wind:140,dt:0.05)
        precondition(bank.profile[22]==5 && bank.profile[23]==0)
        bank.cooldown[23]=0
        bank.transportSnow(wind:140,dt:0.05)
        precondition(bank.profile[23]>0 && abs(bank.profile.reduce(0,+)-5)<1e-8)
        let a=SkyFlow.velocity(at:CGPoint(x:80,y:410),boxes:[rect],time:0,speed:100,screen:900)
        let b=SkyFlow.velocity(at:CGPoint(x:820,y:410),boxes:[rect],time:0,speed:-100,screen:900)
        precondition(abs(a.x+b.x)<1e-8 && abs(a.y-b.y)<1e-8)
        let mesh=SnowRidge.segments([left])
        for i in stride(from:3,to:mesh.count,by:2){
            precondition(abs(mesh[i-2].w-mesh[i].z)<0.001)
        }
        print("Drift, erosion, symmetry and shared normals passed")
        // A small load sticks. A large load fails only after sustained stress.
        var slab=empty
        for i in 0..<4 {slab.profile[i]=9}
        for _ in 0..<300 {precondition(slab.spill(snow:true).isEmpty)}
        for i in 0..<4 {slab.profile[i]=35}
        precondition(slab.spill(snow:true).isEmpty)
        var broken:CGFloat=0
        for _ in 0..<90 {
            broken+=slab.spill(snow:true).reduce(0){$0+$1.2}
            if broken>0 {break}
        }
        precondition(broken>10 && abs(slab.profile.reduce(0,+)+broken-140)<0.001)
        precondition(slab.spill(snow:true).isEmpty)
        for frozen in [true,false] {
            var swept=empty
            swept.profile[45]=17
            let loads=swept.clearSweep(from:CGPoint(x:390,y:395),to:CGPoint(x:470,y:395),radius:25,frozen:frozen)
            precondition(loads.count==1 && !loads[0].falling && swept.profile[45]==0)
            precondition(abs(swept.profile.reduce(0,+)-17)<0.001)
            let spills=swept.clearSweep(from:CGPoint(x:470,y:395),to:CGPoint(x:830,y:395),radius:25,frozen:frozen)
            precondition(spills.count==1 && spills[0].falling && abs(spills[0].area-17*swept.width)<0.001)
        }
        let roof=CGRect(x:300,y:320,width:150,height:55)
        var lower=WeatherLedge.build([(2,roof),(1,rect)],old:[],screen:screen).last!
        lower.profile[40]=90
        lower.conform()
        precondition(lower.profile[40]==25 && lower.profile.reduce(0,+)==90)
        let fraction=IceBreak.cut(base:CGPoint(x:300,y:400),length:60,lean:0,from:CGPoint(x:270,y:450),to:CGPoint(x:330,y:450),radius:10)
        precondition(fraction>0.6 && fraction<0.8)
        for id in [-1,-998,-3000] {
            let icon=CGRect(x:310,y:800,width:60,height:60)
            var targets=WeatherLedge.build([(id,icon)],old:[],screen:screen)
            var piece=FallingLoad(p:CGPoint(x:340,y:730),v:.zero,area:46,fluffy:true)
            for _ in 0..<90 {
                if !piece.advance(dt:1/60,wind:0,edges:&targets,height:900){break}
            }
            precondition(abs(targets[0].profile.reduce(0,+)*targets[0].width-46)<0.001)
        }
        print("Slab release, sweep volume, clearance, fracture and icon landing passed")
        for frozen in [true,false] {
            var spike=empty
            spike.profile[48]=500
            spike.cooldown[47]=3.2
            spike.cooldown[49]=3.2
            spike.settle(frozen:frozen)
            let maxSlope=spike.width*(frozen ? 0.48:0.155)
            for i in 1..<spike.profile.count {
                precondition(abs(spike.profile[i]-spike.profile[i-1])<=maxSlope+0.0001)
            }
            precondition(abs(spike.profile.reduce(0,+)-500)<0.0001)
            var high=empty
            high.profile=Array(repeating:100,count:high.profile.count)
            let skim=high.clearSweep(from:CGPoint(x:320,y:300),to:CGPoint(x:460,y:300),radius:25,frozen:frozen)
            precondition(!skim.isEmpty && high.profile.min()!>=74.999)
            precondition(abs(high.profile.reduce(0,+)-100*CGFloat(high.profile.count))<0.001)
        }
        print("Immediate slope limiting and shallow strokes passed")
    }
}
