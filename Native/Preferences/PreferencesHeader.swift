import SwiftUI
import AppKit

// Keep AppKit's own button artwork and hover behaviour, but put the controls
// inside the same rounded surface as the rest of the preferences.
private struct WindowControls: NSViewRepresentable {
    final class Buttons: NSView {
        override init(frame: NSRect) {
            super.init(frame:frame)
            let style:NSWindow.StyleMask = [.titled,.closable,.miniaturizable]
            for (index,kind) in [NSWindow.ButtonType.closeButton,.miniaturizeButton].enumerated() {
                guard let button=NSWindow.standardWindowButton(kind,for:style) else {continue}
                button.setFrameOrigin(NSPoint(x:CGFloat(index)*21,y:round((frame.height-button.frame.height)/2)))
                button.target=self
                button.action=index==0 ? #selector(closePanel) : #selector(minimizePanel)
                button.toolTip=index==0 ? L("Tercihleri kapat") : L("Simge durumuna küçült")
                addSubview(button)
            }
        }
        required init?(coder:NSCoder){nil}
        @objc private func closePanel(){window?.close()}
        @objc private func minimizePanel(){window?.miniaturize(nil)}
    }
    func makeNSView(context:Context)->Buttons {Buttons(frame:NSRect(x:0,y:0,width:38,height:24))}
    func updateNSView(_ view:Buttons,context:Context){}
}

private struct DragRegion: NSViewRepresentable {
    final class Area:NSView {
        override func mouseDown(with event:NSEvent){window?.performDrag(with:event)}
    }
    func makeNSView(context:Context)->Area {Area()}
    func updateNSView(_ view:Area,context:Context){}
}

struct PreferencesHeader: View {
    let toggle:()->Void
    @State private var hovering=false
    var body:some View {
        ZStack {
            DragRegion()
            HStack(spacing:7) {
                Capsule().fill(Color.mint).frame(width:19,height:11)
                Text("Ada").font(.system(size:16,weight:.bold,design:.rounded))
                Text(L("Tercihler")).foregroundColor(.secondary).font(.system(size:14,weight:.medium))
            }.allowsHitTesting(false)
            HStack {
                WindowControls().frame(width:38,height:24)
                Spacer()
                Button(action:toggle) {
                    Label(L("Gizle / göster"),systemImage:"eye")
                        .font(.system(size:11,weight:.medium))
                        .padding(.horizontal,11).frame(height:28)
                        .background(Capsule().fill(Color.white.opacity(hovering ? 0.18 : 0.09)))
                }.buttonStyle(.plain).onHover { hovering=$0 }
                 .help(L("Ada’yı gizle veya göster"))
            }
        }.frame(height:32)
    }
}
