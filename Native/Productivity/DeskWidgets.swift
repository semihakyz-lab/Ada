import SwiftUI

final class DeskWidgets {
    private var window:NSPanel?
    func update(screen:NSScreen?,clock:Bool,forecast:Bool,tools:QuickTools){
        guard let s=screen,clock || forecast else{window?.orderOut(nil);window=nil;return}
        let rect=s.visibleFrame
        let panel=window ?? NSPanel(contentRect:rect,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        panel.ignoresMouseEvents=true;panel.hidesOnDeactivate=false;panel.isOpaque=false
        panel.backgroundColor = .clear;panel.hasShadow=false
        panel.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopWindow))+1)
        panel.collectionBehavior=[.stationary,.canJoinAllSpaces,.ignoresCycle,.fullScreenNone]
        let display=DesktopFace(clock:clock,forecast:forecast,city:tools.city,reading:tools.weather,code:tools.weatherCode,day:tools.daylight,hours:tools.hours)
        if let host=panel.contentView as? NSHostingView<DesktopFace> {host.rootView=display}
        else {panel.contentView=NSHostingView(rootView:display)}
        panel.setFrame(rect,display:true);window=panel
        if !panel.isVisible {panel.orderFrontRegardless()}
    }
}
private struct DesktopFace:View {
    let clock,forecast:Bool
    let city,reading:String
    let code:Int
    let day:Bool
    let hours:[Int]
    var symbol:String {
        switch code {
        case 0:return day ? "sun.max.fill":"moon.stars.fill"
        case 1,2:return day ? "cloud.sun.fill":"cloud.moon.fill"
        case 3:return "cloud.fill"
        case 45,48:return "cloud.fog.fill"
        case 71...77,85,86:return "cloud.snow.fill"
        case 95...99:return "cloud.bolt.rain.fill"
        default:return "cloud.rain.fill"
        }
    }
    var body:some View {
        TimelineView(.periodic(from:Date(timeIntervalSince1970:floor(Date().timeIntervalSince1970/60)*60),by:60)){ timeline in
            let date=timeline.date
            ZStack(alignment:.topLeading){
                if clock {
                    VStack(spacing:-10){
                        Text(date,format:.dateTime.weekday(.wide).day().month(.wide)).font(.system(size:20,weight:.medium))
                        Text(date,style:.time).font(.system(size:136,weight:.ultraLight,design:.rounded)).monospacedDigit()
                    }.environment(\.locale,Locale(identifier:AdaLanguage.selected)).foregroundColor(.white.opacity(0.86))
                    .shadow(color:.black.opacity(0.25),radius:12,y:4).padding(.top,85).frame(maxWidth:.infinity)
                }
                if forecast {
                    VStack(alignment:.leading,spacing:10){
                        if reading.isEmpty {Text(L("Hava durumu")).bold();Text(L("Araçlar’dan bir şehir seçip hava durumuna izin ver."))}
                        else {
                            HStack{Text(city).bold();Spacer();Text(reading).font(.title.bold())}
                            HStack{Text(L(SkyMode.current(code,day:day,wind:0)?.rawValue ?? ""));Spacer();Image(systemName:symbol).symbolRenderingMode(.multicolor).font(.system(size:42))}
                            HStack{
                                ForEach(hours.indices,id:\.self){i in
                                    VStack{Text(i==0 ? L("Şimdi"):"+\(i) "+L("sa")).font(.caption);Text("\(hours[i])°").bold()}.frame(maxWidth:.infinity)
                                }
                            }
                        }
                    }.padding(18).frame(width:235).background(.thinMaterial,in:RoundedRectangle(cornerRadius:25)).padding(34)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }
    }
}
