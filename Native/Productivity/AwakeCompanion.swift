import AppKit
import SwiftUI

enum MicroSound {
    private static var current:NSSound?
    static func play(_ name:String){
        guard UserDefaults.standard.object(forKey:"adaSounds") as? Bool ?? true,
              let sound=NSSound(named:NSSound.Name(name))?.copy() as? NSSound else{return}
        sound.volume=0.075
        current=sound
        sound.play()
    }
}

private struct Companion:View {
    var tap:Bool
    var body:some View {
        ZStack {
            Capsule().fill(LinearGradient(colors:[.mint,Color.teal],startPoint:.top,endPoint:.bottom))
                .frame(width:40,height:46)
            Capsule().fill(Color.black.opacity(0.86)).frame(width:34,height:20).offset(y:-5)
            HStack(spacing:8){ForEach(0..<2){_ in Capsule().fill(.white).frame(width:4,height:tap ? 2:8)}}.offset(y:-5)
            Circle().fill(.mint).frame(width:12,height:12).offset(x:tap ? -26:-16,y:tap ? -8:10)
            if tap {Circle().stroke(.white.opacity(0.75),lineWidth:1).frame(width:22,height:22).offset(x:-26,y:-8)}
        }.rotationEffect(.degrees(tap ? -9:0)).animation(.easeOut(duration:0.13),value:tap)
        .frame(width:88,height:78)
    }
}
final class AwakeCompanion {
    private var panel:NSPanel?
    private var timer:Timer?
    func show(){
        guard let display=NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) ?? NSScreen.main else{return}
        let r=display.visibleFrame
        let p=NSPanel(contentRect:CGRect(x:r.maxX-94,y:r.minY+4,width:88,height:78),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        p.backgroundColor = .clear;p.isOpaque=false;p.hidesOnDeactivate=false
        p.level = .floating;p.ignoresMouseEvents=true;p.hasShadow=false
        p.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle]
        p.contentView=NSHostingView(rootView:Companion(tap:false))
        panel=p;p.orderFrontRegardless()
        schedule()
    }
    private func schedule(){
        timer=Timer.scheduledTimer(withTimeInterval:.random(in:28...68),repeats:false){[weak self] _ in
            guard let self=self,let view=self.panel?.contentView as? NSHostingView<Companion> else{return}
            self.schedule()
            guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,self.panel?.occlusionState.contains(.visible)==true else{return}
            view.rootView=Companion(tap:true)
            MicroSound.play("Pop")
            DispatchQueue.main.asyncAfter(deadline:.now()+0.23){[weak view] in view?.rootView=Companion(tap:false)}
        }
    }
    func hide(){timer?.invalidate();timer=nil;panel?.orderOut(nil);panel=nil}
    deinit{hide()}
}
