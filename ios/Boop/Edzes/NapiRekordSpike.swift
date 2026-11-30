#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.235, spec 2026-11-30-boop-napi-rekord-design.md §5.8). Do not merge to main.
// Invented numbers only. `-napiRekord nap|elso|kozos|offline|regi` picks the Rekordok sheet's state;
// `-napiVerdict nap|ossz` picks the rest card's gold text; `-napiZaras YES` fills the closing screen's record rows.

struct NapiBest { let kg: Double, reps: Int, date: String
    var text: String { "\(nkKg(kg)) × \(reps)" } }

struct NapiDay: Identifiable { let name: String, best: NapiBest?, isThis: Bool
    var id: String { name } }

enum NapiDemo {
    static var state: String? { UserDefaults.standard.string(forKey: "napiRekord") }
    static var verdict: String? { UserDefaults.standard.string(forKey: "napiVerdict") }
    static var zaras: Bool { UserDefaults.standard.bool(forKey: "napiZaras") }

    static let monday = NapiBest(kg: 82.5, reps: 8, date: "nov. 23.")
    static let thursday = NapiBest(kg: 75, reps: 9, date: "nov. 26.")
    static let allTime = NapiBest(kg: 87.5, reps: 6, date: "szept. 14.")

    /// The closing screen: one day record, one all-time record.
    static let closing: [(name: String, value: String, before: String?, label: String)] = [
        ("Barbell Row", "85 kg × 8", "82,5 kg × 8", "Hétfői rekord"),
        ("Weighted Pull-Up", "12,5 kg × 8", "10 kg × 8", "Összesített csúcs"),
    ]
}

/// `-napiY 300`: the player / closing screen opens scrolled, for the large-text pictures.
struct NapiScroll: ViewModifier {
    @State private var position = ScrollPosition()
    func body(content: Content) -> some View {
        let y = UserDefaults.standard.double(forKey: "napiY")
        if y > 0 {
            content.scrollPosition($position)
                .task { try? await Task.sleep(for: .seconds(4)); position.scrollTo(y: y) }
        } else { content }
    }
}

struct NapiRekordSheet: View {
    let name: String, hue: Hue, state: String
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        NKSheetFrame(hue: hue, eyebrow: name, title: "Rekordok") {
            VStack(spacing: 30) {
                switch state {
                case "elso":
                    firstTimeHero
                    allTimeRow
                    days([NapiDay(name: "Hétfő", best: nil, isThis: true),
                          NapiDay(name: "Csütörtök", best: NapiDemo.thursday, isThis: false)])
                    totals
                case "kozos":
                    hero("Összesített csúcs", NapiDemo.allTime)
                    totals
                case "offline":
                    hero("Hétfői rekord", NapiDemo.monday)
                    allTimeRow
                    days(week)
                    totalsFailed
                case "regi":
                    oldSheet
                default:
                    hero("Hétfői rekord", NapiDemo.monday)
                    allTimeRow
                    days(week)
                    totals
                }
            }
            .padding(.top, 8)
        }
    }

    private var week: [NapiDay] {
        [NapiDay(name: "Hétfő", best: NapiDemo.monday, isThis: true),
         NapiDay(name: "Csütörtök", best: NapiDemo.thursday, isThis: false),
         NapiDay(name: "Szombat", best: nil, isThis: false)]
    }

    // MARK: 1 · hero

    private func hero(_ label: String, _ best: NapiBest) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                NKGlyph("medal-sun", NK.gold, size: 22)
                Text(label).nkFont(19, design: .serif).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(nkKg(best.kg)).nkFont(44, .medium)
                    Text("× \(best.reps)").nkFont(30, .medium).opacity(0.85)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(nkKg(best.kg)).nkFont(44, .medium)
                    Text("× \(best.reps)").nkFont(30, .medium).opacity(0.85)
                }
            }
            .foregroundStyle(NK.gold)
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            Text(best.date).nkFont(12, design: .monospaced).foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard(.hero, hue: hue)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(nkKg(best.kg)), \(best.reps) ismétlés, \(best.date)")
    }

    private var firstTimeHero: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                StillOrb(palette: hue.orb, size: 24, level: 0.35)
                Text("Hétfői rekord").nkFont(19, design: .serif).foregroundStyle(.white)
            }
            Text("Ezen a napon ez az első alkalmad. A mai edzésed lesz az alap.")
                .nkFont(16).foregroundStyle(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard(.hero, hue: hue)
        .accessibilityElement(children: .combine)
    }

    // MARK: 2 · all-time, clearly second

    private var allTimeRow: some View {
        let best = NapiDemo.allTime
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text("Összesített csúcs").nkFont(14).foregroundStyle(.white.opacity(0.75))
                Text(best.date).nkFont(11, design: .monospaced).foregroundStyle(.white.opacity(0.45))
            }
            if !type.isAccessibilitySize { Spacer(minLength: 8) }
            Text(best.text).nkFont(19, .medium).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .workoutCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: 3 · the block's days on one weight scale

    private func days(_ rows: [NapiDay]) -> some View {
        let kgs = rows.compactMap { $0.best?.kg }
        // A shared scale with 5 kg of air on each side: dots compare positions, so it need not start at 0.
        let low = (kgs.min() ?? 0) - 5, high = (kgs.max() ?? 1) + 5
        return VStack(alignment: .leading, spacing: 14) {
            heading("A HÉT NAPJAI")
            ForEach(rows) { row in
                dayRow(row, at: row.best.map { ($0.kg - low) / (high - low) })
            }
            // The scale's ends: the dots are positions on it, never bar lengths.
            if !type.isAccessibilitySize {
                HStack {
                    Text(nkKg(low)); Spacer(); Text(nkKg(high))
                }
                .nkFont(10, design: .monospaced).foregroundStyle(.white.opacity(0.4))
                .padding(.top, -8)
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard()
    }

    private func dayRow(_ row: NapiDay, at x: Double?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            let layout = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            layout {
                Text(row.name).nkFont(15, row.isThis ? .semibold : .regular)
                    .foregroundStyle(.white.opacity(row.isThis ? 1 : 0.7))
                if row.isThis {
                    Text("ez a nap").nkFont(10, .semibold, design: .monospaced).foregroundStyle(NK.ground)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(hue.glow))
                }
                if !type.isAccessibilitySize { Spacer(minLength: 8) }
                Text(row.best?.text ?? "még nincs")
                    .nkFont(15, row.isThis && row.best != nil ? .medium : .regular)
                    .foregroundStyle(row.best == nil ? .white.opacity(0.45) : .white.opacity(row.isThis ? 1 : 0.75))
            }
            if !type.isAccessibilitySize { track(x, lit: row.isThis) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.name)\(row.isThis ? ", ez a nap" : ""), \(row.best?.text ?? "még nincs")")
    }

    private func track(_ x: Double?, lit: Bool) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                if let x {
                    Capsule().fill(.white.opacity(0.1)).frame(height: 4)
                    StillOrb(palette: hue.orb, size: lit ? 20 : 15, level: lit ? 0.8 : 0.35)
                        .opacity(lit ? 1 : 0.6)
                        .offset(x: g.size.width * x - (lit ? 10 : 7.5))
                } else {
                    Line().stroke(.white.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, dash: [3, 5]))
                        .frame(height: 2)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 20)
    }

    private struct Line: Shape {
        func path(in r: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) }
        }
    }

    // MARK: 4 · the all-time rows

    private var totals: some View {
        VStack(alignment: .leading, spacing: 6) {
            heading("ÖSSZESEN")
            row("Becsült egyismétléses maximum", "105 kg", "szept. 14.")
            row("A legtöbb egy edzésen", "2640 kg", "okt. 19.")
            row("Eddig összesen", "24 alkalom · 78 szett", nil, last: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard()
    }

    private var totalsFailed: some View {
        VStack(alignment: .leading, spacing: 8) {
            heading("ÖSSZESEN")
            NKNoFreshData("Ezek most nem töltődtek be.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard()
    }

    /// No baseline in the saved plan: today's sheet, unchanged.
    private var oldSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            row("A legnehezebb szett", "\(NapiDemo.allTime.text) ismétlés", NapiDemo.allTime.date, gold: true)
            row("Becsült egyismétléses maximum", "105 kg", "szept. 14.")
            row("A legtöbb egy edzésen", "2640 kg", "okt. 19.")
            row("Eddig összesen", "24 alkalom · 78 szett", nil)
        }
        .workoutCard(h: 10, v: 4)
    }

    private func heading(_ text: String) -> some View {
        HStack(spacing: 8) {
            Capsule().fill(hue.glow).frame(width: 3, height: 13)
            Text(text).nkFont(10, .medium, design: .monospaced).tracking(1.6).foregroundStyle(.white.opacity(0.6))
        }
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ label: String, _ value: String, _ date: String?, gold: Bool = false, last: Bool = false) -> some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).nkFont(13).foregroundStyle(.white.opacity(0.65))
                if let date { Text(date).nkFont(10, design: .monospaced).foregroundStyle(.white.opacity(0.4)) }
            }
            if !type.isAccessibilitySize { Spacer(minLength: 8) }
            Text(value).nkFont(17, .medium).foregroundStyle(gold ? NK.gold : .white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(.white.opacity(0.07)).frame(height: 0.5) } }
        .accessibilityElement(children: .combine)
    }
}
#endif
