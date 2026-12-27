import SwiftUI
import BoopCore
import BoopDesign

/// The heart section of a block (Aznapi mozgás S3): the curve over the five zone floors, the zones from 5 to 1
/// (the longest bar full width) and the one-minute recovery. The chart is one VoiceOver element.
enum NapiMozgasHeartSection {

    static let zoneFloors: [Double] = [0.5, 0.6, 0.7, 0.8, 0.9]
    static let zoneNames = ["bemelegítés", "könnyű", "tempó", "kemény", "csúcs"]

    /// „Pulzus: átlag N, csúcs M, a legtöbb idő a 3-as zónában”.
    static func chartLabel(_ heart: MovementBlock.Heart) -> String {
        let bpm = heart.points.map(\.bpm)
        guard !bpm.isEmpty else { return "Pulzus" }
        let avg = Int((Double(bpm.reduce(0, +)) / Double(bpm.count)).rounded())
        var out = "Pulzus: átlag \(avg), csúcs \(bpm.max() ?? 0)"
        if let top = heart.zones.filter({ $0.seconds > 0 }).max(by: { $0.seconds < $1.seconds }) {
            out += ", a legtöbb idő a \(zoneOrdinal(top.zone)) zónában"
        }
        return out
    }

    /// „1-es”, „2-es”, „3-as”, „4-es”, „5-ös”.
    static func zoneOrdinal(_ zone: Int) -> String {
        "\(zone)-" + (zone == 3 ? "as" : zone == 5 ? "ös" : "es")
    }

}
