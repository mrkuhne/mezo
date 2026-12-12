import SwiftUI
import BoopCore
import BoopDesign

// Ma in the page rhythm (mezo-r36n9.342): Boop's message, the Rutin and the Heti tanulás as big scenes.

/// Boop's message as a full-width scene: no card frame, an edge-to-edge warm band with a big face and a big serif
/// headline — one strong element, so the eye still has somewhere to land (#119 was about many small facts, not this).
struct MaBoopScene: View {
    let title: String
    let text: String
    let time: String?
    var today = true
    /// „Boop a tegnapodról” (`mezo-r36n9.327`): a quiet row under the scene, only when yesterday's text exists.
    var row: VKBoopCardRow? = nil
    var onRow: () -> Void = {}
    let onOpen: () -> Void

    var body: some View {
        if VKLook.current.atlas {
            // Living Atlas (mezo-r36n9.415): the same message, button and row as a hero card
            MaBoopAtlasCard(title: title, text: text, time: time, today: today, row: row, onRow: onRow, onOpen: onOpen)
        } else { scene }
    }

    private var scene: some View {
        VStack(alignment: .leading, spacing: 0) {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 14) {
                    VKBoopFace(size: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ATLAS").font(.caption.weight(.bold)).tracking(2).foregroundStyle(VK.terheles2)
                        if let time { Text(today ? "ma \(time)" : time).font(.footnote).foregroundStyle(VK.ink3) }
                    }
                    Spacer()
                }
                Text(title)
                    .font(.system(.largeTitle, design: .serif).weight(.semibold))
                    .foregroundStyle(VK.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(text)
                    .font(.title3).lineSpacing(4)
                    .foregroundStyle(VK.ink.opacity(0.82))
                    .multilineTextAlignment(.leading)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Text("Beszéljük meg").font(.subheadline.weight(.semibold))
                    Image(systemName: "arrow.right").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(VK.onHue)
                .padding(.horizontal, 18).frame(minHeight: 44)
                .background(VK.terheles2, in: .capsule)
                .accessibilityHidden(true)
            }
            .padding(.horizontal, 24)
            .padding(.top, 34)
            .padding(.bottom, row == nil ? 34 : 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas üzenete: \(title). \(text)")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
        .accessibilityAddTraits(.isButton)
            if let row {
                Button(action: onRow) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                            Text(row.subtitle).font(.footnote).foregroundStyle(VK.ink2).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3)
                    }
                    .padding(14).frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.black.opacity(0.22)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint(row.hint)
                .padding(.horizontal, 24).padding(.bottom, 34)
            }
        }
            .background {
                // edge to edge, soft in and out at top and bottom — a band of light, not a box
                LinearGradient(colors: [VK.terheles.opacity(0.0), VK.terheles.opacity(0.26), VK.terheles.opacity(0.14),
                                        VK.terheles.opacity(0.0)],
                               startPoint: .top, endPoint: .bottom)
                    .overlay(alignment: .topTrailing) {
                        Circle().fill(VK.terheles2.opacity(0.22)).frame(width: 260).blur(radius: 70).offset(x: 80, y: 20)
                    }
                    .padding(.vertical, -20)
                    .vkSceneFade()
            }
    }
}

// MARK: - Rutin (owner 2026-12-10: „a rutin izgalmas”; a painted card since 2026-12-11, mezo-r36n9.400)

/// The running Rutin as a painted card (`MaPaintedCard`, green): the name big, the weeks as a segmented road, the
/// weight curve with its target, and the three pillars as big figures.
struct MaRutinScene: View {
    let overview: EvadOverview
    let tap: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            switch MaLayout.form(.rutin) {
            case .card: card
            case .open: canvas
            case .module: module
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a Rutint")
    }

    /// On the canvas: the weeks as stations along one line, the weight as a route over a painted ridge with its
    /// target flagged, the three pillars standing under it. No container; the ridge runs off both edges.
    private var canvas: some View {
        let h = overview.head, p = overview.pillars
        return Button(action: tap) {
            VStack(alignment: .leading, spacing: 14) {
                ATCanvasHead(title: "Rutin", detail: "\(h.week). hét / \(h.weeks)", chevron: true)
                // the final composition at the accessibility sizes: the name and the weight grow with the text
                let big = MaLayout.isFinal && typeSize.isAccessibilitySize
                Text(h.title).font(big ? .vkDisplay(.title, size: 30) : .vkDisplay(fixed: 30)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
                stations(h.week, h.weeks)
                weightCurve(sparkHeight: 92, flag: true, scales: big)
                    .background(alignment: .bottom) {
                        if MaLayout.isFinal {
                            // the final composition: the graph is drawn into the ground over a graphite texture that
                            // can never be read as data (no outline, capped strength, fades out; `ATCanvasTexture`)
                            // it ends above the three figures: nothing decorative runs behind a number or its icon
                            ATCanvasTexture(plate: "sport-ridge", pigment: "ridge", tone: .sea, strength: 0.56)
                                .frame(height: 150).padding(.horizontal, -26).offset(y: 6)
                        } else {
                        ZStack {
                            ATPigment("ridge", colors: ATTone.sea.washes, strength: 0.85)
                            ATInkPlate("sport-ridge", style: AT.dyn(ATTone.sea.edge.opacity(0.75), dark: ATTone.sea.glow.opacity(0.7)), fill: true)
                        }
                        .frame(height: 170).padding(.horizontal, -26).offset(y: 22)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.35),
                                                     .init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                             startPoint: .top, endPoint: .bottom).padding(.horizontal, -26).offset(y: 22))
                        .accessibilityHidden(true)
                        }
                    }
                pillars(p, reflow: true).padding(.top, MaLayout.isFinal ? 8 : 0)
            }
            // the block is a zoom source with rounded corners: the foot keeps the last line's first letters out of them
            .padding(.horizontal, 6).padding(.bottom, 16)
            .contentShape(Rectangle())
        }
    }

    /// Two tiles that lean together: the road and the weight on the wide one, the three pillars as a narrow column.
    private var module: some View {
        let h = overview.head, p = overview.pillars
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        return Button(action: tap) {
            layout {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        MaChip(text: "Rutin")
                        MaChip(text: "\(h.week). hét / \(h.weeks)")
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                        Spacer(minLength: 0)
                    }
                    Text(h.title).font(.vkDisplay(fixed: 26)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true).padding(.trailing, 44)
                    weeks(h.week, h.weeks)
                    weightCurve(sparkHeight: 58)
                }
                .atTile(MaTone.rutin, lean: stacked ? .none : .leading) { MaPlate.rutin }
                VStack(alignment: .leading, spacing: 10) {
                    figure(p.food.trainDayKcal.map { maThousands($0) } ?? "–", "kcal edzésnapon", art: "kaja-macro-kcal", small: true)
                    Rectangle().fill(VK.hairline).frame(height: 1)
                    figure(p.sleep.needMin.map { "\($0 / 60) ó \($0 % 60) p" } ?? "–", p.sleep.bedtime.map { "alvás · \($0)" } ?? "alvás", art: "kaja-ikon-bed", small: true)
                    Rectangle().fill(VK.hairline).frame(height: 1)
                    figure("\(p.block.gymDays.count)×", "edzés a héten", art: "kaja-edzes-dumbbell", small: true)
                }
                .atTile(.calm, lean: stacked ? .none : .trailing, padding: 14)
                .frame(width: stacked ? nil : 116)
            }
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
        }
    }

    private func pillars(_ p: EvadPillars, reflow: Bool = false) -> some View {
        // side by side; on the open canvas one under the other when the text is at its largest (the card keeps its row)
        let layout = reflow && typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return layout {
            figure(p.food.trainDayKcal.map { maThousands($0) } ?? "–", "kcal edzésnapon", art: "kaja-macro-kcal")
            figure(p.sleep.needMin.map { "\($0 / 60) ó \($0 % 60) p" } ?? "–", p.sleep.bedtime.map { "alvás · \($0)" } ?? "alvás", art: "kaja-ikon-bed")
            figure("\(p.block.gymDays.count)×", "edzés a héten", art: "kaja-edzes-dumbbell")
        }
    }

    /// The weeks as stations on one line: the weeks behind filled, this week a lit ring, the weeks ahead open.
    private func stations(_ w: Int, _ n: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(1...max(n, 1), id: \.self) { i in
                ZStack {
                    HStack(spacing: 0) {
                        Rectangle().fill(i == 1 ? Color.clear : (i <= w ? VK.regen : VK.track)).frame(height: 2)
                        Rectangle().fill(i == max(n, 1) ? Color.clear : (i < w ? VK.regen : VK.track)).frame(height: 2)
                    }
                    if i == w {
                        Circle().fill(VK.ground).frame(width: 15, height: 15)
                            .overlay(Circle().strokeBorder(VK.regen2, lineWidth: 3))
                            .shadow(color: VK.regen2.opacity(0.7), radius: 6)
                    } else {
                        Circle().fill(i < w ? VK.regen : VK.ground).frame(width: 8, height: 8)
                            .overlay(Circle().strokeBorder(i < w ? Color.clear : VK.ink3.opacity(0.7), lineWidth: 1.2))
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(w). hét a \(n)-ből")
    }

    private var card: some View {
        let h = overview.head, p = overview.pillars
        return Button(action: tap) {
            MaPaintedCard(art: "kaja-ikon-trend", artSize: 110, glow: VK.regen2, ink: "sport-ridge",
                          surface: VKLook.current.rich ? MaTone.rutin : .tinted(AT.green), plate: MaPlate.rutin, ground: {
                LinearGradient(colors: [VK.regen.opacity(0.55), VK.alvas.opacity(0.22), VK.ground.opacity(0.9)],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
            }) {
                HStack(spacing: 8) {
                    MaChip(text: "Rutin")
                    MaChip(text: "\(h.week). hét / \(h.weeks)", tint: VKLook.current.atlas ? VK.ink : VK.regen2)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                    Spacer(minLength: 0)
                }
                Text(h.title).font(.vkDisplay(fixed: 34)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 80)
                weeks(h.week, h.weeks)
                weightCurve()
                pillars(p)
            }
            .contentShape(Rectangle())
        }
    }

    /// The weeks as a road: done weeks filled, this week glowing, the rest a track.
    private func weeks(_ w: Int, _ n: Int) -> some View {
        HStack(spacing: 4) {
            ForEach(1...max(n, 1), id: \.self) { i in
                Capsule().fill(i < w ? VK.regen : (i == w ? VK.regen2 : VK.track))
                    .frame(height: i == w ? 12 : 8)
                    .shadow(color: i == w ? VK.regen2.opacity(0.8) : .clear, radius: 8)
            }
        }
        .accessibilityLabel("\(w). hét a \(n)-ből")
    }

    /// `scales`: the figure grows with the text and the target stands on its own line (the accessibility sizes).
    @ViewBuilder private func weightCurve(sparkHeight: CGFloat = 70, flag: Bool = false, scales: Bool = false) -> some View {
        let wt = overview.weight
        let pts = (wt.series + wt.projection).map(\.kg)
        if pts.count > 1 {
            let target = wt.targetKg.map { t in
                Text("cél \(String(format: "%.1f", t).replacingOccurrences(of: ".", with: ",")) kg")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(VKLook.current.rich ? AT.green : VK.regen2)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(wt.trendKg.map { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") } ?? "–")
                        .font(scales ? .vkFigure(.largeTitle) : .vkFigure(34)).monospacedDigit().foregroundStyle(VK.ink)
                    Text("kg").font(.title3).foregroundStyle(VK.ink2)
                    Spacer()
                    if !scales { target }
                }
                if scales { target }
                MaWeightSpark(series: wt.series.map(\.kg), projection: wt.projection.map(\.kg), target: wt.targetKg, flag: flag)
                    .frame(height: sparkHeight)
            }
        }
    }

    private func figure(_ value: String, _ label: String, art: String, small: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: small ? 3 : 6) {
            MaSmallArt(art: art, size: small ? 26 : 36, tint: VK.regen2)
            Text(value).font(.vkFigure(small ? .title3 : .title2)).monospacedDigit().foregroundStyle(VK.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(VK.ink2).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The weight line: what was (solid), what Boop expects (dashed), the target (a faint level).
struct MaWeightSpark: View {
    let series: [Double]
    let projection: [Double]
    let target: Double?
    /// The route's destination: a small flag where the expected line ends (the open canvas).
    var flag = false

    var body: some View {
        GeometryReader { g in
            let all = series + projection + (target.map { [$0] } ?? [])
            let lo = (all.min() ?? 0) - 0.3, hi = (all.max() ?? 1) + 0.3
            let n = max(series.count + projection.count - 1, 1)
            let x = { (i: Int) in g.size.width * CGFloat(i) / CGFloat(n) }
            let y = { (v: Double) in g.size.height * CGFloat(1 - (v - lo) / max(hi - lo, 0.1)) }
            ZStack {
                if let target {
                    Path { p in p.move(to: CGPoint(x: 0, y: y(target))); p.addLine(to: CGPoint(x: g.size.width, y: y(target))) }
                        .stroke(VK.regen2.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                }
                Path { p in for (i, v) in series.enumerated() { i == 0 ? p.move(to: CGPoint(x: x(i), y: y(v))) : p.addLine(to: CGPoint(x: x(i), y: y(v))) } }
                    .stroke(VK.ink, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                if let last = series.last, !projection.isEmpty {
                    Path { p in
                        p.move(to: CGPoint(x: x(series.count - 1), y: y(last)))
                        for (k, v) in projection.enumerated() { p.addLine(to: CGPoint(x: x(series.count + k), y: y(v))) }
                    }
                    .stroke(VK.regen2, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
                    Circle().fill(VK.ink).frame(width: 9, height: 9).position(x: x(series.count - 1), y: y(last))
                    if flag, let end = projection.last {
                        let fx = x(series.count + projection.count - 1) - 1, fy = y(end)
                        Path { p in
                            p.move(to: CGPoint(x: fx, y: fy)); p.addLine(to: CGPoint(x: fx, y: fy - 20))
                            p.addLine(to: CGPoint(x: fx - 12, y: fy - 15.5)); p.addLine(to: CGPoint(x: fx, y: fy - 11))
                        }
                        .stroke(VK.ink, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Heti tanulás, a little more alive

/// The weekly lesson as a tile: the change as one big signed number with the drawn trend bleeding off the corner,
/// the week as seven day dots with their letters, the question and the two buttons kept.
struct MaTanulasScene: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if VKLook.current.grafit {
            // Graphite: the open form, the nautilus engraved into the canvas behind its right side
            canvas
                .background(alignment: .topTrailing) {
                    if !typeSize.isAccessibilitySize {
                        GRArt("nautilus", alignment: .topTrailing).frame(width: 150, height: 150).opacity(0.55).offset(x: 34, y: -6)
                    }
                }
        } else {
            switch MaLayout.form(.tanulas) {
            case .card: classic
            case .open: canvas
            case .module: module
            }
        }
    }

    /// On the canvas: the change as the one big figure, the week standing beside it as seven bars, no container.
    private var canvas: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 10) {
                    ATCanvasHead(title: "Heti tanulás", detail: tdWeekRange(card.weekStart), chevron: true)
                    HStack(alignment: .bottom, spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            figure(50)
                            change.font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                        Spacer(minLength: 8)
                        weekBars(tall: 40)
                    }
                    Text(tdCardHeadline(card)).font(.vkHeading(.title3)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    note(boxed: false)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a heti tanulást")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { tanulasButtons }
                VStack(spacing: 10) { tanulasButtons }
            }
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A low, wide tile: the figure and its sentence on one side, the week on the other, the two buttons under them.
    private var module: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 8) {
                    // the labels and the sentence run the tile's whole width; only the figure shares its line with the week
                    if MaLayout.isFinal {
                        // the final composition: the eyebrow never shortens a chip (the largest text sizes)
                        ATChipRow { slideLabel("HETI TANULÁS"); slidePill(tdWeekRange(card.weekStart)) }
                    } else {
                    HStack(spacing: 8) {
                        slideLabel("HETI TANULÁS")
                        slidePill(tdWeekRange(card.weekStart))
                        Spacer(minLength: 0)
                    }
                    }
                    HStack(alignment: .lastTextBaseline, spacing: 12) {
                        figure(40)
                        Spacer(minLength: 6)
                        weekBars(tall: 34)
                    }
                    Text(tdCardHeadline(card)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    change.font(.footnote.weight(.semibold).monospacedDigit())
                    note(boxed: false)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a heti tanulást")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { tanulasButtons }
                VStack(spacing: 10) { tanulasButtons }
            }
        }
        .atTile(.calm, lean: .leading) { MaPlate.tanulas.opacity(0.7) }
    }

    private func figure(_ size: CGFloat) -> some View {
        // the final composition at the largest text sizes: the number grows with the text and stays larger than its unit
        let big = MaLayout.isFinal && typeSize.isAccessibilitySize
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(tdSigned(card.stepKcal)).font(big ? .vkFigure(.largeTitle, weight: .bold) : .vkFigure(size, weight: .bold))
                .monospacedDigit().foregroundStyle(VK.ink)
            Text("kcal").font(size > 44 ? .title2.weight(.medium) : .headline.weight(.medium)).foregroundStyle(VK.ink2)
                .dynamicTypeSize(...(big ? DynamicTypeSize.accessibility1 : DynamicTypeSize.accessibility5))
        }
    }

    /// „2213 → 2183 kcal".
    private var change: some View {
        HStack(spacing: 8) {
            Text("\(tdKcal(card.appliedBaseKcal - card.stepKcal))").strikethrough().foregroundStyle(VK.ink3)
            Image(systemName: "arrow.right").foregroundStyle(VK.regen2)
            Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(VK.ink)
        }
    }

    /// The question about a suspicious day, in its inset (the card) or as a plain line.
    @ViewBuilder private func note(boxed: Bool) -> some View {
        if let line = tdSuspiciousLine(card) {
            HStack(alignment: .top, spacing: 10) {
                MaSmallArt(art: "kaja-ikon-question", size: boxed ? 28 : 22, tint: VK.alvas)
                Text(line).font(boxed ? .subheadline : .footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The week as seven bars: a usable day stands tall, the rest stay low (the same count the dots show).
    private func weekBars(tall: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(["H", "K", "Sz", "Cs", "P", "Sz", "V"].enumerated()), id: \.offset) { i, d in
                VStack(spacing: 4) {
                    Capsule().fill(i < card.usableDays ? VK.better : VK.track)
                        .frame(width: 7, height: i < card.usableDays ? tall : tall * 0.4)
                    Text(d).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.usableDays) jó nap a hétből")
    }

    private var classic: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        slideLabel("HETI TANULÁS")
                        slidePill(tdWeekRange(card.weekStart))
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(tdSigned(card.stepKcal)).font(.vkFigure(54, weight: .bold)).monospacedDigit()
                            .foregroundStyle(VK.ink)
                        Text("kcal").font(.title2.weight(.medium)).foregroundStyle(VK.ink2)
                    }
                    Text(tdCardHeadline(card)).font(.vkHeading(.title3)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Text("\(tdKcal(card.appliedBaseKcal - card.stepKcal))").strikethrough().foregroundStyle(VK.ink3)
                        Image(systemName: "arrow.right").foregroundStyle(VK.regen2)
                        Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(VK.ink)
                    }
                    .font(.headline.monospacedDigit())
                    week
                    if let line = tdSuspiciousLine(card) {
                        HStack(alignment: .top, spacing: 10) {
                            MaSmallArt(art: "kaja-ikon-question", size: 28, tint: VK.alvas)
                            Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.maInset))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a heti tanulást")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { tanulasButtons }
                VStack(spacing: 10) { tanulasButtons }
            }
        }
        .padding(20)
        .tanulasRest()
    }

    @ViewBuilder private var tanulasButtons: some View {
        if VKLook.current.grafit {
            Button(action: onOpen) { GRCapsuleLabel("Megnézem", kind: .go, arrow: "arrow.right", wide: true) }
                .buttonStyle(GRPress())
            Button(action: onDismiss) { GRCapsuleLabel("Rendben", kind: .outline, wide: true) }
                .buttonStyle(GRPress())
                .accessibilityHint("Elrejti a kártyát")
        } else {
            tanulasButtonsClassic
        }
    }

    @ViewBuilder private var tanulasButtonsClassic: some View {
                Button(action: onOpen) {
                    Label("Megnézem", systemImage: "arrow.right").font(.subheadline.weight(.semibold))
                        .foregroundStyle(VKLook.current.atlas ? AT.onAction : VK.ground).frame(maxWidth: .infinity, minHeight: 46)
                        .background(Capsule().fill(VKLook.current.atlas ? AT.action : VK.fg))
                }
                .buttonStyle(.plain)
                Button(action: onDismiss) {
                    Text("Rendben").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .frame(maxWidth: .infinity, minHeight: 46).background(Capsule().fill(VK.maInset))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Elrejti a kártyát")
    }
}

private extension View {
    @ViewBuilder func tanulasRest() -> some View {
        if VKLook.current.atlas {
            frame(maxWidth: .infinity, alignment: .leading)
                .atCard(VKLook.current.rich ? .calm : .tinted(AT.sea)) {
                    if VKLook.current.rich { MaPlate.tanulas } else {
                    MaAtlasArt(icon: .target, ink: "ring-2", tint: AT.sea, size: 130)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).offset(x: 18, y: -6)
                    }
                }
        } else { tanulasPainted() }
    }
    func tanulasPainted() -> some View { self
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [VK.alvas.opacity(0.55), VK.regen.opacity(0.25), VK.ground.opacity(0.9)],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
                Image("kaja-ikon-target").resizable().scaledToFit().frame(width: 130, height: 130)
                    .rotationEffect(.degrees(-8)).shadow(color: VK.alvas.opacity(0.5), radius: 30)
                    .offset(x: 30, y: 26).accessibilityHidden(true)
            }
            .background(VK.ground)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
    }
}

extension MaTanulasScene {
    private var week: some View {
        HStack(spacing: 8) {
            ForEach(Array(["H", "K", "Sz", "Cs", "P", "Sz", "V"].enumerated()), id: \.offset) { i, d in
                VStack(spacing: 6) {
                    Circle().fill(i < card.usableDays ? VK.better : VK.track).frame(width: 14, height: 14)
                        .shadow(color: i < card.usableDays ? VK.better.opacity(0.7) : .clear, radius: 6)
                    Text(d).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.usableDays) jó nap a hétből")
    }
}
