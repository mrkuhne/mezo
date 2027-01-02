import SwiftUI
import BoopCore
import BoopDesign

// What the Rutin wizard's steps share (mezo-r36n9.317, spec §5a): the page order, the reasons a step holds him back and
// the day's meals. The pages themselves are in `Porcelan/RutinVarazslo`.

typealias RTPage = RutinStep
extension RutinStep { var step: Int? { number } }
let rtFlow = RutinStep.flow

let rtDays = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
let rtDayNames = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]
func rtTime(_ minutes: Int) -> String { let m = ((minutes % 1440) + 1440) % 1440; return "\(m / 60):\(String(format: "%02d", m % 60))" }
func rtDec(_ v: Double, _ digits: Int = 1) -> String { String(format: "%.\(digits)f", v).replacingOccurrences(of: ".", with: ",") }

// MARK: - The wizard

extension RTModel {
    /// Why he cannot go on from this step yet; nil = free to continue.
    func blocked(on page: RTPage) -> String? {
        switch page {
        case .rolad where body != nil && !profileComplete: "Add meg a nemed, a születési dátumod és a magasságod — ezekből számolok."
        case .sport where sportOn && draft.sportSlots.isEmpty: "Adj hozzá egy sportot, vagy válaszd a Nem-et."
        case .het: warnings.first { !$0.mild }?.title
        case .jovahagy where client != nil && net == .offline: "Ehhez internet kell. Amint lesz net, jóváhagyhatod."
        default: nil
        }
    }
    /// What the numbers on this page are: nil when they are the server's.
    var netStatus: String? {
        guard client != nil else { return nil }
        switch net {
        case .offline: return "Nincs net: a számok most becslések. Amint lesz, pontosítom."
        case .failed: return "Nem értem el a szervert: a számok most becslések."
        case .loading: return "Számolok…"
        default: return nil
        }
    }
}

// MARK: - 9 Étkezések

struct RTMeal: Identifiable { let time: String, name: String, line: String, art: String, training: Bool; var id: String { name } }

extension RTModel {
    /// The day's meals from the chosen times: named by the clock, marked when they sit around the training.
    var mealPlan: [RTMeal] {
        let per = Int((protein / Double(max(meals, 1))).rounded())
        var seen: [String: Int] = [:]
        return mealTimes.sorted().map { t in
            let pre = session.contains { (start, _) in (start - 180...start - 60).contains(t) }
            let post = session.contains { (_, end) in (end...end + 120).contains(t) }
            var name = t < 570 ? "Reggeli" : t < 690 ? "Tízórai" : t < 870 ? "Ebéd" : t < 1050 ? "Uzsonna" : t < 1260 ? "Vacsora" : "Késő esti"
            if pre { name = "Edzés előtti" }
            seen[name, default: 0] += 1
            if let n = seen[name], n > 1 { name += " \(n)" }
            let art = pre || post ? "ikon-load" : t < 690 ? "ikon-morning" : t < 1050 ? "ikon-facts" : t < 1260 ? "ikon-evening" : "ikon-sleep"
            return RTMeal(time: rtTime(t), name: name, line: pre ? "edzés előtt" : post ? "edzés után" : "\(per) g fehérje",
                          art: art, training: pre || post)
        }
    }
    var mealVerdict: (String, Color, String) {
        let v = verdict
        return (v.label, v.level == .optimal ? VK.better : v.level == .acceptable ? VK.terheles2 : VK.worse, v.reason)
    }
}

// MARK: - 11 Célok és korlátok

/// Chips that wrap onto as many lines as they need.
struct RTFlow<V: View>: View {
    let items: [String]
    @ViewBuilder let chip: (Int) -> V
    var body: some View {
        RTWrap(spacing: 8) { ForEach(items.indices, id: \.self) { chip($0) } }
    }
}

struct RTWrap: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x + z.width > w, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += z.width + spacing; row = max(row, z.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x + z.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(z))
            x += z.width + spacing; row = max(row, z.height)
        }
    }
}

// MARK: - 17 Jóváhagyás

enum RTJovahagy {
    static func date(_ day: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMM d., EEEE"
        return f.string(from: day)
    }
}

