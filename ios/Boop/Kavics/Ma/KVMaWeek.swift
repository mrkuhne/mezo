import SwiftUI
import BoopCore
import BoopDesign

// „A heted”, „Heti tanulás” and the Rutin on Ma in the Kavics look. Same stores, same texts, same actions.

// MARK: - A heted

/// The Monday card: the week's memoir title, how far the review is, what waits, and the one way in.
struct KVMaHeted: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        VStack(alignment: .leading, spacing: KV.s16) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: KV.s12) {
                    HStack(spacing: 8) {
                        Text(store.range).font(KVType.caption).foregroundStyle(KV.ink2)
                        Spacer(minLength: 0)
                        if store.streak > 0 { KVChip(text: "\(store.streak). hét sorban", hue: .lavender) }
                    }
                    Text(week.memoir?.title ?? "Átnézzük a hetedet").font(KVType.title).foregroundStyle(KV.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: KV.s16) {
                        if steps > 0 {
                            KVRing(value: Double(done) / Double(steps), hue: .lavender, size: 72, line: 9) {
                                Text("\(done)/\(steps)").font(KVType.numS).foregroundStyle(KV.ink)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("A heted: \(done) kész a \(steps)-ból")
                        }
                        if !week.asks.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "questionmark.bubble").font(.system(size: 18, weight: .regular))
                                    .foregroundStyle(KVHue.lavender.ink)
                                Text("\(week.asks.count)").font(KVType.numS).foregroundStyle(KV.ink)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(week.asks.count) gyors kérdés vár. \(ahWaitingLine(week))")
                        }
                        Spacer(minLength: 0)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityHint("Megnyitja a heted")
            HStack {
                KVRoundButton(symbol: "arrow.right", label: done > 0 ? "Folytatom" : "Kezdjük",
                              hint: "Megnyitja a heted", size: 52, primary: true, action: onOpen)
                Spacer(minLength: 0)
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvRaised(tint: KVHue.lavender.tint)
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}

// MARK: - Heti tanulás

/// The weekly lesson: the change as one big signed number, the week as seven bars, the question and the two buttons.
struct KVMaTanulas: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s16) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: KV.s12) {
                    HStack(spacing: 8) {
                        Text(tdWeekRange(card.weekStart)).font(KVType.caption).foregroundStyle(KV.ink2)
                        Spacer(minLength: 0)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(tdSigned(card.stepKcal)).font(KVType.numXL).foregroundStyle(KV.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text("kcal").font(KVType.callout).foregroundStyle(KV.ink2)
                    }
                    Text(tdCardHeadline(card)).font(KVType.headline).foregroundStyle(KV.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Text("\(tdKcal(card.appliedBaseKcal - card.stepKcal))").strikethrough().foregroundStyle(KV.ink3)
                        Image(systemName: "arrow.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KVHue.lavender.ink)
                        Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(KV.ink)
                    }
                    .font(KVType.numS)
                    week
                    if let line = tdSuspiciousLine(card) {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "questionmark.circle").font(.system(size: 16, weight: .regular))
                                .foregroundStyle(KVHue.lavender.ink).accessibilityHidden(true)
                            Text(line).font(KVType.callout).foregroundStyle(KV.ink2)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(KV.s12).frame(maxWidth: .infinity, alignment: .leading)
                        .kvFlat(radius: KV.rControl, tint: KV.surfaceLo.opacity(0.7))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a heti tanulást")
            HStack(spacing: 12) { buttons; Spacer(minLength: 0) }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvRaised(tint: KVHue.lavender.tint)
    }

    @ViewBuilder private var buttons: some View {
        KVRoundButton(symbol: "arrow.right", label: "Megnézem", hint: "Megnyitja a heti tanulást", size: 52,
                      primary: true, action: onOpen)
        KVRoundButton(symbol: "checkmark", label: "Rendben", hint: "Elrejti a kártyát", size: 52, action: onDismiss)
    }

    /// The week as seven bars, the usable days lit, with their letters.
    private var week: some View {
        VStack(spacing: 6) {
            KVMiniBars(values: (0..<7).map { i -> Double? in i < card.usableDays ? 1.0 : nil }, hue: .lavender)
                .frame(height: 30)
            HStack(spacing: 3) {
                ForEach(Array(["H", "K", "Sz", "Cs", "P", "Sz", "V"].enumerated()), id: \.offset) { _, d in
                    Text(d).font(KVType.label).foregroundStyle(KV.ink3).frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.usableDays) jó nap a hétből")
    }
}

// MARK: - Rutin

/// The running Rutin: the week, the title, the weeks as lit pills, the weight with its projection, the three pillars.
struct KVMaRutinScene: View {
    let overview: EvadOverview
    let tap: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let h = overview.head, p = overview.pillars
        KVCardButton(action: tap) {
            VStack(alignment: .leading, spacing: KV.s16) {
                HStack {
                    Text("\(h.week). hét").kvLabel(KVHue.sage.ink)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KV.ink3)
                }
                Text(h.title).font(KVType.title).foregroundStyle(KV.ink)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                KVPills(count: max(h.weeks, 1), first: min(max(h.week, 0), max(h.weeks, 1)), hue: .sage)
                weight
                KVHair()
                (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: KV.s12))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: KV.s12))) {
                    fact("flame", "Kcal edzésnapon", p.food.trainDayKcal.map { maThousands($0) } ?? "–")
                    fact("bed.double", p.sleep.bedtime.map { "Alvás · \($0)" } ?? "Alvás",
                         p.sleep.needMin.map { "\($0 / 60) ó \($0 % 60) p" } ?? "–", sub: p.sleep.bedtime)
                    fact("dumbbell", "Edzés a héten", "\(p.block.gymDays.count)×")
                }
            }
            .padding(KV.s20)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a Rutint. " + (overview.weight.targetKg.map { "Cél \(String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",")) kilogramm." } ?? ""))
    }

    /// An icon over a value instead of a label over a value; the label is for VoiceOver.
    private func fact(_ symbol: String, _ label: String, _ value: String, sub: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: symbol).font(.system(size: 15, weight: .regular)).foregroundStyle(KVHue.sage.ink)
            Text(value).font(KVType.numS).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.7)
            if let sub { Text(sub).font(KVType.caption).foregroundStyle(KV.ink2) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }

    @ViewBuilder private var weight: some View {
        let wt = overview.weight
        let pts = (wt.series + wt.projection).map(\.kg)
        if pts.count > 1 {
            VStack(alignment: .leading, spacing: KV.s8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(wt.trendKg.map { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") } ?? "–")
                        .font(KVType.numL).foregroundStyle(KV.ink)
                    Text("kg").font(KVType.callout).foregroundStyle(KV.ink2)
                    Spacer(minLength: 8)
                }
                KVMaWeightLine(series: wt.series.map(\.kg), projection: wt.projection.map(\.kg), target: wt.targetKg)
                    .frame(height: 64)
            }
        }
    }
}

/// The weight line: what was (solid), what Atlas expects (dashed), the target (a faint dashed level).
struct KVMaWeightLine: View {
    let series: [Double]
    let projection: [Double]
    let target: Double?

    var body: some View {
        GeometryReader { g in
            let all = series + projection + (target.map { [$0] } ?? [])
            let lo = (all.min() ?? 0) - 0.3, hi = (all.max() ?? 1) + 0.3
            let n = max(series.count + projection.count - 1, 1)
            let x = { (i: Int) in g.size.width * CGFloat(i) / CGFloat(n) }
            let y = { (v: Double) in 4 + (g.size.height - 8) * CGFloat(1 - (v - lo) / max(hi - lo, 0.1)) }
            ZStack {
                if let target {
                    Path { p in p.move(to: CGPoint(x: 0, y: y(target))); p.addLine(to: CGPoint(x: g.size.width, y: y(target))) }
                        .stroke(KVHue.sage.soft, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                }
                Path { p in
                    for (i, v) in series.enumerated() {
                        i == 0 ? p.move(to: CGPoint(x: x(i), y: y(v))) : p.addLine(to: CGPoint(x: x(i), y: y(v)))
                    }
                }
                .stroke(KVHue.sage.strong, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                if let last = series.last, !projection.isEmpty {
                    Path { p in
                        p.move(to: CGPoint(x: x(series.count - 1), y: y(last)))
                        for (k, v) in projection.enumerated() { p.addLine(to: CGPoint(x: x(series.count + k), y: y(v))) }
                    }
                    .stroke(KVHue.sage.strong, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
                }
                if let last = series.last {
                    Circle().fill(KV.surfaceHi).frame(width: 9, height: 9)
                        .overlay(Circle().stroke(KVHue.sage.strong, lineWidth: 2.5))
                        .position(x: x(series.count - 1), y: y(last))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The Rutin in its other states — not set up, half done, planned, ended: ring, words, one way in.
struct KVMaRutinCard: View {
    let state: RutinCardState
    var overview: EvadOverview?
    let tap: () -> Void

    var body: some View {
        // the words and the ring's share are the old card's (`RutinMaCard`), read from it rather than written again
        let words = RutinMaCard(state: state, overview: overview, tap: {})
        KVCardButton(action: tap) {
            HStack(spacing: KV.s16) {
                KVRing(value: words.target, hue: .sage, size: 58, line: 7) {
                    switch state {
                    case .active(let w, _): Text("\(w)").font(KVType.numS).foregroundStyle(KV.ink)
                    case .halfDone(let s): Text("\(s)").font(KVType.numS).foregroundStyle(KV.ink)
                    case .ended: Image(systemName: "checkmark").font(.system(size: 18, weight: .regular)).foregroundStyle(KVHue.sage.ink)
                    default: KVIcon(glyph: .leaf, size: 22).foregroundStyle(KVHue.sage.ink)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(words.title).font(KVType.headline).foregroundStyle(KV.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KV.ink3)
            }
            .padding(KV.s20)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(words.eyebrow). \(words.title). \(words.line)")
        .accessibilityAddTraits(.isButton)
    }
}
