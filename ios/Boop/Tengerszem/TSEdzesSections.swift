import SwiftUI
import BoopCore
import BoopDesign

// The open ground of the Tengerszem Edzés page (`mezo-r36n9.432`): A heted, Izmok terhelése and Tovább. Pure views
// over the room's model; every act is one of `EdzesFulActions`. Terem = stone, sport = dusk, everywhere on the page.

// MARK: - A heted

/// Kardió and Izom as two tarns side by side — this week's load against the band the past weeks set, the band a ring
/// of mist — and the week's sport under them with Részletek and Rögzítés. Stacked at the largest text sizes.
struct TSEdzesHeted: View {
    let loads: [EdzesFulLoad]
    let sport: EdzesFulSport
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSWaterline()
            TSSectionHead("A heted")
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: TS.gapL))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            layout {
                ForEach(Array(loads.enumerated()), id: \.element.id) { i, l in
                    tarn(l, seed: 0.6 + Double(i) * 1.9)
                }
            }
            sportBlock.padding(.top, 10)
        }
    }

    private func status(_ l: EdzesFulLoad) -> (String, Color) {
        switch l.status {
        case .calibrating: ("Tanulom", TS.ink2)
        case .low: ("Alacsony", TS.ink2)
        case .optimal: ("Optimális", TS.sageText)
        case .high: ("Magas", TS.blushText)
        }
    }

    private func tarn(_ l: EdzesFulLoad, seed: Double) -> some View {
        let (word, color) = status(l)
        let top = Double(max(1, l.top))
        let depth: (Int) -> CGFloat = { v in CGFloat(1 - min(max(Double(v) / top, 0), 1)) }
        return VStack(spacing: 8) {
            Text("\(l.title) terhelés").tsEyebrow(TS.ink2)
            Text(word).font(TSType.section).foregroundStyle(color)
            TSDepthGauge(value: Double(l.value) / top, tint: TS.stone, seed: seed, size: 136) {
                ZStack {
                    if l.status != .calibrating {
                        // the optimal band: a ring of mist between its two depth lines
                        let band = TSEdzesBand(outer: depth(l.high), inner: depth(l.low), seed: seed)
                        band.fill(TS.sage.opacity(0.22), style: FillStyle(eoFill: true))
                        band.stroke(TS.sageText.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    }
                    Text("\(l.value)").font(TSType.number).foregroundStyle(TS.ink)
                        .contentTransition(.numericText())
                }
            }
            Text(l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                .font(TSType.small).foregroundStyle(TS.ink2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    // MARK: sport

    private var sportBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) {
                    sportEyebrow
                    Spacer(minLength: 8)
                    detailsLink
                }
                VStack(alignment: .leading, spacing: 0) {
                    sportEyebrow
                    detailsLink
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(sport.done)").font(TSType.number).foregroundStyle(TS.ink).contentTransition(.numericText())
                Text(sport.planned > 0 ? "/ \(sport.planned) alkalom" : "alkalom").font(TSType.label).foregroundStyle(TS.ink2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sportCount)
            if sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(TSType.label).foregroundStyle(TS.ink2)
            } else {
                VStack(spacing: 0) { ForEach(sport.rows.prefix(3)) { row($0) } }
                if sport.rows.count > 3 {
                    Text("További \(sport.rows.count - 3) alkalom a Részletekben.")
                        .font(TSType.small).foregroundStyle(TS.ink2)
                }
            }
            TSButton("Rögzítés", kind: .secondary, icon: "plus", action: actions.logSport)
                .accessibilityHint("Egy sportalkalom rögzítése")
                .padding(.top, 4)
        }
    }

    private var sportEyebrow: some View {
        Text("Sport a héten").tsEyebrow(TS.ink2).accessibilityAddTraits(.isHeader)
    }

    private var detailsLink: some View {
        Button(action: actions.openSport) {
            HStack(spacing: 4) {
                Text("Részletek").font(TSType.labelStrong)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).accessibilityHidden(true)
            }
            .foregroundStyle(TS.sageText)
            .frame(minHeight: TS.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel("Részletek")
        .accessibilityHint("Megnyitja a sport oldalát: a hét, a napló és a terv")
    }

    private var sportCount: String {
        sport.planned > 0
            ? "Sport a héten: \(sport.done) megvolt a \(sport.planned) tervezett alkalomból"
            : "Sport a héten: \(sport.done) alkalom"
    }

    private func row(_ r: EdzesFulSport.Row) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: r.done ? "checkmark.circle.fill" : "circle").font(.body)
                    .foregroundStyle(r.done ? TS.sageText : TS.ink3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.name).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                    if let detail = r.detail { Text(detail).font(TSType.small).foregroundStyle(TS.ink2) }
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            Text(r.when).font(TSType.small).foregroundStyle(TS.ink2)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([r.name, r.when, r.detail, r.done ? "megvolt" : nil].compactMap { $0 }.joined(separator: ", "))
    }
}

/// The ring between two depth lines of a tarn (filled even-odd): the optimal band on a `TSDepthGauge`.
struct TSEdzesBand: Shape {
    var outer: CGFloat
    var inner: CGFloat
    var seed: Double

    func path(in rect: CGRect) -> Path {
        var p = TSContour(inset: outer, seed: seed).path(in: rect)
        p.addPath(TSContour(inset: inner, seed: seed).path(in: rect))
        return p
    }
}

// MARK: - Izmok terhelése

/// The eight muscle groups, one row each: the unisex muscle mark (terem and sport as its two waters, as before), the
/// group's name, how used up it is now, and the level — terem water first, then sport, the rested part dry.
struct TSEdzesIzmok: View {
    let muscles: [EdzesFulMuscle]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSWaterline()
            TSSectionHead("Izmok terhelése")
            if muscles.isEmpty {
                TSEmpty("Ezen a héten még nincs terhelés",
                        line: "Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
            } else {
                legend
                VStack(spacing: 14) {
                    ForEach(Array(muscles.enumerated()), id: \.element.id) { i, m in row(m, seed: i) }
                }
            }
        }
    }

    private var legend: some View {
        HStack(spacing: 16) {
            key("terem", TS.stone)
            key("sport", TS.dusk)
        }
        .accessibilityHidden(true)
    }

    private func key(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 6)
            Text(title).font(TSType.small).foregroundStyle(TS.ink2)
        }
    }

    private func row(_ m: EdzesFulMuscle, seed: Int) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let gymPart = Double(m.gymShare) / Double(total)
        let pct = Int((min(m.level, 1) * 100).rounded())
        let split: String = m.gymShare + m.sportShare > 0 ? "terem \(m.gymShare) %, sport \(m.sportShare) %" : ""
        return HStack(spacing: 14) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: TS.stone, second: TS.dusk, firstShare: gymPart, crop: true)
                .frame(width: 38, height: 38)
                .padding(5)
                .background { TSPebble(seed: seed).fill(TS.well) }
            VStack(alignment: .leading, spacing: 7) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                layout {
                    Text(m.name).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                    Text("\(pct) %").font(TSType.labelStrong).monospacedDigit().foregroundStyle(TS.ink2)
                        .contentTransition(.numericText())
                }
                TSEdzesSplitLevel(level: m.level, gymPart: gymPart, hasSport: m.sportShare > 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
        .accessibilityValue(split)
    }
}

/// A `TSLevel` with the terem water drawn over its start: the used-up part is terem (stone) then sport (dusk), the
/// rested part the dry track — the shipped ten-pill bar's split, as water.
struct TSEdzesSplitLevel: View {
    let level: Double
    let gymPart: Double
    let hasSport: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TSLevel(level, tint: hasSport ? TS.dusk : TS.stone, height: 8)
            .overlay(alignment: .leading) {
                if hasSport, gymPart > 0, level > 0 {
                    GeometryReader { g in
                        Capsule().fill(TS.stone)
                            .frame(width: max(8, g.size.width * CGFloat(min(max(level, 0), 1) * gymPart)), height: 8)
                    }
                    .animation(still ? nil : TSMotion.component, value: level)
                }
            }
    }
}

// MARK: - Tovább

/// The deep dive: the running mezociklus (or the card that builds one — unless the glance already is it), then
/// Egyedi edzés, Egyedi sport and Terem-beállítások as rows.
struct TSEdzesTovabb: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSWaterline()
            TSSectionHead("Tovább")
            if let mezo = model.mezo {
                TSEdzesMezoCard(mezo: mezo, onOpen: actions.openMezo)
            } else if !model.tsBuildInGlance {
                buildCard
            }
            VStack(spacing: 0) {
                TSRow(icon: "dumbbell", tint: TS.stoneText, title: "Egyedi edzés",
                      sub: "Egy saját edzésed, a blokkon kívül.", action: actions.customWorkout)
                    .accessibilityHint("Megnyitja a saját edzéseidet: indítás, szerkesztés, új")
                hairline
                TSRow(icon: "figure.run", tint: TS.stoneText, title: "Egyedi sport",
                      sub: "Futás, röplabda, bármi, amit mozogtál.", action: actions.customSport)
                    .accessibilityHint("Megnyitja a sport rögzítését")
                hairline
                TSRow(icon: "slider.horizontal.3", tint: TS.stoneText, title: "Terem-beállítások",
                      sub: "Mi van a termedben", action: actions.openSettings)
                    .accessibilityHint("Megnyitja, mi van a termedben")
            }
        }
    }

    private var hairline: some View {
        Rectangle().fill(TS.hairline).frame(height: 1).padding(.leading, 50).accessibilityHidden(true)
    }

    private var buildCard: some View {
        TSCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    TSEdzesGlyph(icon: "calendar.badge.plus")
                    Text("Mezociklus").tsEyebrow(TS.ink2)
                }
                .accessibilityElement(children: .combine)
                Text(TSEdzesCopy.buildTitle).font(TSType.section).foregroundStyle(TS.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(TSEdzesCopy.buildLine).font(TSType.label).foregroundStyle(TS.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                TSButton(TSEdzesCopy.buildButton, kind: .secondary, icon: "plus", action: actions.buildOrStart)
                    .accessibilityHint(TSEdzesCopy.buildHint)
            }
        }
    }
}

/// The running mezociklus: one card that opens the list — title, split and dates, week x of n, and one bar per week
/// (the current one lit with its phase name, the past ones half, the rest week dashed, the future dry).
struct TSEdzesMezoCard: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            TSCard {
                VStack(alignment: .leading, spacing: 14) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("Mezociklus").tsEyebrow(TS.ink2)
                            Spacer(minLength: 8)
                            weekText
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Mezociklus").tsEyebrow(TS.ink2)
                            weekText
                        }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(mezo.title).font(TSType.section).foregroundStyle(TS.ink)
                            .multilineTextAlignment(.leading)
                        let meta = [mezo.split, mezo.dateText].compactMap { $0 }.filter { !$0.isEmpty }
                        if !meta.isEmpty {
                            Text(meta.joined(separator: " · ")).font(TSType.small).foregroundStyle(TS.ink2)
                        }
                    }
                    TSEdzesWeekBars(mezo: mezo)
                }
            }
        }
        .buttonStyle(TSPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(mezo.title), \(mezo.week). hét a \(mezo.weeks)-ből. \(mezo.phases[safe: mezo.week - 1] ?? "")")
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }

    private var weekText: some View {
        Text("\(mezo.week). hét / \(mezo.weeks)").font(TSType.labelStrong).monospacedDigit().foregroundStyle(TS.ink2)
    }
}

/// One bar per week of the block, height = the week's planned load.
struct TSEdzesWeekBars: View {
    let mezo: EdzesFulMezo

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(mezo.loads.enumerated()), id: \.offset) { i, load in
                let n = i + 1
                let current = n == mezo.week
                VStack(spacing: 6) {
                    GeometryReader { g in
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            bar(n: n, deload: mezo.phases[safe: i] == "Pihenőhét")
                                .frame(height: max(10, g.size.height * CGFloat(min(max(load, 0), 1))))
                        }
                    }
                    Text(current ? (mezo.phases[safe: i] ?? "\(n).") : "\(n).")
                        .font(current ? TSType.eyebrow : TSType.eyebrow.weight(.regular))
                        .foregroundStyle(current ? TS.ink : TS.ink3)
                        .lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 86)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func bar(n: Int, deload: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        if n == mezo.week {
            shape.fill(TS.stone)
        } else if deload {
            shape.strokeBorder(TS.ink3, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
        } else if n < mezo.week {
            shape.fill(TS.stone.opacity(0.42))
        } else {
            shape.fill(TS.track)
        }
    }
}
