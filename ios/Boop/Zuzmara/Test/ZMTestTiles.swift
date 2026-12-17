import SwiftUI
import BoopCore
import BoopDesign

// The Test blocks of Atlas · Zúzmara (mezo-r36n9.439). Each keeps every control and line of the card it replaces
// (`TestSceneCarousel`'s three scenes, the Egészségfigyelő card, `TDNudgeCard`, `TestGroupCarousel`).

// MARK: - shared bits

/// A status in the frost board: the words in ink, the meaning only as the small dot (canon §3: semantic colour as
/// dots). Good = filled sea-green, off = filled thaw, a plain "longer" = filled ink, learning / none / stale = a ring.
struct ZMTestStatusLine: View {
    let status: TestStatus
    @Environment(\.zmOnSlate) private var onSlate

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            dot.frame(width: 7, height: 7).alignmentGuide(.firstTextBaseline) { d in d[.bottom] - 1 }
            Text(status.text).font(.footnote.weight(.medium)).zmInk(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var dot: some View {
        if status.color == VK.better { Circle().fill(ZM.good) }
        else if status.color == VK.worse { Circle().fill(ZM.watch) }
        else if status.color == VK.ink2 { Circle().fill(ZM.ink(.secondary, onSlate: onSlate)) }
        else { Circle().strokeBorder(ZM.ink(.tertiary, onSlate: onSlate), lineWidth: 1.2) }
    }
}

/// A thin diagonal arrow on the kit's 24-point grid (up-right or down-right): a trend's direction.
struct ZMTestArrow: View {
    let up: Bool
    var size: CGFloat = 12
    var body: some View {
        Path { p in
            let s = size / 24
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: (up ? y : 24 - y) * s) }
            p.move(to: pt(5, 19)); p.addLine(to: pt(19, 5))
            p.move(to: pt(9, 5)); p.addLine(to: pt(19, 5)); p.addLine(to: pt(19, 15))
        }
        .stroke(style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The verdict as a bare dot (the same meaning as `ZMTestStatusLine`'s): good, off, plain, or a ring-less quiet grey.
func zmTestStatusDot(_ status: TestStatus) -> Color {
    if status.color == VK.better { return ZM.good }
    if status.color == VK.worse { return ZM.watch }
    if status.color == VK.ink2 { return ZM.ink2 }
    return ZM.ink3
}

/// A weight pace's verdict colour as a dot (better / worse against the season's course, else neutral).
func zmTestPaceDot(_ c: Color) -> Color {
    c == VK.better ? ZM.good : (c == VK.worse ? ZM.watch : ZM.ink3)
}

/// The action of a scene tile: a full-width kit capsule that may wrap to two lines (`ZMButton` stays on one, and
/// „Kitöltöm lépésről lépésre" does not fit half a board). Same three kinds and colours as `ZMButton`.
struct ZMTestActionButton: View {
    let title: String
    var glyph: ZMGlyph? = nil
    var kind: ZMButton.Kind = .primary
    let hint: String
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        Button(action: action) {
            HStack(spacing: 7) {
                if let glyph { ZMGlyphView(glyph, size: 14, weight: 1.9) }
                Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(fg)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                switch kind {
                case .primary: shape.fill(ZM.glacier)
                case .quiet: shape.fill(ZM.milk.opacity(0.6)).overlay(shape.strokeBorder(ZM.frost, lineWidth: 1))
                case .onSlate: shape.fill(ZM.onSlate)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityHint(hint)
    }

    private var fg: Color {
        switch kind { case .primary: ZM.onSlate; case .quiet: ZM.ink; case .onSlate: ZM.slateA }
    }
}

/// The top line of a scene tile: its glyph, the micro label, an optional chip, the chevron that says "opens".
private struct ZMTestTileHead: View {
    let glyph: ZMGlyph
    /// nil: the glyph and the numeral say what the tile is (Alvás, Súly) — the name stays in the tile's VoiceOver label.
    let label: String?
    var chip: String? = nil
    /// The verdict against your usual as a dot (the words are for VoiceOver).
    var dot: Color? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            ZMGlyphView(glyph, size: 16).zmInk(.accent)
            // the kit label's style, allowed a second line (half a board is narrow for „Testadatok és célok")
            if let label {
                Text(label.uppercased(with: Locale(identifier: "hu_HU")))
                    .font(.zmLabel).tracking(1.4).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .zmInk(.tertiary).padding(.top, 2)
            }
            Spacer(minLength: 4)
            if let dot { Circle().fill(dot).frame(width: 8, height: 8).padding(.top, 5) }
            if let chip { ZMChip(chip) }
        }
    }
}

// MARK: - Súly

/// A compact pair tile's top line: the glyph, and in the corner the tile's own round action (when it has one).
private struct ZMTestPairHead<Action: View>: View {
    let glyph: ZMGlyph
    @ViewBuilder let action: Action
    var body: some View {
        HStack(alignment: .center, spacing: 7) {
            ZMGlyphView(glyph, size: 16).zmInk(.accent)
            Spacer(minLength: 4)
            action
        }
        .frame(minHeight: 30)
    }
}

/// The trend's arrow beside a number: its colour says better / worse (green / thaw), a short dash = flat.
private struct ZMTestTrendMark: View {
    let up: Bool?
    let tint: Color
    var body: some View {
        if let up { ZMTestArrow(up: up, size: 17).foregroundStyle(tint) }
        else { Capsule().fill(tint).frame(width: 13, height: 3) }
    }
}

/// The weight trend: the number with its arrow (better / worse against the season's course), the trend's 30-day line
/// with a soft area and the end dot, the way to the goal as a thin bar — the tile opens the Súly room, „+" logs.
struct ZMTestWeightTile: View {
    let weight: TestState.Weight
    let loading: Bool
    /// The Súly read failed with nothing to show: the board's error tile says so, the tile stays quiet.
    let failed: Bool
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        ZMTile(.milk, padding: 14) {
            ZStack(alignment: .topTrailing) {
                Button(action: onOpen) { content.contentShape(.rect) }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .accessibilityHint("Megnyitja a Súly részleteit")
                    .accessibilityAddTraits(.isButton)
                ZMRoundButton(.plus, label: "Mérés", hint: "Megnyitja a súly rögzítését", kind: .prominent, action: onLog)
                    .offset(x: 7, y: -7)
            }
        }
    }

    private var content: some View {
        let w = weight
        return VStack(alignment: .leading, spacing: 8) {
            ZMTestPairHead(glyph: .weight) { EmptyView() }
            if loading {
                VStack(alignment: .leading, spacing: 8) { ZMBone(96, height: 32); ZMBone(height: 30) }.zmShimmer()
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    ZMNumeral(w.kg ?? "–", unit: w.kg == nil ? nil : "kg", size: 36)
                    if w.pace != nil { ZMTestTrendMark(up: w.paceUp, tint: zmTestPaceDot(w.paceColor)) }
                }
                if w.series.count > 1 {
                    ZMAreaSpark(w.series.map { Optional($0) }).frame(height: 36)
                }
                // the way to the goal: green toward it, thaw away from it
                if let f = w.goalFraction {
                    ZMMeter(f, tint: w.goalToward == false ? ZM.watch : ZM.good).padding(.top, 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var label: String {
        let w = weight
        var parts = ["Súly"]
        if let g = w.goal { parts.append(g) }
        if loading { parts.append("töltöm") } else { parts.append(w.kg.map { "trend \($0) kilogramm" } ?? "nincs adat") }
        if let p = w.pace { parts.append("trend \(p)") }
        if let when = w.latestWhen, let kg = w.latestKg { parts.append("\(when): \(kg) kilogramm" + (w.latestDelta.map { ", \($0)" } ?? "")) }
        if let t = w.toGoal { parts.append(t) }
        if let n = w.note, !failed { parts.append(n) }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Testadatok és célok

/// The daily base with the goal's direction as an arrow and the learned base's twelve weeks as a soft line — the tile
/// opens the Testadatok page; when data is missing a round pencil starts the guided setup (as `TestSceneCarousel`).
struct ZMTestBodyTile: View {
    let store: TestadatokStore?
    /// Review switch `-holdLoading YES`: the first-load look.
    let hold: Bool
    let onOpen: () -> Void
    let onWizard: () -> Void

    var body: some View {
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = !hold && (store?.profile != nil || store?.energy != nil)
        let loading = hold || (store?.loading ?? false)
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        ZMTile(.tinted, padding: 14) {
            ZStack(alignment: .topTrailing) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 8) {
                        ZMTestPairHead(glyph: .target) { EmptyView() }
                        if hasData {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                ZMNumeral(m.base, unit: "kcal", size: 34)
                                // the goal's direction (down = losing, up = building, a dash = keeping), not a verdict
                                if let goal {
                                    ZMTestTrendMark(up: goal.trajectory == .maintain ? nil : goal.trajectory == .bulk, tint: ZM.glacier)
                                }
                            }
                        } else if loading {
                            VStack(alignment: .leading, spacing: 8) { ZMBone(110, height: 32); ZMBone(height: 30) }.zmShimmer()
                        } else {
                            ZMNumeral("–", unit: "kcal", size: 34).opacity(0.55)
                        }
                        if !hold, series.count > 1 { ZMAreaSpark(series.map { Optional($0) }).frame(height: 36) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label(hasData: hasData, loading: loading, m: m, goal: goal))
                .accessibilityHint("Megnyitja a testadatokat és a célokat")
                .accessibilityAddTraits(.isButton)
                if m.wizard {
                    ZMRoundButton(.pen, label: m.primaryLabel, hint: "Elindítja a vezetett beállítást",
                                  kind: .prominent, action: onWizard)
                        .offset(x: 7, y: -7)
                }
            }
        }
    }

    private func label(hasData: Bool, loading: Bool, m: TestBodyScene, goal: TDGoalSummary?) -> String {
        var parts = ["Testadatok és célok"]
        if hasData {
            parts.append("Napi alap \(m.base) kilokalória")
            if let goal { parts.append(goal.pill) }
            if let l = m.sourceLine { parts.append(l) }
            if let f = m.footnote { parts.append(f) }
        } else if loading {
            parts.append("töltöm")
        } else {
            parts.append("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
        }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Egészségfigyelő: the compact tile

/// The health watch as one compact tile: the tick badge (how many watched values sit in your own usual range, the
/// ones off it in the watch colour) and one short line — the headline when all is well, the off values by name with
/// a watch dot when not, the connect offer when Health is not linked. The tile opens the vitals page (the sentence,
/// every value and its chart); VoiceOver reads the whole verdict here.
struct ZMTestWatchTile: View {
    let hero: TestState.Hero
    let onOpen: () -> Void
    let onConnect: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onOpen) {
                    let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                          : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
                    layout {
                        badge
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                ZMGlyphView(.pulse, size: 14).foregroundStyle(ZM.glacier)
                                ZMLabel("Egészségfigyelő")
                            }
                            line
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Egészségfigyelő. " + (hero.loading ? "Töltöm." : hero.headline + ". " + hero.sentence)
                                    + (hero.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? "")
                                    + (hero.off.isEmpty ? "" : " Eltér: " + hero.off.joined(separator: ", ") + "."))
                .accessibilityHint("Megnyitja az Egészségfigyelőt")
                .accessibilityAddTraits(.isButton)
                if hero.connect {
                    ZMButton("Kapcsold össze", kind: .primary, action: onConnect)
                        .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                }
            }
        }
    }

    @ViewBuilder private var badge: some View {
        if let d = hero.dial {
            let n = Double(max(d.checked, 1))
            ZMTickBadge("\(d.normal)/\(d.checked)", lit: Double(d.normal) / n, off: Double(d.checked - d.normal) / n, size: 64)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        } else {
            ZMTickBadge("–", lit: 0, size: 64).opacity(hero.loading ? 0.5 : 1)
        }
    }

    @ViewBuilder private var line: some View {
        if hero.loading {
            ZMBone(170, height: 14).zmShimmer()
        } else if !hero.off.isEmpty {
            // what is off, by name, with the watch dot
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { offNames }
                VStack(alignment: .leading, spacing: 4) { offNames }
            }
        } else {
            Text(hero.headline).font(.system(.headline, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                .lineLimit(type.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var offNames: some View {
        ForEach(hero.off, id: \.self) { name in
            HStack(spacing: 5) {
                Circle().fill(ZM.watch).frame(width: 7, height: 7)
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink).lineLimit(1)
            }
        }
    }
}

// MARK: - the nudge

/// Once, for an existing user without a goal or an activity level (`TDNudgeCard`'s copy and answers).
struct ZMTestNudge: View {
    let onStart: () -> Void
    let onLater: () -> Void

    var body: some View {
        ZMTile(.tinted, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        Circle().fill(ZM.glacierSoft)
                        ZMGlyphView(.atlas, size: 20, weight: 1.4).foregroundStyle(ZM.glacier)
                    }
                    .frame(width: 38, height: 38)
                    .accessibilityHidden(true)
                    Text("Pontosabb napi keret pár perc alatt").font(.headline).zmInk(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Pontosabb napi keret pár perc alatt. Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.")
                    Spacer(minLength: 0)
                    buttons
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var buttons: some View {
        ZMRoundButton(.check, label: "Beállítom", hint: "Elindítja a vezetett beállítást", kind: .prominent, action: onStart)
        ZMRoundButton(.close, label: "Most nem",
                      hint: "Elrejti ezt a kártyát. A Testadatok oldalon később is beállíthatod.", kind: .quiet, action: onLater)
    }
}

// MARK: - the metric groups

/// One group of measurements as a bento of milk tiles, two by two (one column at accessibility sizes); a group with
/// nothing measured says so in one quiet tile; while Health is being read, two skeleton tiles.
struct ZMTestGroup: View {
    let group: TestState.Group
    let loading: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            if group.metrics.contains(where: \.measured) {
                ForEach(Array(stride(from: 0, to: group.metrics.count, by: 2)), id: \.self) { i in
                    if i + 1 < group.metrics.count {
                        ZMPair { ZMTestMetricTile(metric: group.metrics[i]) } b: { ZMTestMetricTile(metric: group.metrics[i + 1]) }
                    } else {
                        ZMTestMetricTile(metric: group.metrics[i])
                    }
                }
            } else if loading {
                ZMPair { ZMSkeletonTile(height: 160) } b: { ZMSkeletonTile(height: 160) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(group.title): töltöm")
            } else {
                ZMTile(.milk, padding: 16) {
                    HStack(alignment: .top, spacing: 12) {
                        ZStack {
                            Circle().strokeBorder(ZM.glacier.opacity(0.35), style: .init(lineWidth: 1, dash: [3, 3]))
                            ZMTestMetricGlyph(id: group.id, size: 17).foregroundStyle(ZM.glacier)
                        }
                        .frame(width: 38, height: 38)
                        .accessibilityHidden(true)
                        Text(group.empty).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .zmSilentTitle(group.title)
    }
}

/// One measurement: its name, today's value as the thin numeral (or „Nincs mai adat"), the verdict against your
/// usual, the hairline line of the window (30 or 90 days) with your usual band, or „Még nincs elég adat".
struct ZMTestMetricTile: View {
    let metric: TestState.Metric

    var body: some View {
        let graphic = metric.series.compactMap({ $0 }).count >= 2
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                // the glyph names the measurement (the name is for VoiceOver); the dot is the verdict against your usual
                HStack(alignment: .center, spacing: 6) {
                    ZMTestMetricGlyph(id: metric.id).foregroundStyle(ZM.glacier).frame(height: 18)
                    Spacer(minLength: 0)
                    if let s = metric.status, metric.value != nil { Circle().fill(zmTestStatusDot(s)).frame(width: 8, height: 8) }
                }
                if let v = metric.value {
                    ZMNumeral(v, unit: metric.unit, size: 30)
                } else {
                    ZMNumeral("–", size: 30).opacity(0.55)
                }
                // one grid: every tile keeps the line's row, so numbers and lines align across the pair
                Group {
                    if graphic { ZMAreaSpark(metric.series, band: metric.band) } else { Color.clear }
                }
                .frame(height: 34)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metric.accessibility)
    }
}

/// The kit glyph of a measurement (live ids are the vital / sparse kinds; the review spike uses short ones).
/// nil = wrist temperature, drawn by `ZMTestThermometer` (the kit has no thermometer).
func zmTestGlyph(_ id: String) -> ZMGlyph? {
    switch id {
    case "bodyFat", "fat", "comp": .water
    case "leanMass", "lean": .edzes
    case "restingHr", "rhr", "heart": .heart
    case "hrv": .pulse
    case "respRate", "resp": .wave
    case "spo2": .spark
    case "wristTemp", "temp", "other": nil
    case "vo2max", "vo2": .run
    default: .test
    }
}

/// A measurement's glyph at the kit's stroke (the thermometer drawn on the kit's 24-point grid).
struct ZMTestMetricGlyph: View {
    let id: String
    var size: CGFloat = 15
    var body: some View {
        if let g = zmTestGlyph(id) {
            ZMGlyphView(g, size: size)
        } else {
            ZMTestThermometer()
                .stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}

/// A thermometer on the 24 × 24 grid: the stem, the bulb, three scale marks.
struct ZMTestThermometer: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let o = CGPoint(x: rect.midX - 12 * s, y: rect.midY - 12 * s)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * s, y: o.y + y * s) }
        var path = Path()
        path.move(to: p(9.5, 14))
        path.addLine(to: p(9.5, 5.5))
        path.addArc(center: p(12, 5.5), radius: 2.5 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: p(14.5, 14))
        path.addArc(center: p(12, 17), radius: 4 * s, startAngle: .degrees(-51), endAngle: .degrees(231), clockwise: false)
        path.addEllipse(in: CGRect(x: o.x + 10.6 * s, y: o.y + 15.6 * s, width: 2.8 * s, height: 2.8 * s))
        for y in [7.0, 10.0, 13.0] as [CGFloat] { path.move(to: p(17, y)); path.addLine(to: p(19, y)) }
        return path
    }
}
