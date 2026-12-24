import SwiftUI
import AppKit

enum GlassMode: String, CaseIterable, Identifiable {
    case takt = "Takt"
    case automatic = "Otomatik", black = "Pitch Black", glass = "Liquid Glass"
    case silver = "Gümüş", copper = "Bakır", gold = "Altın", steel = "Çelik"
    var metal: Color? {
        switch self {
        case .silver:return Color(red:0.81,green:0.86,blue:1)
        case .copper:return Color(red:1,green:0.57,blue:0.38)
        case .gold:return Color(red:1,green:0.79,blue:0.38)
        case .steel:return Color(red:0.46,green:0.78,blue:0.88)
        default:return nil
        }
    }
    var id: String { rawValue }
}

final class GlassModel: ObservableObject {
    private let store = UserDefaults.standard
    @Published var mode: GlassMode { didSet { store.set(mode.rawValue, forKey: "glassMode") } }
    @Published var intensity: Double { didSet { store.set(intensity, forKey: "blurStrength") } }
    @Published var edge: Double { didSet { store.set(edge, forKey: "specular") } }
    @Published var menuOpen = false
    @Published var notch = false
    @Published var dock = false
    @Published var radius: CGFloat = 20
    @Published var drop = false
    @Published var bright = true
    @Published var tint: Color = .clear
    var isBlack: Bool { mode == .black || (mode == .automatic && notch) }
    init() {
        let d = UserDefaults.standard
        mode = GlassMode(rawValue:d.string(forKey:"glassMode") ?? "") ?? .takt
        intensity = d.object(forKey:"blurStrength") as? Double ?? 0.84
        edge = d.object(forKey:"specular") as? Double ?? 0.36
    }

    // Read only the small area under the panel, if screen capture was already granted.
    // Without access use the conservative dark surface. No pixels are persisted.
    func updateContrast(for panel: NSPanel) {
        #if !APP_STORE
        guard menuOpen, !isBlack, panel.isVisible, let primary = NSScreen.screens.first else { return }
        guard CGPreflightScreenCaptureAccess() else { if !bright { bright = true }; return }
        let r = CGRect(x: panel.frame.midX-24, y: primary.frame.maxY-panel.frame.midY-6, width:48, height:12)
        typealias Snapshot = @convention(c) (CGRect,UInt32,UInt32,UInt32)->Unmanaged<CGImage>?
        guard let symbol=dlsym(UnsafeMutableRawPointer(bitPattern:-2),"CGWindowListCreateImage") else{return}
        let capture=unsafeBitCast(symbol,to:Snapshot.self)
        guard let image = capture(r,CGWindowListOption.optionOnScreenBelowWindow.rawValue,
            CGWindowID(panel.windowNumber),CGWindowImageOption([.bestResolution,.boundsIgnoreFraming]).rawValue)?.takeRetainedValue(),
            let c = Self.sample(image, dominant:false) else { bright = true; return }
        let light = c.redComponent * 0.21 + c.greenComponent * 0.72 + c.blueComponent * 0.07 > 0.55
        if bright != light { bright = light }
        #endif
    }

    static func sample(_ image: CGImage, dominant: Bool) -> NSColor? {
        let side = dominant ? 30 : 1
        var bytes = [UInt8](repeating:0,count:side*side*4)
        let drawn = bytes.withUnsafeMutableBytes { p -> Bool in
            guard let context = CGContext(data:p.baseAddress,width:side,height:side,bitsPerComponent:8,
                bytesPerRow:side*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(image,in:CGRect(x:0,y:0,width:side,height:side))
            return true
        }
        guard drawn else { return nil }
        var totals = [Int:(count:Int,r:Int,g:Int,b:Int)]()
        for i in stride(from:0,to:bytes.count,by:4) where bytes[i+3] > 160 {
            let r=Int(bytes[i]), g=Int(bytes[i+1]), b=Int(bytes[i+2])
            let bin = (r/48)*36 + (g/48)*6 + b/48
            let old=totals[bin] ?? (0,0,0,0)
            totals[bin]=(old.0+1,old.1+r,old.2+g,old.3+b)
        }
        guard let v=totals.values.max(by:{$0.count<$1.count}) else {return nil}
        let n=CGFloat(v.count)*255
        return NSColor(srgbRed:CGFloat(v.r)/n,green:CGFloat(v.g)/n,blue:CGFloat(v.b)/n,alpha:1)
    }
}

// Use the public AppKit glass class when installed, keeping Monterey compatibility.
private struct MenuMaterial: NSViewRepresentable {
    let radius:CGFloat
    func makeNSView(context: Context) -> NSView {
        if #available(macOS 26.0, *), let type = NSClassFromString("NSGlassEffectView") as? NSView.Type {
            let view = type.init()
            view.appearance = NSAppearance(named: .darkAqua)
            if view.responds(to: NSSelectorFromString("setCornerRadius:")) {
                view.setValue(radius, forKey: "cornerRadius")
            }
            return view
        }
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named:.aqua)
        view.wantsLayer = true
        view.layer?.cornerRadius = radius
        view.layer?.masksToBounds = true
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
}

private struct MenuRim: Shape {
    let dock:Bool
    func path(in rect:CGRect)->Path {
        if !dock {return RoundedRectangle(cornerRadius:22,style:.continuous).path(in:rect)}
        let p=NotchContour(body:rect.insetBy(dx:NotchContour.shoulder,dy:0),cap:0).points
        var line=Path()
        line.move(to:p[0])
        for i in stride(from:1,through:13,by:4){
            line.addLine(to:p[i])
            line.addCurve(to:p[i+3],control1:p[i+1],control2:p[i+2])
        }
        return line
    }
}

struct MenuGlass: View {
    @ObservedObject var model: GlassModel
    @Environment(\.accessibilityReduceTransparency) private var reduce
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let radius:CGFloat=model.dock ? 0:22
        let shape = RoundedRectangle(cornerRadius:radius, style:.continuous)
        return ZStack {
            if model.isBlack {
                Color.black
            } else if reduce {
                Color(red:0.18,green:0.23,blue:0.32)
            } else {
                MenuMaterial(radius:radius).id(model.dock).opacity(model.intensity)
                Color(red:0.07,green:0.11,blue:0.19).opacity(model.bright ? 0.42 : 0.21)
                LinearGradient(colors:[Color(red:0.23,green:0.42,blue:0.58).opacity(0.23),
                    Color(red:0.48,green:0.36,blue:0.63).opacity(0.17)],startPoint:.topLeading,endPoint:.bottomTrailing)
                RadialGradient(colors:[model.tint.opacity(0.34),.clear],center:.leading,startRadius:0,endRadius:300)
                LinearGradient(colors:[.white.opacity(0.09),.clear,.white.opacity(0.035)],startPoint:.top,endPoint:.bottom)
                if let metal=model.mode.metal {
                    LinearGradient(colors:[metal.opacity(0.44),.black.opacity(0.39),.black.opacity(0.61),metal.opacity(0.18)],startPoint:.top,endPoint:.bottom)
                    MenuRim(dock:model.dock).stroke(AngularGradient(colors:[metal,.white,.clear,metal,.white,metal,.clear,.white,metal],center:.center),lineWidth:4)
                }
                MenuRim(dock:model.dock).stroke(LinearGradient(colors:[.white.opacity(model.edge),.white.opacity(model.edge * 0.12),
                    .white.opacity(model.edge * 0.5)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:2)
            }
        }
        .clipShape(shape)
        .animation(still ? nil : .spring(response:0.38,dampingFraction:0.84),value:model.bright)
        .allowsHitTesting(false)
    }
}

struct IslandOutline: Shape {
    let radius: CGFloat
    let dock: Bool
    let drop: Bool
    func path(in rect: CGRect) -> Path {
        var path=Path()
        let r=min(radius,rect.height/2), left:CGFloat=dock ? 0 : r, right:CGFloat=dock ? 0 : (drop ? 5 : r)
        let w=rect.width,h=rect.height
        path.move(to:CGPoint(x:left,y:0))
        path.addLine(to:CGPoint(x:w-right,y:0))
        path.addQuadCurve(to:CGPoint(x:w,y:right),control:CGPoint(x:w,y:0))
        path.addLine(to:CGPoint(x:w,y:h-r))
        path.addQuadCurve(to:CGPoint(x:w-r,y:h),control:CGPoint(x:w,y:h))
        path.addLine(to:CGPoint(x:r,y:h))
        path.addQuadCurve(to:CGPoint(x:0,y:h-r),control:CGPoint(x:0,y:h))
        path.addLine(to:CGPoint(x:0,y:left))
        path.addQuadCurve(to:CGPoint(x:left,y:0),control:.zero)
        path.closeSubpath()
        return path
    }
}

struct LiquidGlassView: View {
    @ObservedObject var model: GlassModel
    var body: some View {
        GeometryReader { geometry in
            let outline = IslandOutline(radius:model.radius,dock:model.dock,drop:model.drop)
            if model.menuOpen && !model.isBlack {
                MenuGlass(model:model).frame(width:geometry.size.width,height:geometry.size.height)
            } else if model.dock {
                Color.black
            } else {
                outline.fill(Color.black)
            }
        }.allowsHitTesting(false)
    }
}
