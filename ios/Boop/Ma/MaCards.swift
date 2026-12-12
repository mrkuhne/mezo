import SwiftUI
import BoopCore
import BoopDesign

/// A macro's share of its target as a thin glowing bar (the Kaja-célok bar, §12.6a).
struct MaMacroBar: View {
    let fraction: Double
    let hue: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track)
                Capsule().fill(hue).frame(width: max(5, g.size.width * min(max(fraction, 0), 1)))
                    .shadow(color: hue.opacity(0.6), radius: 4)
                    .opacity(fraction > 0 ? 1 : 0)
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

/// The day's Idővonal (spec §5.2 item 8) as Kaja timeline items (§12.4, `mezo-r36n9.288.24`): glass, the kind's tint,
/// the 3D icon, a meal's macro chips, the sleep's score — and no hour grid (owner decision).
struct MaTimeline: View {
    let entries: [TimelineEntry]
    /// The brief the entries came from: a meal's grams and the night's score are read from it.
    var brief: Brief?
    var body: some View {
        let form = MaLayout.form(.timeline)
        VStack(spacing: form == .card ? VK.gap : 8) {
            VKSectionTitle("Idővonal")
            switch form {
            case .card:
                VKGlassCard(padding: 12) { rows(.glass) }
            case .module:
                // one tile, no box inside the box: the moments are lines of it
                rows(.bare).maTile(.calm, lean: .bottom, padding: 14)
            case .open:
                // the day as one continuous line on the canvas, a station for every moment
                rows(.station).padding(.horizontal, 4)
            }
        }
    }

    @ViewBuilder private func rows(_ chrome: VKTimelineItem.Chrome) -> some View {
        if entries.isEmpty {
            Text("Ma még nem történt semmi.").font(.subheadline).foregroundStyle(VK.ink2).padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(spacing: chrome == .glass ? 8 : 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                    VKTimelineItem(time: e.time, title: e.title, detail: e.detail, hue: e.kind.color,
                                   symbol: e.kind.symbol, art: e.kind.art, planned: e.planned,
                                   macros: macros(e), score: score(e), chrome: chrome,
                                   first: i == 0, last: i == entries.count - 1)
                    if chrome == .bare, i < entries.count - 1 {
                        Rectangle().fill(VK.hairline).frame(height: 1).padding(.leading, 50)
                    }
                }
            }
        }
    }

    /// A meal's kcal and protein as the shared macro chips (§12.6: never „kcal · g fehérje" text).
    private func macros(_ e: TimelineEntry) -> [(VKMacro, Double)] {
        guard e.kind == .meal, let brief, let i = Int(e.id.dropFirst("meal-".count)), brief.day.meals.indices.contains(i)
        else { return [] }
        let m = brief.day.meals[i]
        return [(.kcal, Double(m.kcal)), (.protein, Double(m.proteinG))]
    }

    /// The night's Alvás score on the sleep item; the other items carry no score of their own.
    private func score(_ e: TimelineEntry) -> Int? {
        guard e.kind == .sleep else { return nil }
        return dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) }
    }
}

/// While the first brief loads: quiet placeholder cards (never made-up numbers).
struct MaPlaceholderCards: View {
    var body: some View {
        VStack(spacing: VK.gap) {
            // Boop's message, then the day's first two cards
            VKSkeleton("A nap betöltése folyamatban") {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 14) { VKBone(52, height: 52, radius: 26); VStack(alignment: .leading, spacing: 8) { VKBone(60, height: 11); VKBone(80, height: 11) } }
                    VKBone(190, height: 26)
                    VKBone(); VKBone(); VKBone(); VKBone(220)
                    VKBone(124, height: 40, radius: 20)
                }
                .vkShimmer().padding(.vertical, 22).frame(maxWidth: .infinity, alignment: .leading)
            }
            VKSkeleton("") {
                VStack(spacing: VK.gap) {
                    ForEach(0..<2, id: \.self) { _ in
                        VKSkeletonCard { HStack(spacing: 14) { VKBone(34, height: 34); VStack(alignment: .leading, spacing: 9) { VKBone(140); VKBone(200, height: 11) } } }
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}

extension TimelineEntry.Kind {
    var symbol: String {
        switch self {
        case .sleep: "moon.fill"
        case .checkin: "checkmark"
        case .meal: "fork.knife"
        case .workout: "dumbbell.fill"
        case .sport: "sportscourt.fill"
        case .bedtime: "bed.double.fill"
        }
    }
    /// The drawn 3D icon (`kaja-<art>`), when one exists; the gloss over `symbol` stands in until then.
    var art: String? {
        switch self {
        case .meal: "meal-main"
        case .workout: "edzes-dumbbell"
        case .sport: "edzes-run"
        case .checkin: "ikon-checkin"
        case .sleep: "ikon-sleep"
        case .bedtime: "ikon-bed"
        }
    }
    var color: Color {
        switch self {
        case .sleep, .bedtime: VK.alvas2
        case .checkin: VK.regen
        case .meal: VK.carbs
        case .workout, .sport: VK.terheles
        }
    }
}

extension VitalKind {
    /// The value's name in the owner's words.
    var name: String {
        switch self {
        case .restingHr: "Nyugalmi pulzus"
        case .hrv: "HRV"
        case .respRate: "Légzésszám"
        case .spo2: "Oxigén"
        case .wristTemp: "Csukló-hőmérséklet"
        case .steps: "Lépés"
        case .activeKcal: "Aktív energia"
        }
    }
    var unit: String {
        switch self {
        case .restingHr: "/perc"
        case .hrv: "ms"
        case .respRate: "/perc"
        case .spo2: "%"
        case .wristTemp: "°C"
        case .steps: "lépés"
        case .activeKcal: "kcal"
        }
    }
    func format(_ v: Double) -> String {
        switch self {
        case .wristTemp, .respRate: String(format: "%.1f", locale: Locale(identifier: "hu_HU"), v)
        case .steps, .activeKcal: maThousands(Int(v.rounded()))
        default: "\(Int(v.rounded()))"
        }
    }
}

/// „6 240", „2 400" — thousands with a space from four digits up (the spike's form).
func maThousands(_ n: Int) -> String {
    let digits = String(abs(n))
    var out = ""
    for (i, ch) in digits.enumerated() {
        if i > 0, (digits.count - i) % 3 == 0 { out.append("\u{00A0}") }
        out.append(ch)
    }
    return n < 0 ? "−" + out : out
}
