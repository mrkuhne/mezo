import SwiftUI
import BoopCore
import BoopDesign

// The glass panels of the Tengerszem Edzés page (`mezo-r36n9.432`, round 2): A heted, Sport a héten, Izmok terhelése and
// Tovább. Pure views over the room's model; every act is one of `EdzesFulActions`. Terem = stone, sport = dusk.

private let tsEdzesTile = RoundedRectangle(cornerRadius: TS.rInner, style: .continuous)

// MARK: - A heted

/// Kardió and Izom as two inner glass tiles side by side — the verdict word, the big number and the band the past weeks
/// set as a soft track with a white knob where this week's load sits — then the week's sport in its own panel.
/// Stacked at the largest text sizes.
struct TSEdzesHeted: View {
    let loads: [EdzesFulLoad]
    let sport: EdzesFulSport
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSPanel {
                VStack(alignment: .leading, spacing: 10) {
                    // The week scope as a tiny chip, not a heading; each tile's VoiceOver label carries it too.
                    TSBadge("hét", tint: TS.ink2).accessibilityHidden(true)
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: 10))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
                    layout {
                        ForEach(loads) { l in tile(l) }
                    }
                }
            }
            sportPanel
        }
    }

    /// The gauge's tint and, outside the band, the topic mark (heart for cardio, the lifter for muscle).
    private func look(_ l: EdzesFulLoad) -> (tint: Color, mark: String?, markTint: Color) {
        let symbol = l.title.lowercased().hasPrefix("kardi") ? "heart" : "figure.strengthtraining.traditional"
        switch l.status {
        case .calibrating: return (TS.ink2, nil, TS.ink2)
        case .low: return (TS.ink2, symbol, TS.ink2)
        case .optimal: return (TS.sage, nil, TS.sageText)
        case .high: return (TS.blushText, symbol, TS.blushText)
        }
    }

    /// A gauge with the load inside and the optimal band as its lighter arc; the name under it.
    private func tile(_ l: EdzesFulLoad) -> some View {
        let v = look(l)
        return VStack(spacing: 8) {
            TSGauge(value: Double(l.value), range: 0...Double(max(1, l.top)),
                    band: l.status == .calibrating ? nil : Double(l.low)...Double(max(l.low, l.high)),
                    tint: v.tint, size: 92, figure: "\(l.value)")
                .tsMark(v.mark, tint: v.markTint)
            Text(l.title).font(TSType.labelStrong).foregroundStyle(TS.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12).padding(.horizontal, 8)
        .tsGlass(in: tsEdzesTile, .inner)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A héten: \(l.accessibility)")
    }

    // MARK: sport

    private var sportPanel: some View {
        TSPanel(actionTitle: "Részletek", action: actions.openSport) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(sport.done)").font(TSType.number).foregroundStyle(TS.ink)
                            .contentTransition(.numericText())
                        if sport.planned > 0 {
                            Text("/ \(sport.planned)").font(TSType.label).foregroundStyle(TS.ink2)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(sportCount)
                    Spacer(minLength: 8)
                    TSRoundButton("plus", label: "Rögzítés", action: actions.logSport)
                        .accessibilityHint("Egy sportalkalom rögzítése")
                }
                if sport.rows.isEmpty {
                    Text("Nincs tervezett sport").font(TSType.label).foregroundStyle(TS.ink2)
                } else {
                    VStack(spacing: 8) { ForEach(sport.rows.prefix(3)) { row($0) } }
                    if sport.rows.count > 3 {
                        Text("+\(sport.rows.count - 3)").font(TSType.small).foregroundStyle(TS.ink2)
                            .accessibilityLabel("További \(sport.rows.count - 3) alkalom a Részletekben")
                    }
                }
            }
        }
    }

    private var sportCount: String {
        sport.planned > 0
            ? "Sport a héten: \(sport.done) megvolt a \(sport.planned) tervezett alkalomból"
            : "Sport a héten: \(sport.done) alkalom"
    }

    /// The planned state is the empty circle already: only the real data (the minutes, the effort) stays as text.
    private func detail(_ r: EdzesFulSport.Row) -> String? {
        guard var d = r.detail else { return nil }
        if !r.done, d.lowercased().hasPrefix("tervezett") {
            d = String(d.dropFirst("tervezett".count)).trimmingCharacters(in: CharacterSet(charactersIn: ", "))
        }
        return d.isEmpty ? nil : d
    }

    /// A picker row on inner glass; a done session sits on the sage wash.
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
                    if let detail = detail(r) { Text(detail).font(TSType.small).foregroundStyle(TS.ink2) }
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            Text(r.when).font(TSType.small).foregroundStyle(TS.ink2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: tsEdzesTile, .inner)
        .overlay { if r.done { tsEdzesTile.fill(TS.sageSoft) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([r.name, r.when, r.detail, r.done ? "megvolt" : nil].compactMap { $0 }.joined(separator: ", "))
    }
}

/// The reference's slider look: a thin soft track, the optimal band as a sage stretch of it, and a white knob where
/// this week's value sits. Drawn only; the tile around it speaks the values.
struct TSEdzesBandTrack: View {
    let value: Int
    let low: Int
    let high: Int
    let top: Int
    let showBand: Bool

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let t = CGFloat(max(1, top))
            let at: (Int) -> CGFloat = { v in w * min(max(CGFloat(v) / t, 0), 1) }
            ZStack(alignment: .leading) {
                Capsule().fill(TS.track).frame(height: 6)
                if showBand {
                    Capsule().fill(TS.sage.opacity(0.42))
                        .frame(width: max(6, at(high) - at(low)), height: 6)
                        .offset(x: min(at(low), max(w - 6, 0)))
                }
                Circle().fill(Color.white)
                    .frame(width: 20, height: 20)
                    .shadow(color: Color.black.opacity(0.18), radius: 4, y: 1)
                    .overlay { Circle().strokeBorder(TS.sage.opacity(0.45), lineWidth: 1) }
                    .offset(x: min(max(at(value) - 10, 0), max(w - 20, 0)))
            }
            .frame(height: 20, alignment: .leading)
        }
        .frame(height: 20)
        .accessibilityHidden(true)
    }
}

// MARK: - Izmok terhelése

/// The eight muscle groups, one inner glass row each: the unisex muscle mark (terem and sport as its two waters, as
/// before), the group's name, how used up it is now, and the level — terem first, then sport, the rested part dry.
struct TSEdzesIzmok: View {
    let muscles: [EdzesFulMuscle]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TSPanel {
            if muscles.isEmpty {
                TSEmpty("Még nincs terhelés")
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    legend
                    VStack(spacing: 8) {
                        ForEach(Array(muscles.enumerated()), id: \.element.id) { i, m in row(m, seed: i) }
                    }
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
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: tsEdzesTile, .inner)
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

/// The deep dive: the running mezociklus (or the panel that builds one — unless the glance already is it), then
/// Egyedi edzés, Egyedi sport and Terem-beállítások as picker rows.
struct TSEdzesTovabb: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            if let mezo = model.mezo {
                TSEdzesMezoCard(mezo: mezo, onOpen: actions.openMezo)
            } else if !model.tsBuildInGlance {
                buildCard
            }
            TSPanel {
                VStack(spacing: 8) {
                    nav(icon: "dumbbell", title: "Egyedi edzés",
                        hint: "Megnyitja a saját edzéseidet: indítás, szerkesztés, új", action: actions.customWorkout)
                    nav(icon: "figure.run", title: "Egyedi sport",
                        hint: "Megnyitja a sport rögzítését", action: actions.customSport)
                    nav(icon: "slider.horizontal.3", title: "Terem-beállítások",
                        hint: "Megnyitja, mi van a termedben", action: actions.openSettings)
                }
            }
        }
    }

    private func nav(icon: String, title: String, hint: String, action: @escaping () -> Void) -> some View {
        TSRow(icon: icon, tint: TS.stoneText, title: title, action: action)
            .padding(.horizontal, 12)
            .tsGlass(in: tsEdzesTile, .inner)
            .accessibilityHint(hint)
    }

    private var buildCard: some View {
        TSPanel {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 14) {
                    TSIllustration(.leaf, radius: 18).frame(width: 72, height: 72)
                    Text(TSEdzesCopy.buildTitle).font(.title3.bold()).foregroundStyle(TS.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                TSButton(TSEdzesCopy.buildButton, icon: "plus", action: actions.buildOrStart)
                    .accessibilityHint(TSEdzesCopy.buildHint)
            }
        }
    }
}

/// The running mezociklus: one glass panel that opens the list — title, split and dates, week x of n, and one soft
/// bar per week (the current one lit with its phase name, the past ones half, the rest week dashed, the future dry).
struct TSEdzesMezoCard: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            TSPanel {
                VStack(alignment: .leading, spacing: 14) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 8) {
                            heading
                            Spacer(minLength: 8)
                            weekText
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            heading
                            weekText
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

    private var heading: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(mezo.title).font(.title3.bold()).foregroundStyle(TS.ink)
                .multilineTextAlignment(.leading)
            let meta = [mezo.split].compactMap { $0 }.filter { !$0.isEmpty }
            if !meta.isEmpty {
                Text(meta.joined(separator: " · ")).font(TSType.small).foregroundStyle(TS.ink2)
                    .multilineTextAlignment(.leading)
            }
        }
    }

    private var weekText: some View {
        Text("\(mezo.week) / \(mezo.weeks)").font(TSType.labelStrong).monospacedDigit().foregroundStyle(TS.ink2)
    }
}

/// One soft bar per week of the block, height = the week's planned load.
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
        let shape = Capsule()
        if n == mezo.week {
            shape.fill(TS.sage)
        } else if deload {
            shape.strokeBorder(TS.ink3, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
        } else if n < mezo.week {
            shape.fill(TS.sage.opacity(0.32))
        } else {
            shape.fill(TS.track)
        }
    }
}
