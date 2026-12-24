import SwiftUI

// Stand-in so a panel test cannot change saved preferences or start weather.
final class QuickTools:ObservableObject {
    @Published var ambientSound=false
    @Published var ambientVolume=0.32
    @Published var desktopFX=true
    @Published var fxMode=SkyMode.snow
    @Published var physics=true
    @Published var scraper=true
    @Published var manualWind=false
    @Published var direction=0.0
    @Published var intensity=0.5
    var desktopMode:SkyMode? {fxMode}
}

@main enum WeatherPanelTests {
    @MainActor static func main(){
        _=NSApplication.shared
        guard let display=NSScreen.main else{fatalError("No display for AppKit test")}
        let controller=WeatherPanel(),tools=QuickTools()
        for i in 0..<4 {
            controller.open(tools,on:display,sweep:{})
            guard let p=controller.panel,let host=p.contentView as? NSHostingView<WeatherPanelView> else {fatalError("Missing panel")}
            assert(!p.styleMask.contains(.titled) && !p.isMovableByWindowBackground)
            switch i {
            case 0:host.rootView.dismiss()
            case 1:p.cancelOperation(nil)
            case 2:controller.open(tools,on:display,sweep:{})
            default:
                let key=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.command,timestamp:0,windowNumber:p.windowNumber,context:nil,characters:"w",charactersIgnoringModifiers:"w",isARepeat:false,keyCode:13)!
                assert(p.performKeyEquivalent(with:key))
            }
            assert(controller.panel==nil && !p.isVisible)
            assert(tools.desktopFX && tools.fxMode == .snow)
        }
        print("Close button action, cancel, same menu and Command-W passed")
    }
}
