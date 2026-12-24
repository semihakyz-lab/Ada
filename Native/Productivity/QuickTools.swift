import SwiftUI
import IOKit.pwr_mgt

final class QuickTools: ObservableObject {
    @Published var awake = false
    @Published var result = ""
    @Published var scripts = UserDefaults.standard.stringArray(forKey:"userScripts") ?? []
    @Published var ambientSound=UserDefaults.standard.bool(forKey:"weather.audio") {
        didSet {UserDefaults.standard.set(ambientSound,forKey:"weather.audio");onChange()}
    }
    @Published var ambientVolume=UserDefaults.standard.object(forKey:"weather.volume") as? Double ?? 0.32 {
        didSet {UserDefaults.standard.set(ambientVolume,forKey:"weather.volume");onChange()}
    }
    @Published var desktopFX=UserDefaults.standard.bool(forKey:"desktopFX") {
        didSet {UserDefaults.standard.set(desktopFX,forKey:"desktopFX");onChange()}
    }
    @Published var fxMode=SkyMode(rawValue:UserDefaults.standard.string(forKey:"fxMode") ?? "") ?? .live {
        didSet {UserDefaults.standard.set(fxMode.rawValue,forKey:"fxMode");onChange()}
    }
    @Published var fxDensity=min(2,max(0,UserDefaults.standard.object(forKey:"fxDensity") as? Int ?? 1)) {
        didSet {UserDefaults.standard.set(fxDensity,forKey:"fxDensity");onChange()}
    }
    @Published var intensity=UserDefaults.standard.object(forKey:"skyAmount") as? Double ?? [0.2,0.5,0.8][min(2,max(0,UserDefaults.standard.object(forKey:"fxDensity") as? Int ?? 1))] {
        didSet {UserDefaults.standard.set(intensity,forKey:"skyAmount");onChange()}
    }
    @Published var direction=UserDefaults.standard.double(forKey:"skyDirection") {
        didSet {UserDefaults.standard.set(direction,forKey:"skyDirection");onChange()}
    }
    @Published var manualWind=UserDefaults.standard.bool(forKey:"skyManual") {
        didSet {UserDefaults.standard.set(manualWind,forKey:"skyManual");onChange()}
    }
    @Published var physics=UserDefaults.standard.object(forKey:"skyPhysics") as? Bool ?? true {
        didSet {UserDefaults.standard.set(physics,forKey:"skyPhysics");onChange()}
    }
    @Published var scraper=UserDefaults.standard.object(forKey:"skyScraper") as? Bool ?? true {
        didSet {UserDefaults.standard.set(scraper,forKey:"skyScraper");onChange()}
    }
    var desktopMode:SkyMode? {
        guard desktopFX else{return nil}
        if fxMode != .live {return fxMode}
        return weather.isEmpty ? nil:SkyMode.current(weatherCode,day:daylight,wind:wind)
    }
    private(set) var hours=[Int]()
    @Published var weather = ""
    private(set) var weatherCode = -1
    private(set) var daylight = true
    private(set) var windFrom:Double?
    private(set) var wind = 0
    private(set) var weatherTime = 0.0
    private var weatherCity = ""
    @Published var city = UserDefaults.standard.string(forKey:"approvedWeatherCity.v1") ?? ""
    var onChange: () -> Void = {}
    private let companion=AwakeCompanion()
    private var assertion = IOPMAssertionID(0)
    private var focusAssertion: IOPMAssertionID?
    private var stopTimer: Timer?
    var keepingAwake: Bool { awake || focusAssertion != nil }
    func focusLease(seconds: Double) {
        stopTimer?.invalidate()
        if let active=focusAssertion { IOPMAssertionRelease(active);focusAssertion=nil }
        if seconds > 0 {
            var token=IOPMAssertionID(0)
            if IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                    IOPMAssertionLevel(kIOPMAssertionLevelOn),L("Ada · Odak turu") as CFString,&token)==kIOReturnSuccess {
                focusAssertion=token
                stopTimer=Timer.scheduledTimer(withTimeInterval:min(seconds,86400),repeats:false){[weak self] _ in self?.focusLease(seconds:0)}
            }
        }
        onChange()
    }
    private var sampler: NSColorSampler?
    private var weatherTask: URLSessionDataTask?
    let cities = ["İstanbul":"41.01,28.98","Ankara":"39.93,32.86","İzmir":"38.42,27.14","Antalya":"36.88,30.70","Bursa":"40.19,29.06","Adana":"37.0,35.32","Berlin":"52.52,13.41","Londra":"51.51,-0.13"]

    func toggleAwake(){
        if awake { IOPMAssertionRelease(assertion);awake=false;companion.hide() }
        else {
            awake=IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),L("Ada · Uyanık tut") as CFString,&assertion)==kIOReturnSuccess
            if awake {companion.show()} else {result=L("Uyku engellenemedi.")}
        }
        onChange()
    }
    private var recent=[StudioTone]()
    private var lensPanel:LensPanel?
    func pick(_ format:String,forceLens:Bool=false) {
        guard lensPanel==nil,sampler==nil else{return}
        colorPanel?.orderOut(nil);colorPanel=nil
        if forceLens || UserDefaults.standard.bool(forKey:"pixelLens") {
            if !CGPreflightScreenCaptureAccess() && forceLens {
                _=ScreenAccess.shared.authorize()
            }
            if CGPreflightScreenCaptureAccess(),let screen=NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}),
               let id=screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
               let image=CGDisplayCreateImage(id.uint32Value) {
                UserDefaults.standard.set(true,forKey:"pixelLens")
                let window=LensPanel(contentRect:screen.frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
                let view=PixelLens(image,size:screen.frame.size)
                view.finish={ [weak self,weak view] color in
                    view?.finish=nil
                    self?.lensPanel?.orderOut(nil);self?.lensPanel=nil
                    if let color=color {self?.presentColor(color,copy:format)}
                }
                window.level = .screenSaver
                window.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.transient]
                window.acceptsMouseMovedEvents=true
                window.contentView=view;window.setFrame(screen.frame,display:true)
                lensPanel=window;window.makeKeyAndOrderFront(nil);window.makeFirstResponder(view)
                return
            }
        }
        guard sampler == nil else {return}
        sampler=NSColorSampler()
        sampler?.show { [weak self] selected in
            defer {self?.sampler=nil}
            guard let color=selected?.usingColorSpace(.sRGB) else {return}
            self?.presentColor(color,copy:format)
        }
    }
    private var colorPanel:NSPanel?
    func inspectHex(_ hex:String){
        guard hex.first=="#",hex.count==4 || hex.count==7 else{return}
        let digits=hex.dropFirst().map{hex.count==4 ? String(repeating:String($0),count:2):String($0)}.joined()
        guard let n=UInt32(digits,radix:16) else{return}
        presentColor(NSColor(srgbRed:CGFloat(n>>16)/255,green:CGFloat((n>>8)&255)/255,blue:CGFloat(n&255)/255,alpha:1),copy:nil)
    }
    private func presentColor(_ color:NSColor,copy:String?){
        let oldFrame=colorPanel?.frame
        colorPanel?.orderOut(nil)
        let formats=["HEX","RGB","HSL","CMYK","SwiftUI"]
        let codes=formats.map { format -> String in
            let c=[color.redComponent,color.greenComponent,color.blueComponent].map{min(255,max(0,Int(($0*255).rounded())))}
            let text:String
            switch format {
            case "CMYK": text=CMYK.string(red:Double(color.redComponent),green:Double(color.greenComponent),blue:Double(color.blueComponent))
            case "HSL":
                let rgb = c.map { Double($0)/255 }
                let hi=rgb.max()!,lo=rgb.min()!,d=hi-lo,l=(hi+lo)/2
                let sat = d == 0 ? 0 : d/(1-abs(2*l-1))
                var h=0.0
                if d>0 {
                    if hi==rgb[0] {h=(rgb[1]-rgb[2])/d}
                    else if hi==rgb[1] {h=2+(rgb[2]-rgb[0])/d}
                    else {h=4+(rgb[0]-rgb[1])/d}
                }
                text="hsl(\(Int((h*60+360).rounded())%360), \(Int((sat*100).rounded()))%, \(Int((l*100).rounded()))%)"
            case "RGB": text="rgb(\(c[0]), \(c[1]), \(c[2]))"
            case "SwiftUI": text=String(format:"Color(red: %.4f, green: %.4f, blue: %.4f)",locale:Locale(identifier:"en_US_POSIX"),Double(c[0])/255,Double(c[1])/255,Double(c[2])/255)
            default: text=String(format:"#%02X%02X%02X",c[0],c[1],c[2])
            }
            return text
        }
        let save:(String)->Void = { [weak self] text in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text,forType:.string)
            self?.result=text
        }
        let selected=copy.flatMap{formats.firstIndex(of:$0)}
        if let i=selected {save(codes[i])}
        let p=NSEvent.mouseLocation
        guard let screen=NSScreen.screens.first(where:{$0.frame.contains(p)}) else{return}
        let area=screen.visibleFrame.insetBy(dx:8,dy:8)
        let t=StudioTone(color)
        recent.removeAll{$0.hex==t.hex};recent.insert(t,at:0)
        recent=Array(recent.prefix(8))
        let x=min(area.maxX-330,max(area.minX,p.x-165))
        let y=min(area.maxY-420,max(area.minY,p.y-436))
        let rect=oldFrame ?? CGRect(x:x,y:y,width:330,height:420)
        let panel=NSPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isReleasedWhenClosed=false
        panel.backgroundColor = .clear
        panel.isOpaque=false
        panel.level = NSWindow.Level(rawValue:NSWindow.Level.popUpMenu.rawValue+2)
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.transient]
        let card=ColorReceipt(tone:t,formats:formats,codes:codes,recent:recent,chosen:selected,save:save,
            change:{ [weak self] in self?.presentColor($0.native,copy:nil) },
            pick:{ [weak self] in self?.pick(copy ?? "HEX") },
            lens:{ [weak self] in self?.pick(copy ?? "HEX",forceLens:true) },close:{ [weak self,weak panel] in
            panel?.orderOut(nil)
            if self?.colorPanel === panel {self?.colorPanel=nil}
        })
        panel.contentView=NSHostingView(rootView:card)
        panel.setFrame(rect,display:true)
        colorPanel=panel
        panel.orderFrontRegardless()
    }
#if !APP_STORE
    func addScript(){
        let chooser=NSOpenPanel()
        chooser.allowsMultipleSelection=false
        chooser.message=L("Kendi oluşturduğun .sh, .applescript veya .scpt dosyasını seç.")
        guard chooser.runModal() == .OK,let url=chooser.url else{return}
        guard ["sh","applescript","scpt"].contains(url.pathExtension.lowercased()) else {result=L("Dosya türü desteklenmiyor.");return}
        if !scripts.contains(url.path){scripts.append(url.path);saveScripts()}
    }
    func saveScripts(){UserDefaults.standard.set(scripts,forKey:"userScripts");onChange()}
    func run(_ path:String){
        guard scripts.contains(path),FileManager.default.fileExists(atPath:path) else {result=L("Dosya bulunamadı.");return}
        guard Consent.ask(L("Komut çalıştırılsın mı?"),path+"\nBu dosya kullanıcı hesabının yetkileriyle verilere ve ağa erişebilir.") else{return}
        let task=Process()
        task.executableURL=URL(fileURLWithPath:path.lowercased().hasSuffix(".sh") ? "/bin/sh":"/usr/bin/osascript")
        task.arguments=[path];task.standardInput=FileHandle.nullDevice
        task.terminationHandler={ [weak self] process in
            DispatchQueue.main.async {self?.result=process.terminationStatus==0 ? L("İşlem tamamlandı.") : L("Komut hata döndürdü.")}
        }
        do{try task.run();result=L("Çalışıyor…")}catch{result=error.localizedDescription}
    }
#endif
    func refreshWeather(){
        if city==weatherCity && !weather.isEmpty && (0..<1500).contains(Date().timeIntervalSince1970-weatherTime){return}
        weatherTask?.cancel()
        UserDefaults.standard.set(city,forKey:"approvedWeatherCity.v1")
        if city != weatherCity || Date().timeIntervalSince1970-weatherTime>3600 {
            weatherCity=city;hours=[];weather="";weatherCode = -1;weatherTime=0;onChange()
        }
        guard let coords=cities[city]?.split(separator:","),coords.count==2,
              let url=URL(string:"https://api.open-meteo.com/v1/forecast?latitude=\(coords[0])&longitude=\(coords[1])&current=temperature_2m,weather_code,is_day,wind_speed_10m,wind_direction_10m&hourly=temperature_2m&forecast_hours=5") else{return}
        let requested=city
        weatherTask=DirectHTTPS.session.dataTask(with:url){[weak self] data,response,_ in
            guard (response as? HTTPURLResponse)?.statusCode==200,let data=data,data.count<100000, let json=try? JSONSerialization.jsonObject(with:data) as? [String:Any],
                let current=json["current"] as? [String:Any],let value=current["temperature_2m"] as? Double else{return}
            guard let code=current["weather_code"] as? Int,(-100...80).contains(value) else{return}
            let windSpeed=current["wind_speed_10m"] as? Double ?? 0
            let day=current["is_day"] as? Int ?? 1
            DispatchQueue.main.async{
                guard let self=self,self.city==requested else{return}
                let hourly=json["hourly"] as? [String:Any]
                self.hours=Array(((hourly?["temperature_2m"] as? [Double]) ?? []).prefix(5)).filter{(-100...80).contains($0)}.map{Int($0.rounded())}
                self.weatherCode=code;self.daylight=day==1
                self.windFrom=current["wind_direction_10m"] as? Double
                self.wind=Int(min(500,max(0,windSpeed)).rounded())
                self.weatherTime=Date().timeIntervalSince1970
                self.weather="\(Int(value.rounded()))°";self.onChange()
            }
        }
        weatherTask?.resume()
    }
    deinit { if let active=focusAssertion {IOPMAssertionRelease(active)};if awake { IOPMAssertionRelease(assertion) } }
}

