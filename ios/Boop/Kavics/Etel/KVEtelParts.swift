import SwiftUI
import BoopCore
import BoopDesign

// Page-local parts of the Kavics Étel page (`mezo-r36n9.435`): the capture door, the pending-job row, the
// inlaid glucose line, small formatters. Kit candidates are marked.

/// Number text of the goals and macros: whole numbers with a thin space, one decimal under 10 (the old goal bar's rule).
enum KVEtelFmt {
    static func amount(_ v: Double) -> String {
        if v < 10, v != v.rounded() { return String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }
        return huInt(Int(v.rounded()))
    }
    static func kcal(_ n: Int) -> String { huInt(n) }
    static func signed(_ v: Double) -> String {
        let r = abs(v)
        let s = r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r).replacingOccurrences(of: ".", with: ",")
        return v > 0 ? "+\(s)" : (v < 0 ? "\u{2212}\(s)" : "0")
    }
}

// MARK: The six capture doors

/// One capture door: a tinted raised tile with the glyph in the hue's ink, one word. A kit candidate (`KVDoor`).
struct KVEtelDoor: View {
    let title: String
    let symbol: String
    let hint: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 22, weight: .light))
                    .foregroundStyle(KVHue.honey.ink).frame(height: 26)
                Text(title).font(KVType.callout).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
            .padding(.horizontal, 6)
            .kvRaised(radius: KV.rTile, lift: 0.7)
            .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}

// MARK: Pending capture jobs

/// A capture Atlas is still working on, finished and waiting for one look, failed, or kept on the phone.
/// Nothing here is a saved meal. Same states, titles, lines and actions as `KajaJobCards`.
struct KVEtelJobRow: View {
    let card: PendingDraft
    let online: Bool
    let onAction: (PendingCardAction) -> Void

    private var tone: KVHue {
        switch card.state { case .failed: .brick; case .ready: .honey; default: .sage }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundStyle(tone.ink)
                    .accessibilityHidden(true)
                Text(label).kvLabel(tone.ink)
                Spacer(minLength: 4)
                Text(card.capturedAt, format: .dateTime.hour().minute()).font(KVType.caption).foregroundStyle(KV.ink3)
            }
            Text(kajaJobTitle(card)).font(KVType.headline).foregroundStyle(KV.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(kajaJobLine(card, online: online)).font(KVType.callout).foregroundStyle(KV.ink2)
                .fixedSize(horizontal: false, vertical: true)
            switch card.state {
            case .waiting:
                if online { KVEtelProgress() }
            case .ready:
                actions(KVRoundButton(symbol: "arrow.right", label: "Megnézem", hint: "Megnyitja a kártyát jóváhagyásra.",
                                      primary: true) { onAction(.edit) },
                        KVRoundButton(symbol: "xmark", label: "Elvetem", hint: "Törli a kártyát és a fotót.") { onAction(.discard) })
            case .failed:
                actions(KVRoundButton(symbol: "arrow.clockwise", label: "Újra", hint: "Újrapróbálja az elemzést.",
                                      primary: true) { onAction(.retry) },
                        KVRoundButton(symbol: "xmark", label: "Elvetem", hint: "Törli a kártyát és a fotót.") { onAction(.discard) })
            case .photoWaiting:
                KVRoundButton(symbol: "icloud.and.arrow.up", label: "Fotó feltöltése", hint: "Feltölti a telefonon várakozó fotót.",
                              primary: true) { onAction(.retryPhoto) }
            }
        }
        .padding(KV.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rTile, tint: card.stateIsPlain ? KV.sand.opacity(0.4) : tone.tint)
        .accessibilityElement(children: .contain)
    }

    private func actions<A: View, B: View>(_ a: A, _ b: B) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { a; b }
            VStack(alignment: .leading, spacing: 8) { a; b }
        }
    }

    private var icon: String {
        switch card.state {
        case .waiting: online ? "sparkle" : "wifi.slash"
        case .ready: "checkmark.circle"
        case .failed: "exclamationmark.triangle"
        case .photoWaiting: "photo"
        }
    }

    private var label: String {
        switch card.state {
        case .waiting: online ? "Atlas elemzi" : "A telefonon van"
        case .ready: "Kész"
        case .failed: "Nem sikerült"
        case .photoWaiting: "A telefonon"
        }
    }
}

private extension PendingDraft {
    /// Waiting and photo-waiting rows are quiet paper; ready and failed carry their hue.
    var stateIsPlain: Bool {
        switch state { case .waiting, .photoWaiting: true; default: false }
    }
}

/// The three macros of a meal as one thin bar in the page's macro colours (protein clay, carbs honey, fat mist), each
/// segment as wide as its share of the meal's energy (4 / 4 / 9 kcal per gram). The grams live in the row's
/// VoiceOver label and in the meal's own page. A kit candidate (`KVMacroBar`).
struct KVEtelMacroBar: View {
    let p: Int, c: Int, f: Int

    var body: some View {
        let parts: [(Double, KVHue)] = [(Double(p) * 4, .clay), (Double(c) * 4, .honey), (Double(f) * 9, .mist)]
        let total = parts.reduce(0) { $0 + $1.0 }
        GeometryReader { geo in
            HStack(spacing: 2) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    if part.0 > 0 {
                        Capsule().fill(part.1.strong)
                            .frame(width: max(4, (geo.size.width - 4) * CGFloat(part.0 / max(total, 1))))
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// A calm inlaid line while Atlas works; a still segment under Reduce Motion.
struct KVEtelProgress: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -0.4

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                KVWellShape(radius: 3)
                Capsule().fill(KVHue.sage.strong)
                    .frame(width: geo.size.width * 0.35)
                    .offset(x: reduceMotion ? geo.size.width * 0.3 : geo.size.width * phase)
            }
            .clipShape(Capsule())
        }
        .frame(height: 6)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: false)) { phase = 1.0 }
        }
        .accessibilityLabel("Atlas elemzi az étkezést")
    }
}

// MARK: Glucose line

/// The estimated glucose day line, drawn in the look's colours: honey line, a soft area, the meals as dots on the
/// time axis (sage = gentle, honey = a softer hill, brick = a spike). The curve maths is BoopCore's
/// `glucoseDayCurve` (reused); gaps (an unknown band) break the line.
struct KVEtelGlucoseCurve: View {
    let meals: [KVMeal]
    var from: Double = 6
    var to: Double = 23
    let now: Double
    var onMeal: (UUID) -> Void = { _ in }

    private func hue(_ level: GlucoseLevel?) -> Color {
        switch level {
        case .low: KVHue.sage.strong
        case .mid: KVHue.honey.strong
        case .high: KVHue.brick.strong
        case nil: KV.ink3
        }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height - 26
            let end = max(from, min(now, to))
            let values = glucoseDayCurve(meals: meals.map { (at: $0.hour, band: $0.glucose) }, from: from, to: end, step: 0.05)
            let pts: [CGPoint?] = values.enumerated().map { i, v in
                v.map { CGPoint(x: (Double(i) * 0.05 / (to - from)) * w, y: h - CGFloat($0) / 1.1 * (h - 12) - 6) }
            }
            let runs: [[CGPoint]] = pts.reduce(into: [[]]) { acc, p in
                if let p { acc[acc.count - 1].append(p) } else if !(acc.last?.isEmpty ?? true) { acc.append([]) }
            }.filter { $0.count > 1 }
            ZStack(alignment: .topLeading) {
                Path { p in p.move(to: CGPoint(x: 0, y: h - 6)); p.addLine(to: CGPoint(x: w, y: h - 6)) }
                    .stroke(KV.hairline, style: StrokeStyle(lineWidth: 1.5, dash: [3, 5]))
                Path { p in
                    for run in runs {
                        guard let first = run.first, let last = run.last else { continue }
                        p.move(to: CGPoint(x: first.x, y: h - 6))
                        run.forEach { p.addLine(to: $0) }
                        p.addLine(to: CGPoint(x: last.x, y: h - 6)); p.closeSubpath()
                    }
                }
                .fill(KVHue.honey.soft.opacity(0.32))
                Path { p in
                    for run in runs {
                        guard let first = run.first else { continue }
                        p.move(to: first); run.dropFirst().forEach { p.addLine(to: $0) }
                    }
                }
                .stroke(KVHue.honey.strong, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                if now < to {
                    Rectangle().fill(KV.ink3.opacity(0.5)).frame(width: 1, height: h)
                        .position(x: ((min(now, to) - from) / (to - from)) * w, y: h / 2)
                }
                ForEach(meals) { m in
                    Button { onMeal(m.id) } label: {
                        Circle().fill(hue(m.glucose)).frame(width: 12, height: 12)
                            .overlay(Circle().strokeBorder(KV.surfaceHi, lineWidth: 2))
                            .frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .buttonStyle(.kvPress)
                    .accessibilityLabel("\(m.name), \(KVModel.time(m.hour)), vércukorhatás: \(m.glucose?.word ?? "nincs adat")")
                    .position(x: ((m.hour - from) / (to - from)) * w, y: h - 6)
                }
                ForEach([6, 10, 14, 18, 22], id: \.self) { hr in
                    Text("\(hr):00").font(KVType.caption).monospacedDigit().foregroundStyle(KV.ink3)
                        .position(x: min(max((Double(hr) - from) / (to - from) * w, 20), w - 20), y: h + 15)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Becsült vércukorhatás a nap során, étkezésenként")
    }
}

/// The three colour words under the glucose line.
struct KVEtelGlucoseLegend: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { dot(KVHue.sage.strong, "szépen simít"); dot(KVHue.honey.strong, "szelídebb domb"); dot(KVHue.brick.strong, "megdobja") }
            VStack(alignment: .leading, spacing: 6) { dot(KVHue.sage.strong, "szépen simít"); dot(KVHue.honey.strong, "szelídebb domb"); dot(KVHue.brick.strong, "megdobja") }
        }
        .accessibilityElement(children: .combine)
    }

    private func dot(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 6) { Circle().fill(c).frame(width: 8, height: 8); Text(t).font(KVType.caption).foregroundStyle(KV.ink2) }
    }
}

// MARK: Score mark

/// The small inlaid score mark of a meal row.
struct KVEtelScoreMark: View {
    let score: Int?
    var size: CGFloat = 44

    var body: some View {
        KVRing(value: score.map { Double($0) / 100 }, hue: .honey, size: size, line: 5) {
            Text(score.map(String.init) ?? "–").font(Font.kv(12.5, .semibold).monospacedDigit()).foregroundStyle(KV.ink)
        }
        .accessibilityHidden(true)
    }
}
