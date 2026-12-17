import Foundation

@main struct PositionColorTests {
    static func main() {
        precondition(CMYK.string(red:0,green:0,blue:0) == "cmyk(0%, 0%, 0%, 100%)")
        precondition(CMYK.string(red:1,green:1,blue:1) == "cmyk(0%, 0%, 0%, 0%)")
        precondition(CMYK.string(red:1,green:0,blue:0) == "cmyk(0%, 100%, 100%, 0%)")
        precondition(CMYK.string(red:100/255,green:87/255,blue:237/255) == "cmyk(58%, 63%, 0%, 7%)")
        for display in [CGRect(x:0,y:0,width:1920,height:1080),CGRect(x:-1440,y:85,width:1440,height:900)] {
            for alignment in ["left","center","right"] {
                for offset:CGFloat in [-5000,-220,0,220,5000] {
                    let p=IslandPosition(alignment:alignment,x:offset,y:offset)
                    let idle=p.frame(on:display,size:CGSize(width:198,height:36),topInset:30,airPods:false)
                    let full=p.frame(on:display,size:CGSize(width:684,height:424),topInset:30,airPods:false)
                    let audio=p.frame(on:display,size:CGSize(width:480,height:64),topInset:30,airPods:true)
                    for f in [idle,full,audio] {
                        precondition(display.insetBy(dx:10,dy:10).contains(f))
                        precondition(f.maxY == idle.maxY && f.maxY <= display.maxY-30)
                    }
                    if idle.midX>=display.minX+250 && idle.midX<=display.maxX-250 {precondition(audio.midX==idle.midX)}
                    if offset == 0 {
                        if alignment=="center" {precondition(idle.midX==display.midX && full.midX==idle.midX)}
                        if alignment=="left" {precondition(full.minX==display.minX+10)}
                        if alignment=="right" {precondition(audio.maxX==display.maxX-10)}
                        if alignment=="center" {precondition(audio.midX==idle.midX && idle.minX-audio.minX==141 && audio.maxX-idle.maxX==141)}
                    }
                }
            }
        }
        let display=CGRect(x:-1920,y:123,width:1920,height:1080)
        for bar:CGFloat in [0,22,24,37] {
            for size in [CGSize(width:198,height:36),CGSize(width:684,height:424),
                         CGSize(width:358,height:116),CGSize(width:480,height:64)] {
                for alignment in ["left","center","right"] {
                    let position=IslandPosition(alignment:alignment,x:0,y:172)
                    let dock=position.layout(on:display,size:size,safeTop:0,menu:bar,shape:"notch",airPods:size.width==480)
                    precondition(dock.docked && dock.rect.maxY==display.maxY && dock.cap==0)
                    let floating=position.layout(on:display,size:size,safeTop:0,menu:bar,shape:"floating",airPods:false)
                    precondition(!floating.docked && floating.rect.maxY==display.maxY-bar-6-172)
                }
            }
        }
        for style in ["auto","notch"] {
            let p=IslandPosition(alignment:"center",x:0,y:0)
            let notch=p.layout(on:display,size:CGSize(width:198,height:36),safeTop:32,menu:24,shape:style,airPods:false)
            let connected=p.layout(on:display,size:CGSize(width:480,height:64),safeTop:32,menu:24,shape:style,airPods:true)
            precondition(connected.rect.midX==notch.rect.midX && connected.rect.maxY==notch.rect.maxY && connected.cap==notch.cap)
            precondition(notch.docked && notch.rect.maxY==display.maxY && notch.cap==32 && notch.rect.height==68)
        }
        print("Position, display edge, camera clearance and CMYK tests passed")
    }
}
