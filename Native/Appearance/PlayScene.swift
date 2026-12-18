import AppKit

// Only the little actor has a window that can receive events.
private final class FriendView:NSView {
    override var isFlipped:Bool{true}
    var kind=SkyMode.sun
    var t:CGFloat=0,look:CGFloat=0,tilt:CGFloat=0
    var close=false,sitting=false,held=false
    var release:(()->Void)?
    override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
    override func mouseDown(with event:NSEvent){held=true}
    override func mouseDragged(with event:NSEvent){held=true}
    override func mouseUp(with event:NSEvent){held=false;release?()}
    override func draw(_ dirtyRect:NSRect){
        guard let g=NSGraphicsContext.current?.cgContext else{return}
        g.scaleBy(x:bounds.width/72,y:bounds.height/90)
        let cocoa=NSColor(calibratedRed:0.22,green:0.105,blue:0.08,alpha:1)
        let oat=NSColor(calibratedRed:1,green:0.9,blue:0.73,alpha:1)
        let ginger=NSColor(calibratedRed:0.87,green:0.46,blue:0.20,alpha:1)
        let sea=NSColor(calibratedRed:0.08,green:0.54,blue:0.52,alpha:1)
        func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ c:NSColor){
            c.setFill();NSBezierPath(ovalIn:CGRect(x:x,y:y,width:w,height:h)).fill()
        }
        func line(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ w:CGFloat,_ c:NSColor){
            let p=NSBezierPath();p.move(to:CGPoint(x:x,y:y));p.line(to:CGPoint(x:a,y:b))
            p.lineCapStyle = .round;p.lineWidth=w;c.setStroke();p.stroke()
        }
        let step=sin(t*7),blink=t.truncatingRemainder(dividingBy:3.7)<0.13
        let stretch=sin(t*0.56)>0.94
        let rainy=kind.wet && !kind.frozen && kind != .autumn
        oval(15,85,42,5,NSColor.black.withAlphaComponent(0.24))
        g.translateBy(x:36,y:85);g.rotate(by:tilt);g.translateBy(x:-36,y:-85)
        let bounce=held ? 6:sitting ? 0:abs(step)*2
        g.translateBy(x:0,y:-bounce)
        for i:CGFloat in [-1,1] {
            let x=36+i*7
            line(x,74,x+step*i*5+(sitting ? 6:0),85-(sitting ? 4:0),7,cocoa)
        }
        let coat=NSBezierPath(roundedRect:CGRect(x:21,y:52,width:30,height:29),xRadius:12,yRadius:12)
        NSGradient(starting:sea.highlight(withLevel:0.22) ?? sea,ending:sea.shadow(withLevel:0.34) ?? sea)?.draw(in:coat,angle:70)
        oval(34,69,3,3,oat);oval(34,75,3,3,oat)
        line(24,61,16,stretch ? 44:69+step*3,7,sea)
        let arm:CGFloat=rainy ? 49:close || stretch || kind == .wind ? 45+sin(t*13)*4:68-step*4
        line(47,61,56,arm,7,sea);oval(52,arm-4,8,9,oat)
        if rainy {
            line(56,61,56,23,2.4,cocoa)
            let opening=min(1,t*2.7)
            g.saveGState();g.translateBy(x:43,y:21);g.scaleBy(x:opening,y:1);g.translateBy(x:-43,y:-21)
            let roof=NSBezierPath();roof.move(to:CGPoint(x:14,y:26))
            roof.curve(to:CGPoint(x:72,y:26),controlPoint1:CGPoint(x:19,y:-3),controlPoint2:CGPoint(x:65,y:-3))
            for x in [72,53,34]{roof.curve(to:CGPoint(x:x-19,y:26),controlPoint1:CGPoint(x:x-5,y:20),controlPoint2:CGPoint(x:x-15,y:20))}
            roof.close()
            NSGradient(starting:.systemYellow,ending:.systemOrange)?.draw(in:roof,angle:70)
            line(43,3,43,6,3,cocoa);g.restoreGState()
        }
        g.translateBy(x:look*2,y:stretch ? -3:0)
        for x:CGFloat in [15,44]{oval(x,26,13,15,cocoa);oval(x+3,29,7,9,ginger)}
        let face=NSBezierPath(ovalIn:CGRect(x:14,y:29,width:44,height:34))
        NSGradient(starting:ginger.highlight(withLevel:0.3) ?? ginger,ending:ginger)?.draw(in:face,angle:64)
        oval(19,42,34,19,oat)
        for x:CGFloat in [25,44]{
            if blink || stretch {line(x,46,x+3,46,1.8,cocoa)}
            else {oval(x+look,43,4.3,6,cocoa);oval(x+look+1,44,1.6,2,.white)}
            oval(x-2,50,7,3,NSColor.systemPink.withAlphaComponent(0.32))
        }
        oval(33,49,6,4,cocoa);oval(34,54,4,stretch ? 5:1.5,cocoa)
        if kind.frozen || kind == .wind || kind == .storm {
            oval(17,21,38,17,sea);oval(34,15,9,9,.white);line(17,35,55,35,6,oat)
            line(24,62,48,62,6,.systemOrange);line(46,63,52,72,5,.systemOrange)
        }
    }
}

final class PlayScene {
    private let actor=FriendView()
    private var panel:NSPanel?
    private let scenery=CALayer(),snow=CAShapeLayer(),ink=CAShapeLayer(),gold=CAShapeLayer(),rope=CAShapeLayer()
    private var x:CGFloat=0,dir:CGFloat=1,progress:CGFloat=0,truck:CGFloat=0
    private var target:Int?,release=false,control=false,lastReset="",anchor:CGFloat=0
    private var lastThrow:CGFloat=0
    private(set) var umbrella:CGRect?
    var enabled=true,automatic=false,scale:CGFloat=1
    init(){
        snow.fillColor=NSColor.white.cgColor;ink.fillColor=NSColor(calibratedWhite:0.13,alpha:1).cgColor
        gold.fillColor=NSColor.systemOrange.cgColor;rope.strokeColor=NSColor.systemOrange.cgColor;rope.lineWidth=2;rope.fillColor=nil
        for l in [rope,snow,ink,gold]{scenery.addSublayer(l)}
        actor.release={ [weak self] in self?.release=true }
        refresh()
    }
    func refresh(){
        let d=UserDefaults.standard
        enabled=d.object(forKey:"sky.friend") as? Bool ?? true
        scale=max(0.65,min(1.6,d.object(forKey:"sky.scale") as? Double ?? 1))
        automatic=d.bool(forKey:"sky.plough")
        let token=d.string(forKey:"sky.reset") ?? ""
        if lastReset != token {lastReset=token;reset()}
    }
    func reset(){
        panel?.orderOut(nil);target=nil;progress=0;truck=0;umbrella=nil
        actor.held=false;release=false;control=false;scenery.removeFromSuperlayer()
        for l in [rope,snow,ink,gold]{l.path=nil}
    }
    deinit{panel?.orderOut(nil)}
    func step(stage:CALayer,screen:CGRect,edges:inout [WeatherLedge],frames:[CGRect],mouse:CGPoint,dt:CGFloat,t:CGFloat,kind:SkyMode,wind:CGFloat,trim:ExteriorTrim,physics:Bool){
        umbrella=nil
        guard !edges.isEmpty && (enabled || automatic) else{reset();return}
        if scenery.superlayer == nil {stage.addSublayer(scenery)}
        let white=CGMutablePath(),dark=CGMutablePath(),orange=CGMutablePath(),string=CGMutablePath()
        defer{snow.path=white;ink.path=dark;gold.path=orange;rope.path=string}
        if kind == .snow && automatic && physics {
            if let index=edges.firstIndex(where:{$0.id == -998}) ?? edges.firstIndex(where:{$0.id==WeatherLedge.floorID}) {
                let base=edges[index].rect
                let old=truck;truck+=dt*64
                if truck>base.width+60 {truck=0}
                let a=base.minX+old,b=base.minX+truck,y=base.minY
                if truck>=old {
                    for j in edges.indices where edges[j].id<0 && edges[j].rect.minY>=y-28 {
                        let sy=edges[j].rect.minY
                        for load in edges[j].clearSweep(from:CGPoint(x:a,y:sy),to:CGPoint(x:b,y:sy),radius:9) where load.falling {
                            trim.drop(load.p,area:load.area,vx:55,fluffy:true)
                        }
                    }
                }
                orange.addRoundedRect(in:CGRect(x:b-44,y:y-21,width:34,height:15),cornerWidth:4,cornerHeight:4)
                orange.addRoundedRect(in:CGRect(x:b-40,y:y-33,width:19,height:18),cornerWidth:4,cornerHeight:4)
                dark.addRect(CGRect(x:b-37,y:y-30,width:13,height:8))
                for q in [b-36,b-18]{dark.addEllipse(in:CGRect(x:q-6,y:y-12,width:12,height:12))}
                orange.move(to:CGPoint(x:b-11,y:y-5));orange.addLine(to:CGPoint(x:b-6,y:y-17));orange.addLine(to:CGPoint(x:b+1,y:y));orange.closeSubpath()
            }
        }
        guard enabled else{panel?.orderOut(nil);return}
        let w=72*scale,h=90*scale
        let candidates=edges.indices.filter{edges[$0].rect.minY>h && edges[$0].rect.width>=w && edges[$0].id != WeatherLedge.islandID}
        if release {
            release=false
            let nearest=candidates.filter{edges[$0].visible(mouse.x)}.min{abs(edges[$0].rect.minY-mouse.y)<abs(edges[$1].rect.minY-mouse.y)}
            if let j=nearest {target=edges[j].id;x=mouse.x-edges[j].rect.minX;progress=0}
        }
        guard let j=candidates.first(where:{edges[$0].id==target}) ?? candidates.first(where:{edges[$0].id>0}) ?? candidates.first else{panel?.orderOut(nil);return}
        let r=edges[j].rect
        if target != edges[j].id {target=edges[j].id;x=r.width*0.42;progress=0}
        let phase=t.truncatingRemainder(dividingBy:20)
        let raining=kind.wet && !kind.frozen && kind != .autumn
        let windy=kind == .wind || kind == .storm
        let sit=phase>14 && phase<18
        let close=hypot(mouse.x-r.minX-x,mouse.y-r.minY+h/2)<105
        if !actor.held && !sit && !close {
            x+=dt*(dir*(kind == .autumn ? 50:23)+(windy ? wind*0.22:0))
        }
        if x<w/2 {dir=1;x=w/2}
        if x>r.width-w/2 {dir = -1;x=r.width-w/2}
        let bounce:CGFloat=raining || kind == .autumn ? max(0,sin(t*3.3))*13:0
        var foot=CGPoint(x:r.minX+x,y:edges[j].surface(r.minX+x)-bounce)
        if actor.held {foot=CGPoint(x:mouse.x,y:mouse.y+h/2)}
        else if phase<3,let island=edges.first(where:{$0.id==WeatherLedge.islandID}),kind == .snow {
            let start=CGPoint(x:island.rect.midX,y:island.rect.maxY)
            let f=phase/3
            foot=CGPoint(x:start.x+(foot.x-start.x)*f,y:start.y+h+(foot.y-start.y-h)*f)
            string.move(to:start);string.addLine(to:CGPoint(x:foot.x,y:foot.y-h*0.6))
        }
        let rect=CGRect(x:foot.x-w/2,y:foot.y-h,width:w,height:h)
        let body=rect.insetBy(dx:9*scale,dy:2)
        if !actor.held && (frames.contains(where:{$0.intersects(body)}) || !stage.bounds.contains(body)){
            panel?.orderOut(nil);dir = -dir;x=r.width*0.5;return
        }
        if panel == nil {
            let p=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
            p.isOpaque=false;p.hasShadow=false;p.hidesOnDeactivate=false;p.backgroundColor = .clear
            p.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.dockWindow))+1)
            p.collectionBehavior=[.canJoinAllSpaces,.stationary,.fullScreenNone,.ignoresCycle]
            p.contentView=actor;panel=p
        }
        let frame=CGRect(x:screen.minX+rect.minX,y:screen.maxY-rect.maxY,width:w,height:h)
        if panel?.frame != frame {panel?.setFrame(frame,display:false)}
        panel?.ignoresMouseEvents = !actor.held && !body.contains(mouse)
        if panel?.isVisible != true {panel?.orderFrontRegardless()}
        actor.kind=kind;actor.t=t;actor.close=close;actor.sitting=sit
        actor.look=close ? max(-1,min(1,(mouse.x-foot.x)/26)):sin(t*1.3)
        actor.tilt=windy ? min(0.32,max(-0.32,wind*0.002))*sin(t*2):sin(t*4)*0.035
        actor.needsDisplay=true
        if raining {umbrella=CGRect(x:rect.minX+15*scale,y:rect.minY+12*scale,width:55*scale,height:12)}
        guard kind == .snow,physics else{return}
        let pressed=NSEvent.modifierFlags.contains(.control)
        if !actor.held && phase>3 && r.width>105 {
            if progress<1 && edges[j].visible(foot.x) {
                let k=edges[j].slot(foot.x),take=min(edges[j].profile[k],dt*1.6)
                edges[j].profile[k]-=take
                if progress==0 {anchor=x}
                progress=min(1,progress+take/12)
            }
            if progress>0 {
                let px=r.minX+min(r.width-14,anchor),py=edges[j].surface(px)
                let radius=12*progress
                white.addEllipse(in:CGRect(x:px-radius,y:py-2*radius,width:2*radius,height:2*radius))
                white.addEllipse(in:CGRect(x:px-radius*0.75,y:py-3.3*radius,width:radius*1.5,height:radius*1.5))
                if progress>0.65 {
                    for dx:CGFloat in [-3,3]{dark.addEllipse(in:CGRect(x:px+dx-1,y:py-radius*2.7,width:2.4,height:2.4))}
                    orange.addEllipse(in:CGRect(x:px,y:py-2.45*radius,width:7,height:3))
                }
            }
            if (pressed && !control) || t-lastThrow>12 {
                let start=CGPoint(x:foot.x,y:foot.y-33*scale)
                let velocity=CGPoint(x:max(-850,min(850,(mouse.x-start.x)/0.85)),y:max(-600,min(80,(mouse.y-start.y)/0.85-204)))
                trim.falling.append(FallingLoad(p:start,v:velocity,area:76,fluffy:true));lastThrow=t
            }
        }
        control=pressed
    }
}
