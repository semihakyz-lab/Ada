import AppKit
import QuartzCore

/// A non-activating, click-through layer on Ada's selected display.
/// No event monitors, screenshots,  network calls.
final class DesktopWeather {
    weak var island:NSPanel?
    private let play=PlayScene()
    private let geometry=WeatherColliders()
    private var protectedLayer=CALayer()
    private var dry=DryWorkspace()
    private let strip=DockCaps()
    private var trim=ExteriorTrim()
    private let autumn=AutumnLeaves()
    private var nextMask=0.0
    private var frames=[(Int,CGRect)]()
    private var shields=[CGRect]()
    var cleaning=true
    private var renderer:WeatherMetal?
    private var running=false
    private var ridges=[SIMD4<Float>]()
    private var surfaces=[SkySurface]()
    private var gpuClock:Timer?
    private var lastGPU=0.0
    private var gpuStart=0.0
    private var ledgeIndex=[Int:Int]()
    var amount:CGFloat=0.5
    var overrideWind:CGFloat?
    private var snowWind:CGFloat {
        let mean=overrideWind ?? (12+wind*1.15)
        return mean*(1+0.14*sin(time*1.7)+0.08*sin(time*0.63))
    }
    var physics=true {
        didSet {
            guard oldValue != physics else{return}
            scan=0
            if !physics {
                sweepAll();ledges=[];obstacles=[];surfaces=[];ledgeIndex=[:];strip.hide()
            }
        }
    }
    private var window:NSPanel?
    private var stage=CALayer()
    private let dock=DockGeometry()
    private var obstacles=[CGRect]()
    private var depth=[CGFloat]()
    private var plow=WeatherTool()
    private var brush=CAShapeLayer()
    private var timer:Timer?
    private var mode:SkyMode?
    private var screenFrame=CGRect.zero
    private var wind:CGFloat=0
    private var density=1
    private var previous=0.0,scan=0.0
    private var time:CGFloat=0
    private var lastMouse=CGPoint(x:-500,y:-500)
    private var motion:CGFloat=0,still:CGFloat=0,cap:CGFloat=0
    private var particles=[SkyParticle](),sprites=[CALayer]()
    private var clouds=[CALayer]()
    private var ledges=[WeatherLedge]()
    private var debris=[(layer:CALayer,vx:CGFloat,vy:CGFloat,life:CGFloat)]()
    private var banks=[Int:CAShapeLayer]()
    private var cursorCap=CALayer(),light=CALayer()
    private var reduced=false
    private var slow=false
    private var width:CGFloat {screenFrame.width}
    private var height:CGFloat {screenFrame.height}
    private func clear(){
        gpuClock?.invalidate();gpuClock=nil
        play.reset()
        IconAccess.shared.reset()
        strip.hide();geometry.reset();autumn.clear();nextMask=0;frames=[];shields=[]
        protectedLayer=CALayer();dry=DryWorkspace();trim=ExteriorTrim()
        renderer=nil;running=false;ridges=[];surfaces=[];ledgeIndex=[:]
        timer?.invalidate();timer=nil
        window?.orderOut(nil);window=nil
        stage=CALayer();cursorCap=CALayer();light=CALayer()
        depth=[];obstacles=[];debris=[];particles=[];sprites=[];clouds=[];banks=[:];ledges=[]
        time=0;scan=0;motion=0;still=0;cap=0;mode=nil
    }
    deinit {gpuClock?.invalidate();timer?.invalidate();window?.orderOut(nil)}
    func update(on screen:NSScreen?,mode requested:SkyMode?,wind speed:Int,density level:Int){
        guard let screen=screen,let requested=requested,requested != .live else{
            if window != nil {clear();geometry.reset()};return
        }
        play.refresh()
        let quiet=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let save=ProcessInfo.processInfo.isLowPowerModeEnabled
        wind=CGFloat(max(0,min(70,speed)))
        if mode==requested && screenFrame==screen.frame && (running || density==level) && reduced==quiet && slow==save{return}
        let retained = mode==requested && screenFrame==screen.frame ? ledges:[]
        clear()
        ledges=retained
        mode=requested;screenFrame=screen.frame;density=level;reduced=quiet;slow=save
        let w=NSPanel(contentRect:screen.frame,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        w.isOpaque=false;w.backgroundColor = .clear;w.hasShadow=false;w.hidesOnDeactivate=false
        w.isReleasedWhenClosed=false;w.ignoresMouseEvents=true;w.isMovable=false;w.animationBehavior = .none
        w.level = NSWindow.Level(rawValue:NSWindow.Level.normal.rawValue-1)
        w.collectionBehavior=[.canJoinAllSpaces,.stationary,.fullScreenNone,.ignoresCycle]
        w.setFrame(screenFrame,display:false)
        let view=NSView(frame:CGRect(origin:.zero,size:screenFrame.size))
        // AppKit controls its backing layer. Transform a separate child once,
        // around its centre, so physics y=0 maps to the top of this display.
        view.wantsLayer=true;w.contentView=view
        stage.bounds=view.bounds
        stage.position=CGPoint(x:view.bounds.midX,y:view.bounds.midY)
        stage.setAffineTransform(CGAffineTransform(scaleX:1,y:-1))
        stage.masksToBounds=true
        protectedLayer.frame=view.bounds;protectedLayer.isHidden=true
        view.layer?.addSublayer(protectedLayer)
        protectedLayer.addSublayer(stage)
        stage.addSublayer(trim.root)
        window=w
        CATransaction.begin();CATransaction.setDisableActions(true)
        setup(requested)
        CATransaction.commit()
        w.orderFrontRegardless()
        previous=ProcessInfo.processInfo.systemUptime
        if quiet {
            let stillTimer=Timer(timeInterval:0.18,repeats:true){[weak self] _ in self?.tick()}
            RunLoop.main.add(stillTimer,forMode:.common);timer=stillTimer;tick();return
        }
        if [.rain,.snow,.storm,.drizzle,.ice,.frost,.autumn].contains(requested) {
            let born=ProcessInfo.processInfo.systemUptime
            gpuStart=born
            let engine=WeatherMetal(size:screen.frame.size,snow:requested == .snow || requested == .frost) { [weak self] ok in
                guard let self=self,ok,self.gpuStart==born,self.renderer != nil else{return}
                self.running=true
                self.sprites.forEach{$0.removeFromSuperlayer()}
                self.sprites=[];self.particles=[];self.depth=[]
                self.lastGPU=ProcessInfo.processInfo.systemUptime
                let hz=save ? 30:min(120,max(60,screen.maximumFramesPerSecond))
                let pulse=Timer(timeInterval:1/Double(hz),repeats:true){ [weak self] _ in self?.frameGPU() }
                RunLoop.main.add(pulse,forMode:.common);self.gpuClock=pulse
            }
            renderer=engine
            if let engine=engine {
                protectedLayer.addSublayer(engine.layer)
                engine.impact={ [weak self] hits in
                    guard let self=self,self.physics,self.gpuStart==born else{return}
                    for (id,x) in hits.prefix(64) {
                        if id==Int.min,let u=self.play.umbrella {
                            self.scatter([CGPoint(x:x,y:u.minY)],side:x<u.midX ? -1:1);continue
                        }
                        guard let j=self.ledgeIndex[id],self.ledges[j].visible(x) else{continue}
                        self.ledges[j].deposit(x,frozen:requested.frozen,intensity:self.amount,wind:requested == .snow ? self.snowWind:0)
                    }
                }
            }
        }
        let fps:Double=save ? 15 : requested.wet || requested == .wind ? 30:20
        let clock=Timer(timeInterval:1/fps,repeats:true){[weak self] _ in self?.tick()}
        clock.tolerance=0.003
        RunLoop.main.add(clock,forMode:.common);timer=clock
        tick()
    }
    private func frameGPU(){
        guard running,let kind=mode,window?.isVisible==true else{return}
        let now=ProcessInfo.processInfo.systemUptime
        let dt=min(0.05,now-lastGPU);lastGPU=now
        let velocity=kind == .snow ? snowWind:overrideWind ?? (kind == .storm ? 150:12+wind*1.15)
        let fall=kind.speed*(0.65+0.7*amount)
        renderer?.submit(.init(scene:.init(Float(width),Float(height),Float(dt),Float(now-gpuStart)),
            air:.init(Float(velocity),Float(fall),(kind == .snow || kind == .frost) ? 1:0,Float(surfaces.count)),
            mouse:.init(Float(lastMouse.x),Float(lastMouse.y),Float(motion),0),
            intensity:Float(min(slow ? 0.6:1,amount)),ridges:ridges,surfaces:surfaces))
    }
    private func sprite(_ size:CGSize,_ color:NSColor)->CALayer{
        let l=CALayer();l.bounds=CGRect(origin:.zero,size:size);l.backgroundColor=color.cgColor
        l.cornerRadius=min(size.width,size.height)*0.5
        stage.addSublayer(l);return l
    }
    private func glow(_ tint:NSColor,diameter:CGFloat)->CALayer{
        let l=CAGradientLayer();l.type = .radial
        l.colors=[tint.cgColor,tint.withAlphaComponent(0).cgColor]
        l.startPoint=CGPoint(x:0.5,y:0.5);l.endPoint=CGPoint(x:1,y:1)
        l.bounds=CGRect(x:0,y:0,width:diameter,height:diameter)
        stage.addSublayer(l);return l
    }
    private func setup(_ kind:SkyMode){
        if [.sun,.night,.partly,.storm].contains(kind){
            let night=kind == .night || kind == .storm
            light=glow((night ? NSColor.systemIndigo:NSColor.systemOrange).withAlphaComponent(0.42),diameter:450)
            light.position=CGPoint(x:width*0.79,y:27)
            if kind != .storm {
                let orb=sprite(CGSize(width:40,height:40),(night ? NSColor.white:NSColor.systemYellow).withAlphaComponent(0.82))
                orb.position=CGPoint(x:width*0.79,y:49)
                orb.shadowColor=orb.backgroundColor;orb.shadowOpacity=0.9;orb.shadowRadius=15
                if night {
                    let mask=CAShapeLayer(),path=CGMutablePath()
                    path.addEllipse(in:orb.bounds);path.addEllipse(in:orb.bounds.offsetBy(dx:9,dy:-6))
                    mask.path=path;mask.fillRule = .evenOdd;orb.mask=mask
                }
            }
        }
        if kind != .sun && kind != .night {
            let n=min(14,max(3,Int(width/(kind == .partly ? 490:275))))
            for i in 0..<n {
                let group=CALayer()
                let length=CGFloat.random(in:270...485)
                group.bounds=CGRect(x:0,y:0,width:length,height:125)
                let tone:NSColor=kind == .storm || kind == .rain ? .init(red:0.42,green:0.52,blue:0.7,alpha:1):.init(red:0.89,green:0.95,blue:1,alpha:1)
                for j in 0..<9 {
                    let puff=CAGradientLayer();puff.type = .radial
                    let c=tone.blended(withFraction:CGFloat(j%3)*0.085,of:.white) ?? tone
                    puff.colors=[c.withAlphaComponent(0.57).cgColor,c.withAlphaComponent(0.34).cgColor,c.withAlphaComponent(0).cgColor]
                    puff.locations=[0,0.56,1];puff.startPoint=CGPoint(x:0.5,y:0.5);puff.endPoint=CGPoint(x:1,y:1)
                    let h=CGFloat.random(in:60...125)
                    puff.frame=CGRect(x:length*(CGFloat(j)*0.092-0.04),y:98-h,width:length*0.36,height:h)
                    group.addSublayer(puff)
                }
                group.opacity=kind == .fog ? 0.25:0.45
                group.position=CGPoint(x:width*CGFloat(i)/CGFloat(n),y:kind == .fog ? CGFloat.random(in:40...height*0.75):CGFloat.random(in:4...45))
                group.shouldRasterize=true;group.rasterizationScale=1
                stage.addSublayer(group);clouds.append(group)
            }
        }
        let count=min(500,max(35,Int(width*height/14000)))*(density+1)
        let total=min((slow ? 58:160)*(density+1),kind.wet ? count:count/3)
        let texture=SkyTexture.make(kind)
        for _ in 0..<total {
            let z=CGFloat.random(in:0...0.16)+[CGFloat(0.03),0.42,0.81].randomElement()!
            depth.append(z)
            let radius:CGFloat=kind == .snow ? 3+z*8:kind == .hail ? 3+z*5:2+z*3
            var size=CGSize(width:radius,height:radius)
            if kind == .wind || kind == .fog {size=CGSize(width:35+z*60,height:8+z*10)}
            else if kind.wet && kind != .snow && kind != .hail {size=CGSize(width:radius,height:5+z*10)}
            let l=sprite(size,kind == .sun ? .systemYellow:.white)
            if let image=texture {l.backgroundColor=nil;l.contents=image;l.cornerRadius=0}
            l.opacity=Float(0.36+z*0.58)
            let point=CGPoint(x:CGFloat.random(in:0...width),y:CGFloat.random(in:0...height))
            l.position=point;sprites.append(l)
            particles.append(SkyParticle(p:point,phase:CGFloat.random(in:0...6.28)))
        }
        plow=WeatherTool();plow.build(kind);stage.addSublayer(plow.root);plow.root.zPosition=50
        brush=CAShapeLayer()
        brush.path=CGPath(ellipseIn:CGRect(x:-55,y:-55,width:110,height:110),transform:nil)
        brush.fillColor=NSColor.white.withAlphaComponent(0.055).cgColor
        brush.strokeColor=NSColor.white.withAlphaComponent(0.54).cgColor
        brush.lineWidth=1.4;brush.opacity=0;stage.addSublayer(brush)
        cursorCap=sprite(CGSize(width:16,height:1),NSColor.white.withAlphaComponent(0.93));cursorCap.isHidden=true
    }
    private func scatter(_ points:[CGPoint],side:CGFloat=0,falling:Bool=false){
        guard !reduced,let kind=mode else{return}
        for pt in points.prefix(max(0,60-debris.count)){
            let r=falling ? CGFloat.random(in:2.5...6):CGFloat.random(in:1.5...4.5)
            let l=sprite(CGSize(width:r,height:r),kind.frozen ? .white:.systemCyan)
            if kind == .autumn {l.backgroundColor=ExteriorTrim.colors.randomElement()?.cgColor}
            if kind == .frost || kind == .ice {l.cornerRadius=0;l.setAffineTransform(CGAffineTransform(rotationAngle:r))}
            if falling && !kind.frozen {l.setAffineTransform(CGAffineTransform(scaleX:0.58,y:1.8))}
            l.position=pt
            let vx=side==0 ? CGFloat.random(in:-100...100):side*CGFloat.random(in:35...125)
            let vy=falling ? CGFloat.random(in:5...60):CGFloat.random(in:-132 ... -40)
            debris.append((l,vx,vy,falling ? 1.1:0.62))
        }
    }
    private func scanWindows(now:Double,dragging:Bool){
        guard let primary=NSScreen.screens.first else{return}
        dock.refresh(now:now,near:min(lastMouse.x,width-lastMouse.x,height-lastMouse.y)<145)
        let icons=dock.items.compactMap { id,bounds -> (Int,CGRect)? in
            let r=bounds.offsetBy(dx:-screenFrame.minX,dy:screenFrame.maxY-primary.frame.maxY)
            return stage.bounds.contains(CGPoint(x:r.midX,y:r.midY)) ? (id,r):nil
        }
        let bottom=ExteriorMask.bottomDock(icons:icons.map{$0.1},screen:stage.bounds,detected:geometry.dockFrame)
        strip.align(bottom,screen:screenFrame,windows:shields)
        var objects=icons
        if let bottom=bottom {objects.append((-998,bottom))}
        objects+=frames
        let files=geometry.icons(now,screen:screenFrame,primary:primary.frame)
        objects+=files
        objects.append((WeatherLedge.floorID,CGRect(x:0,y:height-1,width:width,height:18)))
        IconAccess.shared.scan(dock:icons.count,files:files.count)
        obstacles=objects.map{$0.1}
        let next=WeatherLedge.build(objects,old:ledges,screen:stage.bounds)
        for id in Array(banks.keys) where !next.contains(where:{$0.id==id}) {banks.removeValue(forKey:id)?.removeFromSuperlayer()}
        ledges=next
        surfaces=physics ? SkySurface.spans(next):[]
        ledgeIndex=[:]
        for j in ledges.indices {ledgeIndex[ledges[j].id]=j}
        for i in ledges.indices {
            let r=ledges[i].rect
            if ledges[i].shake.sample(r.midX,now:now,dragging:dragging) {
                let ledge=ledges[i]
                var loose=[CGPoint]()
                for j in ledge.profile.indices where ledge.mask[j] && ledge.profile[j]>0.5 {
                    loose.append(CGPoint(x:r.minX+(CGFloat(j)+0.5)*ledge.width,y:r.minY-ledge.profile[j]))
                }
                for cell in ledge.profile.indices where ledge.mask[cell] && ledge.profile[cell]>0.05 {
                    let side:CGFloat=cell<ledge.profile.count/2 ? -1:1
                    let origin=CGPoint(x:side<0 ? r.minX-1:r.maxX+1,y:r.minY-ledge.profile[cell])
                    trim.drop(origin,area:ledge.profile[cell]*ledge.width,vx:side*CGFloat.random(in:24...130),fluffy:mode == .snow)
                }
                ledges[i].profile=Array(repeating:0,count:ledge.mask.count)
                banks.removeValue(forKey:ledge.id)?.removeFromSuperlayer()
            }
        }
    }
    private func paint(_ edge:WeatherLedge,frozen:Bool){
        let bank=banks[edge.id] ?? CAShapeLayer()
        if bank.superlayer==nil {stage.addSublayer(bank);banks[edge.id]=bank}
        let y=ceil(edge.height)+2
        bank.frame=CGRect(x:edge.rect.minX,y:edge.rect.minY-y,width:edge.rect.width,height:y+edge.radius+1)
        let path=CGMutablePath()
        for i in edge.mask.indices where edge.mask[i] {
            let x=CGFloat(i)*edge.width,x1=x+edge.width
            let l=edge.edgeHeight(i),r=edge.edgeHeight(i+1)
            if max(l,r)<0.12 {continue}
            let a=y+edge.corner(x),b=y+edge.corner(x1)
            let mid=(x+x1)/2
            let wave=frozen ? 0:sin(time*2+CGFloat(i)*0.27)*0.25
            path.move(to:CGPoint(x:x,y:a))
            path.addLine(to:CGPoint(x:x,y:a-l))
            path.addQuadCurve(to:CGPoint(x:x1,y:b-r),control:CGPoint(x:mid,y:y+edge.corner(mid)-(l+r)/2+wave))
            path.addLine(to:CGPoint(x:x1,y:b))
            path.addQuadCurve(to:CGPoint(x:x,y:a),control:CGPoint(x:mid,y:y+edge.corner(mid)))
            path.closeSubpath()
        }
        bank.path=path
        bank.fillColor=(frozen ? NSColor.white.withAlphaComponent(0.88):NSColor.systemCyan.withAlphaComponent(0.57)).cgColor
        bank.strokeColor=nil
    }
    func sweepAll(){
        play.reset()
        for j in ledges.indices {
            ledges[j].profile=Array(repeating:0,count:ledges[j].mask.count)
            ledges[j].cooldown=Array(repeating:2,count:ledges[j].mask.count)
        }
        banks.values.forEach{$0.removeFromSuperlayer()};banks.removeAll()
        trim.clear();strip.paint([],kind:mode ?? .snow);ridges=[];cap=0;still=0;cursorCap.isHidden=true
    }
    private func tick(){
        guard let kind=mode,window?.isVisible==true else{return}
        let now=ProcessInfo.processInfo.systemUptime
        let dt=CGFloat(min(0.08,now-previous));previous=now
        let point=NSEvent.mouseLocation,mouse=CGPoint(x:point.x-screenFrame.minX,y:screenFrame.maxY-point.y)
        let oldMouse=lastMouse
        let delta=hypot(mouse.x-lastMouse.x,mouse.y-lastMouse.y)
        lastMouse=mouse
        motion=max(motion*exp(-dt*5),min(1,delta/12))
        still=delta>1 ? 0:still+dt
        if !reduced {time+=dt}
        CATransaction.begin();CATransaction.setDisableActions(true)
        defer {CATransaction.commit()}
        if now>=nextMask,let main=NSScreen.screens.first {
            let moving=NSEvent.pressedMouseButtons & 1 != 0
            nextMask=now+(moving ? 0.03:0.11)
            frames=geometry.collect(screen:screenFrame,primary:main.frame,panel:island)
            shields=frames.map{$0.1}
            dry.apply(to:protectedLayer,windows:shields,ready:geometry.ready)
        }
        if reduced || !geometry.ready {return}
        let interactive=kind.wet || kind == .wind || kind == .fog
        let dragging=interactive && NSEvent.pressedMouseButtons & 1 != 0
        if (physics && interactive || play.enabled) && now>=scan {
            scan=now+(dragging ? 0.035: min(mouse.x,width-mouse.x,height-mouse.y)<145 ? 0.1:0.18)
            scanWindows(now:now,dragging:dragging)
        }
        for i in debris.indices.reversed(){
            var d=debris[i];d.life-=dt
            if d.life<=0 {d.layer.removeFromSuperlayer();debris.remove(at:i);continue}
            d.vy+=dt*700;d.layer.position=CGPoint(x:d.layer.position.x+d.vx*dt,y:d.layer.position.y+d.vy*dt)
            d.layer.opacity=Float(min(1,d.life*3));debris[i]=d
        }
        if !clouds.isEmpty {
            for (i,l) in clouds.enumerated() {
                var p=l.position
                p.x+=dt*(6+CGFloat(i%3)*4+wind*0.45)
                if p.x>width+l.bounds.width/2 {p.x = -l.bounds.width/2}
                l.position=p
                l.opacity=Float((kind == .fog ? 0.25:0.45)*(1-motion*max(0,1-hypot(mouse.x-p.x,mouse.y-p.y)/230)))
            }
        }
        if kind == .storm {light.opacity=Float(pow(max(0,cos(time*0.86)),24))*0.83}
        else {light.opacity=Float(0.83+0.16*sin(time*1.6))}
        let breeze:CGFloat=kind == .snow ? snowWind:overrideWind ?? (kind == .wind ? 156:kind == .night ? 0:kind == .storm ? 150:kind == .fog ? 33:12+wind*1.15)
        if kind == .autumn {
            autumn.advance(stage:stage,edges:&ledges,amount:amount,wind:breeze,dt:dt,time:time,mouse:mouse,motion:motion)
        }
        let frozen=kind.frozen
        if cap>1 && delta>1 {scatter(Array(repeating:oldMouse,count:5))}
        if physics && cleaning && still>0.65 && kind == .snow && !dragging && ledges.contains(where:{$0.visible(mouse.x) && abs($0.rect.minY-mouse.y)<15}) {cap=min(6,cap+dt*1.1)}else{cap=0}
        cursorCap.isHidden=cap==0
        if cap>0 {
            cursorCap.bounds=CGRect(x:0,y:0,width:8+cap*1.6,height:cap);cursorCap.cornerRadius=cap/2
            cursorCap.position=CGPoint(x:mouse.x+2,y:mouse.y-cap/2-1)
        }
        for i in particles.indices {
            var part=particles[i]
            let old=part.p
            let z=depth[i]
            let speed=kind.speed*(0.65+z*0.66)*(0.65+amount*0.7)
            let stream=kind == .wind || kind == .fog
            let flow=interactive ? SkyFlow.velocity(at:old,boxes:obstacles,time:time,speed:breeze*(0.75+z*0.5),screen:height):CGPoint(x:breeze,y:0)
            part.step(dt:dt,t:time,cursor:mouse,motion:motion,fall:speed,breeze:flow.x)
            part.p.y+=dt*flow.y*(stream ? 1:kind == .snow ? 0.66:0.13)
            if interactive {
                if obstacles.contains(where:{$0.contains(old)}) {
                    part=SkyParticle(p:CGPoint(x:stream ? -6:CGFloat.random(in:0...width),y:stream ? CGFloat.random(in:0...height):-8),phase:part.phase)
                    particles[i]=part;sprites[i].position=part.p;continue
                }
                if stream {part.p=SkyFlow.slide(old,part.p,boxes:obstacles)}
            }
            var reset=part.p.y>height+10
            if kind.wet && !reset {
                for j in ledges.indices where ledges[j].catches(old,part.p) {
                    let surface=ledges[j].surface(part.p.x)
                    let hit=old.x+(part.p.x-old.x)*min(1,max(0,(surface-old.y)/max(0.01,part.p.y-old.y)))
                    ledges[j].deposit(hit,frozen:frozen,intensity:amount,wind:kind == .snow ? breeze:0)
                    if !frozen && (z>0.82 || ledges[j].id<0) {scatter([CGPoint(x:hit,y:surface),CGPoint(x:hit,y:surface)])}
                    if kind == .hail && !part.bounced {
                        part.p.y=ledges[j].rect.minY-ledges[j].height-1;part.lift = -speed*1.65;part.bounced=true
                    } else {reset=true}
                    break
                }
            }
            if kind.wet && !reset && !part.bounced {part.p=SkyFlow.slide(old,part.p,boxes:obstacles)}
            let travel=CGPoint(x:part.p.x-old.x,y:part.p.y-old.y)
            if (reset && kind.wet) || part.p.y < -40 {
                part=SkyParticle(p:CGPoint(x:CGFloat.random(in:0...width),y:kind.wet ? -6:height),phase:part.phase)
            }
            if !kind.wet && part.p.y>height {part.p.y=0}
            if part.p.x>width+8 {part.p.x = -7}
            if part.p.x < -8 {part.p.x=width+7}
            let l=sprites[i];l.position=part.p
            if kind.wet && (!frozen || kind == .ice) {l.setAffineTransform(CGAffineTransform(rotationAngle:-atan2(travel.x,travel.y)))}
            else if stream {l.setAffineTransform(CGAffineTransform(rotationAngle:atan2(travel.y,travel.x)))}
            else if kind == .snow {
                var tilt=CATransform3DIdentity;tilt.m34 = -1/60
                tilt=CATransform3DRotate(tilt,time*0.85+part.phase,0,0,1)
                l.transform=CATransform3DRotate(tilt,1.15*sin(time*1.9+part.phase),1,0,0)
            }
            if !kind.wet {l.opacity=Float(0.26+0.19*sin(time*1.6+part.phase))}
            particles[i]=part
        }
        play.step(stage:stage,screen:screenFrame,edges:&ledges,frames:shields,mouse:mouse,dt:dt,t:time,kind:kind,wind:breeze,trim:trim,physics:physics)
        let snow=kind == .snow && physics
        let canClean=physics && cleaning && kind.wet
        let sweeping=canClean && delta>0.4 && oldMouse.x != -500
        let radius:CGFloat=kind == .autumn ? 42:kind.frozen ? 29:36
        let nearEdge=canClean && ledges.contains { e in
            let r=e.rect
            if e.visible(mouse.x) && mouse.y>=e.surface(mouse.x)-radius && mouse.y<=r.minY {return true}
            return r.insetBy(dx:-radius,dy:-radius).union(CGRect(x:r.minX,y:r.maxY,width:r.width,height:kind.frozen ? 70:0)).contains(mouse) && !r.insetBy(dx:4,dy:4).contains(mouse)
        }
        plow.follow(mouse,dx:mouse.x-oldMouse.x,visible:nearEdge,dt:dt)
        strip.tool.build(kind)
        strip.tool.follow(mouse,dx:mouse.x-oldMouse.x,visible:nearEdge,dt:dt)
        if physics && kind.wet {
            trim.advance(dt:dt,wind:breeze,height:height,edges:&ledges,kind:kind)
            let fragments=trim.update(ledges,kind:kind,dt:dt,time:time,amount:amount,from:oldMouse,to:mouse,clean:sweeping,radius:radius)
            if !fragments.isEmpty {scatter(fragments,side:mouse.x<oldMouse.x ? -1:1)}
        }
        brush.position=mouse
        brush.opacity=max(0,brush.opacity-Float(dt*3))
        for j in ledges.indices {
            // Foreground snow and spray reach small icons even in the rain shadow of a window.
            if physics && kind.wet && ledges[j].id<0 {
                let r=ledges[j].rect
                let flux=r.width*amount*dt*(frozen ? 0.036:0.095)
                for _ in 0..<Int(flux+CGFloat.random(in:0..<1)) {
                    let x=r.minX+CGFloat.random(in:0..<r.width)
                    ledges[j].deposit(x,frozen:frozen,intensity:amount,wind:snow ? breeze:0)
                }
            }
            if sweeping {
                let loads=ledges[j].clearSweep(from:oldMouse,to:mouse,radius:radius,frozen:frozen)
                for load in loads {
                    if load.falling {
                        trim.drop(load.p,area:load.area,vx:load.side*min(185,25+delta*4),fluffy:snow)
                    } else if load.area>2 {
                        scatter([load.p],side:load.side)
                    }
                }
            }
            if ledges[j].height==0 && !ledges[j].cooldown.contains(where:{$0>0}) {banks.removeValue(forKey:ledges[j].id)?.removeFromSuperlayer();continue}
            if kind.wet {
                if snow {ledges[j].transportSnow(wind:breeze,dt:dt)}
                ledges[j].conform()
                ledges[j].settle(frozen:frozen)
                for (pt,side,mass) in ledges[j].spill(snow:snow,dt:dt) {
                    trim.drop(pt,area:mass*ledges[j].width,vx:side*CGFloat.random(in:16...55),fluffy:snow)
                }
            }
            for k in ledges[j].profile.indices {
                ledges[j].cooldown[k]=max(0,ledges[j].cooldown[k]-dt)
                if kind == .autumn {ledges[j].profile[k]=max(0,ledges[j].profile[k]-dt*0.08)}
            }
            if !(running && kind == .snow) && ledges[j].height>0.12 {paint(ledges[j],frozen:frozen)}
            else {banks.removeValue(forKey:ledges[j].id)?.removeFromSuperlayer()}
        }
        if running && kind.wet && physics {
            surfaces=SkySurface.spans(ledges)
            if let u=play.umbrella {
                let cap=SkySurface(id:Int.min,ends:SIMD4(1,1,0,0),span:SIMD4(Float(u.minX),Float(u.maxX),Float(u.minY),1))
                surfaces.insert(cap,at:surfaces.firstIndex(where:{$0.span.z>cap.span.z}) ?? surfaces.count)
            }
        }
        strip.paint(ledges,kind:kind)
        if running && kind == .snow {ridges=SnowRidge.segments(ledges)}
    }
}
