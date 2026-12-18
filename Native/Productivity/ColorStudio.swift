import SwiftUI

struct StudioTone:Equatable {
    let r,g,b:Double
    init(_ c:NSColor) {
        let rgb=c.usingColorSpace(.sRGB) ?? .black
        r=min(1,max(0,rgb.redComponent));g=min(1,max(0,rgb.greenComponent));b=min(1,max(0,rgb.blueComponent))
    }
    var native:NSColor { NSColor(srgbRed:r,green:g,blue:b,alpha:1) }
    var color:Color { Color(nsColor:native) }
    var hex:String {String(format:"#%02X%02X%02X",Int((r*255).rounded()),Int((g*255).rounded()),Int((b*255).rounded()))}
    var luminance:Double {
        func linear(_ v:Double)->Double {v<=0.04045 ? v/12.92:pow((v+0.055)/1.055,2.4)}
        return 0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
    }
    func tone(_ k:Double)->StudioTone {
        func mix(_ v:Double)->Double {k<0 ? v*(1+k):v+(1-v)*k}
        return StudioTone(NSColor(srgbRed:mix(r),green:mix(g),blue:mix(b),alpha:1))
    }
    var name:String {
        let v=max(r,g,b)
        if v<0.08 {return L("Siyah")}
        if min(r,g,b)>0.94 {return L("Beyaz")}
        if v-min(r,g,b)<0.055 {return v<0.45 ? L("Koyu gri"):L("Gri")}
        let h=native.hueComponent*360
        if (12..<48).contains(h) && v<0.62 {return L("Kahverengi")}
        let names=[L("Kırmızı"),L("Turuncu"),L("Sarı"),L("Fıstık yeşili"),L("Yeşil"),L("Zümrüt"),L("Turkuaz"),L("Gök mavisi"),L("Mavi"),L("Mor"),L("Eflatun"),L("Pembe")]
        return (v<0.42 ? L("Koyu "):"")+names[Int((h+15)/30)%12]
    }
}

// One local frame per selection, released on click, escape or loss of focus.
final class PixelLens:NSView {
    private let frameImage:CGImage
    private let bitmap:NSBitmapImageRep
    private var cursor=CGPoint.zero
    private var current:StudioTone?
    var finish:((NSColor?)->Void)?
    override var acceptsFirstResponder:Bool {true}
    override var isFlipped:Bool {true}
    init(_ image:CGImage,size:CGSize){
        frameImage=image
        bitmap=NSBitmapImageRep(cgImage:image)
        super.init(frame:CGRect(origin:.zero,size:size))
        addTrackingArea(NSTrackingArea(rect:bounds,options:[.activeAlways,.mouseMoved,.inVisibleRect],owner:self,userInfo:nil))
    }
    required init?(coder:NSCoder){nil}
    override func resetCursorRects(){addCursorRect(bounds,cursor:.crosshair)}
    override func viewDidMoveToWindow(){if let w=window {sample(convert(w.mouseLocationOutsideOfEventStream,from:nil))}}
    override func mouseMoved(with event:NSEvent){sample(convert(event.locationInWindow,from:nil))}
    override func mouseDown(with event:NSEvent){sample(convert(event.locationInWindow,from:nil));finish?(current?.native)}
    override func rightMouseDown(with event:NSEvent){finish?(nil)}
    override func keyDown(with event:NSEvent){if event.keyCode==53 {finish?(nil)}}
    private var lens:CGRect {
        let x=cursor.x+147>bounds.width ? cursor.x-140:cursor.x+20
        let y=cursor.y+172>bounds.height ? cursor.y-164:cursor.y+16
        return CGRect(x:x,y:y,width:120,height:120)
    }
    private var pixel:CGPoint {
        CGPoint(x:max(0,min(CGFloat(frameImage.width-1),floor(cursor.x*CGFloat(frameImage.width)/bounds.width))),
                y:max(0,min(CGFloat(frameImage.height-1),floor(cursor.y*CGFloat(frameImage.height)/bounds.height))))
    }
    private func sample(_ p:CGPoint){
        setNeedsDisplay(lens.insetBy(dx:-6,dy:-44));cursor=p
        current=bitmap.colorAt(x:Int(pixel.x),y:Int(pixel.y)).map(StudioTone.init)
        setNeedsDisplay(lens.insetBy(dx:-6,dy:-44))
    }
    override func draw(_ dirtyRect:NSRect){
        guard let ctx=NSGraphicsContext.current?.cgContext else{return}
        func paint(_ rect:CGRect){
            ctx.saveGState()
            ctx.translateBy(x:rect.minX,y:rect.maxY);ctx.scaleBy(x:1,y:-1)
            ctx.draw(frameImage,in:CGRect(origin:.zero,size:rect.size));ctx.restoreGState()
        }
        ctx.interpolationQuality = .none
        paint(bounds)
        let l=lens
        ctx.saveGState();ctx.addEllipse(in:l);ctx.clip()
        ctx.setFillColor(NSColor.black.cgColor);ctx.fill(l)
        paint(CGRect(x:l.midX-(pixel.x+0.5)*8,y:l.midY-(pixel.y+0.5)*8,width:CGFloat(frameImage.width)*8,height:CGFloat(frameImage.height)*8))
        ctx.restoreGState()
        for (color,w) in [(NSColor.black,4.0),(.white,2.0)] {
            ctx.setStrokeColor(color.cgColor);ctx.setLineWidth(w)
            ctx.strokeEllipse(in:l);ctx.stroke(CGRect(x:l.midX-4,y:l.midY-4,width:8,height:8))
        }
        let bar=CGRect(x:l.minX+2,y:l.maxY+6,width:116,height:29)
        NSColor.black.setFill();NSBezierPath(roundedRect:bar,xRadius:14,yRadius:14).fill()
        current?.native.setFill();NSBezierPath(ovalIn:CGRect(x:bar.minX+10,y:bar.minY+7,width:15,height:15)).fill()
        (current?.hex ?? "").draw(at:CGPoint(x:bar.minX+35,y:bar.minY+6),withAttributes:[.font:NSFont.monospacedSystemFont(ofSize:14,weight:.bold),.foregroundColor:NSColor.white])
    }
}
final class LensPanel:NSPanel {
    override var canBecomeKey:Bool {true}
    override func resignKey(){super.resignKey();(contentView as? PixelLens)?.finish?(nil)}
}

struct ColorReceipt:View {
    let tone:StudioTone
    let formats,codes:[String]
    let recent:[StudioTone]
    @State var chosen:Int?
    let save:(String)->Void
    let change:(StudioTone)->Void
    let pick:()->Void
    let lens:()->Void
    let close:()->Void
    @State private var visible=false
    func contrast(_ dark:Bool)->some View {
        let ratio=dark ? (tone.luminance+0.05)/0.05:1.05/(tone.luminance+0.05)
        return HStack {Text("Aa").bold();Text(String(format:"%.2f",ratio));Spacer();Text(ratio>=7 ? "AAA":ratio>=4.5 ? "AA":L("Düşük")).font(.caption2)}
            .foregroundColor(dark ? .black:.white).padding(9).background(tone.color,in:RoundedRectangle(cornerRadius:10))
    }
    var body:some View {
        VStack(spacing:8){
            HStack{
                VStack(alignment:.leading,spacing:6){
                    Text(tone.name).font(.caption)
                    Button(tone.hex){save(tone.hex);chosen=0}.font(.system(size:23,weight:.bold,design:.monospaced))
                }
                Spacer()
                Button(action:pick){Label(L("Tekrar"),systemImage:"eyedropper").padding(7).background(.primary.opacity(0.12),in:Capsule())}
                Button(action:close){Image(systemName:"xmark.circle.fill").font(.title2)}.accessibilityLabel(L("Kapat"))
            }.padding(12).foregroundColor(tone.luminance>0.179 ? .black:.white).background(tone.color,in:RoundedRectangle(cornerRadius:15))
            HStack(spacing:4){
                ForEach([0.74,0.38,0.0,-0.32,-0.65],id:\.self){ k in
                    let t=tone.tone(k)
                    Button(action:{change(t)}){RoundedRectangle(cornerRadius:7).fill(t.color).frame(height:23)
                        .overlay(RoundedRectangle(cornerRadius:7).stroke(.white.opacity(k==0 ? 0.95:0.14),lineWidth:1.5))}
                    .help(t.hex).accessibilityLabel(t.hex)
                }
            }
            VStack(spacing:3){
                ForEach(formats.indices,id:\.self){ i in
                    Button(action:{save(codes[i]);chosen=i}){
                        HStack{
                            Text(formats[i]).font(.system(size:11,weight:.medium)).foregroundColor(.secondary).frame(width:45,alignment:.leading)
                            Text(codes[i]).font(.system(size:12,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.58)
                            Spacer(minLength:1)
                            Image(systemName:chosen==i ? "checkmark.circle.fill":"doc.on.doc").foregroundColor(chosen==i ? .mint:.secondary)
                        }.padding(.horizontal,10).frame(height:32).background(.white.opacity(chosen==i ? 0.11:0.05),in:RoundedRectangle(cornerRadius:8))
                    }.help(codes[i])
                }
            }
            HStack{contrast(false);contrast(true)}
            HStack{Text(L("Son renkler")).foregroundColor(.secondary);Spacer();Button(action:lens){Label(L("HEX büyüteci"),systemImage:"plus.magnifyingglass").foregroundColor(.mint)}}.font(.caption)
            HStack(spacing:11){
                ForEach(recent.indices,id:\.self){i in
                    Button(action:{change(recent[i])}){Circle().fill(recent[i].color).frame(width:25,height:25).overlay(Circle().stroke(.white.opacity(tone==recent[i] ? 1:0.22),lineWidth:1.4))}.help(recent[i].hex).accessibilityLabel(recent[i].hex)
                }
                Spacer(minLength:0)
            }
        }.buttonStyle(.plain).padding(14).frame(width:330,height:420)
        .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))
        .environment(\.colorScheme,.dark).scaleEffect(visible ? 1:0.95).opacity(visible ? 1:0)
        .onAppear{withAnimation(.easeOut(duration:0.17)){visible=true}}
    }
}
