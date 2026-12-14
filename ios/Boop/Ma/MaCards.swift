import SwiftUI
import BoopCore
import BoopDesign

/// A macro's share of its target as a thin bar with a bead (the Kaja-célok bar, §12.6a).
struct MaMacroBar: View {
    let fraction: Double
    let hue: Color
    var body: some View { RZMeter(value: fraction, hue: hue, height: 5) }
}

/// The day's Idővonal as capsule rows hung on a thin copper thread: the time in serif on the left, a bead on the
/// thread, then the item (its glyph on a cocoa coin, a meal's macro chips, the sleep's score) — no hour grid.
struct MaTimeline: View {
    let entries: [TimelineEntry]
    /// The brief the entries came from: a meal's grams and the night's score are read from it.
    var brief: Brief?
    @Environment(\.dynamicTypeSize) private var typeSize

    private let timeWidth: CGFloat = 46
    private let nodeWidth: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead("Idővonal")
            if entries.isEmpty {
                Text("Ma még nem történt semmi.").font(.subheadline).foregroundStyle(RZ.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading).rzPane(padding: 16, lift: .flat)
            } else {
                VStack(spacing: 10) {
                    ForEach(entries) { e in row(e) }
                }
                .background(alignment: .topLeading) {
                    // the thread
                    if !typeSize.isAccessibilitySize {
                        Rectangle().fill(LinearGradient(colors: [RZ.copper.opacity(0.1), RZ.copper.opacity(0.55), RZ.copper.opacity(0.1)],
                                                        startPoint: .top, endPoint: .bottom))
                            .frame(width: 1.2).padding(.leading, timeWidth + 8 + nodeWidth / 2 - 0.6).padding(.vertical, 24)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }

    @ViewBuilder private func row(_ e: TimelineEntry) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        let macros = macros(e), score = score(e)
        layout {
            Text(e.time).font(RZType.number(15, relativeTo: .subheadline)).monospacedDigit()
                .foregroundStyle(e.planned ? RZ.ink3 : RZ.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: typeSize.isAccessibilitySize ? nil : timeWidth, alignment: .leading)
            if !typeSize.isAccessibilitySize {
                Circle().fill(e.planned ? AnyShapeStyle(RZ.well) : AnyShapeStyle(RZ.metal)).frame(width: 9, height: 9)
                    .overlay(Circle().strokeBorder(e.planned ? RZ.copper.opacity(0.5) : RZ.glassRim, lineWidth: 0.8))
                    .frame(width: nodeWidth).accessibilityHidden(true)
            }
            item(e, macros: macros, score: score)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility(e, macros: macros, score: score))
    }

    private func item(_ e: TimelineEntry, macros: [(VKMacro, Double)], score: Int?) -> some View {
        HStack(spacing: 10) {
            RZMedal(RZMedal.line(e.kind.symbol), size: 40, style: .cocoa).opacity(e.planned ? 0.65 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title).font(RZType.rowTitle).foregroundStyle(e.planned ? RZ.ink2 : RZ.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
                if !macros.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 7) { chips(macros) }
                        VStack(alignment: .leading, spacing: 2) { chips(macros) }
                    }
                } else if let detail = shownDetail(e) {
                    Text(detail).font(.caption2.weight(.medium)).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            if let score { VKMiniScore(score: score, hue: e.kind.color) }
        }
        .padding(.leading, 8).padding(.trailing, 14).padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background {
            Capsule().fill(LinearGradient(colors: [RZ.glassTop, RZ.glassLow], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Capsule().strokeBorder(e.planned ? AnyShapeStyle(RZ.hairline) : AnyShapeStyle(RZ.glassRim.opacity(0.8)),
                                                style: StrokeStyle(lineWidth: e.planned ? 0.8 : 1.2, dash: e.planned ? [4, 3] : [])))
                .shadow(color: RZ.glassShadow.opacity(e.planned ? 0 : 0.7), radius: 8, x: 0, y: 4)
                .opacity(e.planned ? 0.75 : 1)
        }
    }

    @ViewBuilder private func chips(_ macros: [(VKMacro, Double)]) -> some View {
        ForEach(macros.indices, id: \.self) { i in
            VKMacroChip(macro: macros[i].0, amount: macros[i].1, iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
        }
    }

    /// What the row's own look already says is not written again: the dashed capsule is „még hátravan” / „ma este
    /// ekkorra ágyban”, the solid one is „kész” / „megvolt” (VoiceOver keeps the whole detail).
    private func shownDetail(_ e: TimelineEntry) -> String? {
        let said: Set<String> = ["Még hátravan", "Ma este ekkorra ágyban", "megvolt", "Kész"]
        let kept = e.detail.components(separatedBy: " · ").filter { !said.contains($0) }.joined(separator: " · ")
        return kept.isEmpty ? nil : kept
    }

    private func accessibility(_ e: TimelineEntry, macros: [(VKMacro, Double)], score: Int?) -> String {
        var parts = [e.time, e.title]
        if !macros.isEmpty {
            parts.append(macros.map { "\($0.0.word) \(Int($0.1.rounded())) \($0.0.spokenUnit)" }.joined(separator: ", "))
        } else if !e.detail.isEmpty { parts.append(e.detail) }
        if e.planned { parts.append("tervezett") }
        if let score { parts.append("pontszám \(score)") }
        return parts.joined(separator: ", ")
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
