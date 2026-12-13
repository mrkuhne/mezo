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
    let label: String
    var chip: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            ZMGlyphView(glyph, size: 16).zmInk(.accent)
            // the kit label's style, allowed a second line (half a board is narrow for „Testadatok és célok")
            Text(label.uppercased(with: Locale(identifier: "hu_HU")))
                .font(.zmLabel).tracking(1.4).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .zmInk(.tertiary).padding(.top, 2)
            Spacer(minLength: 4)
            if let chip { ZMChip(chip) }
            ZMGlyphView(.chevron, size: 12, weight: 1.8).zmInk(.tertiary).padding(.top, 2)
        }
    }
}

// MARK: - Alvás: the slate focus tile

/// Last night as the page's focus: the length as the thin numeral, bed and wake times, the verdict against your own
/// usual, the Alvás score, fourteen nights as bars over your usual band — then Részletek and Rögzítés.
struct ZMTestSleepTile: View {
    let sleep: TestState.Sleep
    let loading: Bool
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        ZMTile(.slate, padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                Button(action: onOpen) { content.contentShape(.rect) }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .accessibilityHint("Megnyitja az éjszaka részleteit")
                    .accessibilityAddTraits(.isButton)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { buttons }
                    VStack(spacing: 10) { buttons }
                }
            }
        }
    }

    /// Bedtime and wake time (fractional hours) read from the „23:10 – 06:22" line; nil when there is no night to draw.
    private var clock: (bed: Double, wake: Double)? {
        guard sleep.lastNight != nil, let t = sleep.times else { return nil }
        let parts = t.split(whereSeparator: { "–—-".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }
        func hours(_ s: String) -> Double? {
            let hm = s.split(separator: ":").compactMap { Double($0) }
            return hm.count == 2 ? hm[0] + hm[1] / 60 : nil
        }
        guard parts.count == 2, let bed = hours(parts[0]), let wake = hours(parts[1]) else { return nil }
        return (bed, wake)
    }

    @Environment(\.dynamicTypeSize) private var type

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZMTestTileHead(glyph: .sleep, label: "Alvás · tegnap éjjel", chip: sleep.score.map { "\($0) pont" })
            if let clock {
                // the night on a 24-hour face on the left, the numbers on the right (stacked at the largest sizes)
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 12) {
                        ZMClockFace(bed: clock.bed, wake: clock.wake, size: 132)
                        numbers
                    }
                } else {
                    HStack(alignment: .center, spacing: 16) {
                        ZMClockFace(bed: clock.bed, wake: clock.wake, size: 128).dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        numbers
                    }
                }
            } else {
                numbers
            }
            if !sleep.nights.compactMap({ $0 }).isEmpty {
                ZMTestNightBars(nights: sleep.nights, band: sleep.band)
                    .frame(height: 62)
                    .padding(.top, 4)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The length, the bed–wake times and the verdict.
    private var numbers: some View {
        VStack(alignment: .leading, spacing: 8) {
            if loading && sleep.lastNight == nil {
                VStack(alignment: .leading, spacing: 10) { ZMBone(170, height: 40); ZMBone(110, height: 12) }.zmShimmer()
            } else {
                ZMNumeral(sleep.lastNight ?? "Nincs éjszaka", size: clock == nil ? 52 : 44)
            }
            if let t = sleep.times { Text(t).font(.subheadline.monospacedDigit()).zmInk(.secondary) }
            if let st = sleep.status { ZMTestStatusLine(status: st) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var buttons: some View {
        ZMTestActionButton(title: "Részletek", glyph: .chevron, kind: .onSlate, hint: "Megnyitja az éjszaka részleteit", action: onOpen)
        ZMTestActionButton(title: "Rögzítés", glyph: .plus, kind: .quiet, hint: "Megnyitja az alvás rögzítését", action: onLog)
    }

    private var label: String {
        var parts = ["Alvás, tegnap éjjel"]
        if loading && sleep.lastNight == nil { parts.append("töltöm") }
        else { parts.append(sleep.lastNight.map(zmTestSpokenSleep) ?? "nincs éjszaka") }
        if let t = sleep.times { parts.append(t.replacingOccurrences(of: "–", with: "és")) }
        if let s = sleep.status { parts.append(s.text) }
        if let sc = sleep.score { parts.append("\(sc) pont") }
        return parts.joined(separator: ". ")
    }
}

/// „7 ó 12 p" spoken as „7 óra 12 perc".
func zmTestSpokenSleep(_ s: String) -> String {
    s.replacingOccurrences(of: " ó", with: " óra").replacingOccurrences(of: " p", with: " perc")
}

/// Fourteen nights as the kit's thin bars (oldest → last night, last night lit), your usual length as a faint strip
/// behind them; a missing night is a short dashed stub, never a zero bar.
struct ZMTestNightBars: View {
    let nights: [Double?]
    let band: ClosedRange<Double>?
    @Environment(\.zmOnSlate) private var onSlate

    var body: some View {
        let hi = max((nights.compactMap { $0 } + [band?.upperBound ?? 0]).max() ?? 480, 1) * 1.12
        let values = nights.map { $0.map { $0 / hi } ?? 0.12 }
        let dashed = Set(nights.indices.filter { nights[$0] == nil })
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                if let band {
                    let top = g.size.height * (1 - band.upperBound / hi)
                    let h = g.size.height * (band.upperBound - band.lowerBound) / hi
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(ZM.ink(.secondary, onSlate: onSlate).opacity(0.16))
                        .frame(width: g.size.width, height: max(h, 2))
                        .offset(y: top)
                }
                ZMBars(values, highlight: nights.count - 1, dashed: dashed)
                    .frame(width: g.size.width, height: g.size.height)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Súly

/// The weight trend as the hero number, the pace against the season's course, the latest weigh-in against the
/// trend, the distance to the goal, the trend's own 30-day line — the tile opens the Súly room, „Mérés" logs.
struct ZMTestWeightTile: View {
    let weight: TestState.Weight
    let loading: Bool
    /// The Súly read failed with nothing to show: the board's error tile says so, the tile stays quiet.
    let failed: Bool
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onOpen) { content.contentShape(.rect) }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .accessibilityHint("Megnyitja a Súly részleteit")
                    .accessibilityAddTraits(.isButton)
                Spacer(minLength: 0)
                ZMTestActionButton(title: "Mérés", glyph: .plus, kind: .primary, hint: "Megnyitja a súly rögzítését", action: onLog)
            }
        }
    }

    private var content: some View {
        let w = weight
        return VStack(alignment: .leading, spacing: 8) {
            ZMTestTileHead(glyph: .weight, label: "Súly")
            if let g = w.goal { Text(g).font(.caption.weight(.semibold)).zmInk(.secondary).fixedSize(horizontal: false, vertical: true) }
            if loading {
                VStack(alignment: .leading, spacing: 8) { ZMBone(96, height: 34); ZMBone(120, height: 10) }.zmShimmer()
            } else {
                ZMNumeral(w.kg ?? "–", unit: w.kg == nil ? nil : "kg", size: 40)
            }
            if let p = w.pace {
                HStack(spacing: 6) {
                    Circle().fill(zmTestPaceDot(w.paceColor)).frame(width: 7, height: 7)
                    if let up = w.paceUp { ZMTestArrow(up: up, size: 11).zmInk(.secondary) }
                    Text("Trend · \(p)").font(.caption.weight(.semibold)).zmInk(.primary)
                        .lineLimit(2).minimumScaleFactor(0.85)
                }
            }
            if let when = w.latestWhen, let kg = w.latestKg {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(when): \(kg) kg").font(.footnote.weight(.semibold)).zmInk(.primary)
                    if let d = w.latestDelta { Text(d).font(.caption).zmInk(.secondary) }
                }
            }
            if let t = w.toGoal {
                HStack(spacing: 6) {
                    ZMGlyphView(.target, size: 13).zmInk(.accent)
                    Text(t).font(.footnote).zmInk(.primary)
                }
            }
            if w.series.count > 1 {
                ZMSpark(w.series.map { Optional($0) }).frame(height: 30).padding(.top, 2)
            }
            if let n = w.note, !failed { Text(n).font(.caption).zmInk(.tertiary).fixedSize(horizontal: false, vertical: true) }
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

/// The daily base and the goal, the learned base's twelve weeks, what is missing — the tile opens the Testadatok
/// page; the button starts the guided setup when data is missing, else opens the page (as `TestSceneCarousel`).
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
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 8) {
                        ZMTestTileHead(glyph: .target, label: "Testadatok és célok")
                        if hasData {
                            Text("Napi alap").font(.caption).zmInk(.secondary)
                            ZMNumeral(m.base, unit: "kcal", size: 36)
                            if let goal { ZMChip(goal.pill, dot: ZM.glacier) }
                            if let line = m.sourceLine {
                                Text(line).font(.caption).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        } else if loading {
                            VStack(alignment: .leading, spacing: 8) { ZMBone(60, height: 9); ZMBone(110, height: 34); ZMBone(height: 10) }
                                .zmShimmer()
                        } else {
                            Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                                .font(.subheadline).zmInk(.primary).fixedSize(horizontal: false, vertical: true)
                        }
                        if !hold, series.count > 1 { ZMSpark(series.map { Optional($0) }).frame(height: 30).padding(.top, 2) }
                        if hasData, let f = m.footnote {
                            Text(f).font(.caption).zmInk(.tertiary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label(hasData: hasData, loading: loading, m: m, goal: goal))
                .accessibilityHint("Megnyitja a testadatokat és a célokat")
                .accessibilityAddTraits(.isButton)
                Spacer(minLength: 0)
                ZMTestActionButton(title: m.primaryLabel, glyph: m.wizard ? .spark : nil, kind: m.wizard ? .primary : .quiet,
                                   hint: m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat",
                                   action: m.wizard ? onWizard : onOpen)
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
            parts.append("Itt adod meg a testadataidat, a célodat és az alvásod időpontját.")
        }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Egészségfigyelő: the page's window

/// The health watch in the Test page's one window tile: how many watched values sit in your own usual range (the
/// coin), what is off (chips), the plain-words verdict — or the connect offer, the learning note, the loading bones.
struct ZMTestWatchWindow: View {
    let hero: TestState.Hero
    let onConnect: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 10) {
                Spacer(minLength: 64)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        ZMGlyphView(.heart, size: 14, weight: 1.7)
                        Text("Egészségfigyelő").font(.caption.weight(.semibold)).tracking(0.4)
                    }
                    .opacity(0.9)
                    if hero.loading {
                        VStack(alignment: .leading, spacing: 9) { ZMBone(210, height: 18); ZMBone(height: 11); ZMBone(160, height: 11) }
                            .zmShimmer()
                    } else {
                        Text(hero.headline).font(.system(.title3, design: .serif).weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(hero.sentence).font(.zmVoice).opacity(0.92)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Egészségfigyelő. " + (hero.loading ? "Töltöm." : hero.headline + ". " + hero.sentence)
                                    + (hero.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
                if !hero.off.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) { chips }
                        VStack(alignment: .leading, spacing: 6) { chips }
                    }
                    .accessibilityHidden(true)
                }
                if hero.connect {
                    ZMButton("Kapcsold össze", kind: .onSlate, action: onConnect)
                        .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                        .padding(.top, 2)
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.28), radius: 6, y: 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            coin
        }
        .padding(16)
        .background {
            GeometryReader { g in
                ZStack {
                    ZMWindow(.test, height: g.size.height) { EmptyView() }
                    // the text block sits on a deeper scrim than the window's own, so white stays readable on snow
                    LinearGradient(stops: [.init(color: .clear, location: 0.12), .init(color: .black.opacity(0.30), location: 0.45),
                                           .init(color: .black.opacity(0.42), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .clipShape(RoundedRectangle(cornerRadius: ZM.radius, style: .continuous))
                        .allowsHitTesting(false)
                }
            }
            .accessibilityHidden(true)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    @ViewBuilder private var coin: some View {
        if let d = hero.dial {
            VStack(spacing: 4) {
                ZMCoin("\(d.normal)/\(d.checked)", label: nil, progress: Double(d.normal) / Double(max(d.checked, 1)),
                       style: .filled, size: 70, ring: ZM.onSlate)
                Text("normál").font(.caption2.weight(.semibold)).foregroundStyle(.white).shadow(color: .black.opacity(0.3), radius: 4)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityHidden(true)
        } else if !hero.connect, !hero.loading {
            ZMCoin("–", label: nil, progress: nil, style: .filled, size: 70)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var chips: some View {
        ForEach(hero.off, id: \.self) { name in ZMChip(name, dot: ZM.watch) }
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
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Pontosabb napi keret pár perc alatt").font(.headline).zmInk(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.")
                            .font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { buttons }
                    VStack(spacing: 10) { buttons }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var buttons: some View {
        ZMTestActionButton(title: "Beállítom", kind: .primary, hint: "Elindítja a vezetett beállítást", action: onStart)
        ZMTestActionButton(title: "Most nem", kind: .quiet,
                           hint: "Elrejti ezt a kártyát. A Testadatok oldalon később is beállíthatod.", action: onLater)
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
            ZMSectionHead(group.title)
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
    }
}

/// One measurement: its name, today's value as the thin numeral (or „Nincs mai adat"), the verdict against your
/// usual, the hairline line of the window (30 or 90 days) with your usual band, or „Még nincs elég adat".
struct ZMTestMetricTile: View {
    let metric: TestState.Metric

    var body: some View {
        let parts = metric.title.components(separatedBy: " · ")
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 6) {
                    ZMTestMetricGlyph(id: metric.id).foregroundStyle(ZM.glacier).padding(.top, 1)
                    Text(parts.first ?? metric.title).font(.footnote.weight(.semibold)).zmInk(.primary)
                        .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                if let v = metric.value {
                    ZMNumeral(v, unit: metric.unit, size: 30)
                } else {
                    Text("Nincs mai adat").font(.subheadline).zmInk(.tertiary)
                }
                if let s = metric.status { ZMTestStatusLine(status: s) }
                Spacer(minLength: 0)
                if metric.series.compactMap({ $0 }).count >= 2 {
                    ZMSpark(metric.series, band: metric.band).frame(height: 40)
                } else {
                    Text("Még nincs elég adat").font(.caption).zmInk(.tertiary)
                }
                if parts.count > 1 {
                    HStack { Spacer(minLength: 0); ZMLabel(parts[1]) }
                }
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
