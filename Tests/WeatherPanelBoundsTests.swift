import Foundation

@main enum WeatherPanelBoundsTests {
    static func main(){
        let size=CGSize(width:345,height:488)
        for area in [CGRect(x:0,y:62,width:2048,height:1066),CGRect(x:-1440,y:-150,width:1440,height:840)] {
            for x in [-4000,0,500,5000] {
                for y in [-3000,0,350,3000] {
                    let p=WeatherPanelBounds.origin(CGPoint(x:x,y:y),size:size,area:area)
                    assert(area.insetBy(dx:8,dy:8).contains(CGRect(origin:p,size:size)))
                    assert(WeatherPanelBounds.origin(p,size:size,area:area)==p)
                }
            }
        }
        let small=CGRect(x:0,y:0,width:640,height:360)
        let origin=WeatherPanelBounds.origin(.zero,size:size,area:small)
        assert(origin.y+size.height==352)
        print("Panel edges, secondary display and reachable header passed")
    }
}
