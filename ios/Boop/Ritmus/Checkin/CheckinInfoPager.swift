import SwiftUI
import BoopCore
import BoopDesign

/// The summary's info cards (mezo-r36n9.340 spec §5.4, §5.7) in the same peeking pager as the charts, dots under it:
/// *Amit most kiszámoltunk* · *Boop tanul rólad* · *Javaslat*. Only real figures; an empty card is not there.
enum CheckinInfoPager {

    private static let reasonWords: [String: String] = [
        "rested": "kipihentséget", "soreness": "izomlázat", "energy": "energiát", "body": "fizikai fáradtságot",
        "stress": "feszültséget", "mood": "hangulatot", "mental": "fejtisztaságot", "pain": "fájdalmat",
    ]

    /// „Reggel 3-as kipihentséget és 6-os izomlázat jeleztél: ma kevesebb sorozattal venném."
    static func lightenWhy(_ reasons: [ReadinessLite.Reason]) -> String {
        let parts = reasons.compactMap { r in reasonWords[r.item].map { "\(CheckinMood.numbered(r.value)) \($0)" } }
        guard !parts.isEmpty else { return "A mai válaszaid alapján könnyebbre venném a mai edzést." }
        let list = parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " és " + parts.last!
        return "Reggel \(list) jeleztél: ma könnyebbre venném az edzést."
    }
}
