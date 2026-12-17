import Foundation

/// Device-independent numeric conversion, with full black extraction.
/// These percentages are a screen estimate, not a printer ICC separation.
enum CMYK {
    static func string(red: Double, green: Double, blue: Double) -> String {
        let rgb = [red, green, blue].map { min(1, max(0, $0)) }
        let peak = rgb.max() ?? 0
        let channels = rgb.map { peak == 0 ? 0 : (peak - $0) / peak } + [1 - peak]
        let fields = channels.map { "\(Int(($0 * 100).rounded()))%" }
        return "cmyk(" + fields.joined(separator: ", ") + ")"
    }
}
