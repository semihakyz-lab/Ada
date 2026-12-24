import AppKit
import AVFAudio

/// A single session owned by IslandCoordinator. Local audio only.
final class WeatherAmbience {
    private var current: AVAudioPlayer?
    private var outgoing: AVAudioPlayer?
    private var selection: String?
    private var gain: Float = 0
    private var retirement: DispatchWorkItem?

    static func bed(_ mode: SkyMode) -> (String,Float)? {
        switch mode {
        case .live: return nil
        case .rain: return ("Rain",0.85)
        case .drizzle: return ("Rain",0.54)
        case .storm: return ("Rain",1)
        case .hail: return ("Rain",0.95)
        case .ice: return ("Rain",0.64)
        case .snow: return ("Snow",0.85)
        case .frost: return ("Snow",0.65)
        case .autumn: return ("Leaves",0.82)
        case .fog: return ("Wind",0.46)
        case .wind: return ("Wind",0.9)
        case .cloud: return ("Wind",0.66)
        case .partly: return ("Sun",0.62)
        case .sun: return ("Sun",0.85)
        case .night: return ("Night",0.8)
        }
    }

    func update(mode: SkyMode?, volume: Double, intensity: Double) {
        let bed = mode.flatMap(Self.bed)
        let target = Float(min(1,max(0,volume)) * (0.72 + 0.28 * intensity)) * (bed?.1 ?? 0)
        let name = target > 0 ? bed?.0 : nil
        if name == selection {
            if gain != target {current?.setVolume(target,fadeDuration:0.25);gain=target}
            return
        }
        retirement?.cancel()
        outgoing?.stop()
        outgoing=current
        current=nil
        selection=nil
        let fade:TimeInterval = name == nil ? 0.45 : 1.6
        if let previous=outgoing {
            previous.setVolume(0,fadeDuration:fade)
            let task=DispatchWorkItem { [weak self,weak previous] in
                guard let self, self.outgoing === previous else {return}
                previous?.stop()
                self.outgoing=nil
            }
            retirement=task
            DispatchQueue.main.asyncAfter(deadline:.now()+fade+0.1,execute:task)
        }
        guard let name,
              let url=Bundle.main.url(forResource:name,withExtension:"m4a",subdirectory:"Ambience"),
              let next=try? AVAudioPlayer(contentsOf:url) else {return}
        next.numberOfLoops = -1
        next.volume=0
        guard next.play() else {return}
        current=next;selection=name;gain=target
        next.setVolume(target,fadeDuration:fade)
    }
}
