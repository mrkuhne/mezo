import SwiftUI
import BoopCore
import BoopDesign

// The parts of the Étel page in Porcelán (mezo-r36n9.438): quality ticks, the net-energy scale, the estimated glucose
// day, goal and factor rows, the weekly-menu doors, the hour grid and the background-capture cards.

extension PCHue {
    /// A value past its limit (a warm red, never shouting).
    static let petelAlert = PCHue(strong: PC.worse, soft: PC.worse.opacity(0.14), text: PC.worse)
}

// MARK: - Readings

/// A short row of ticks filled to a fraction.
struct PEtelTicks: View {
    let fraction: Double
    var color: Color = PC.recovery
    var count = 22
    var body: some View {
        let on = min(max(fraction, 0), 1) * Double(count)
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(Double(i) < on ? color : PC.ink3.opacity(0.2)).frame(height: 10)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Net energy on a −1500…+1500 scale: cool for a deficit, warm for a surplus, a bead where the day stands.
struct PEtelNetScale: View {
    let net: Double
    @Environment(\.pcSkin) private var skin
    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                let x = (min(max(net, -1500), 1500) + 1500) / 3000 * w
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [PC.cool, skin.tile, PC.warm], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 10)
                        .overlay(Capsule().strokeBorder(PC.hairline, lineWidth: 1))
                    Circle().fill(skin.tile).frame(width: 20, height: 20)
                        .overlay(Circle().strokeBorder(PC.ink3, lineWidth: 2))
                        .shadow(color: PC.shade(0.2), radius: 3, y: 2)
                        .offset(x: x - 10)
                }
                .frame(height: 20)
            }
            .frame(height: 20)
            HStack {
                ForEach(["−1500", "−750", "0", "+750", "+1500"], id: \.self) { t in
                    Text(t).font(.system(.caption2, design: .rounded)).monospacedDigit().foregroundStyle(PC.ink2)
                    if t != "+1500" { Spacer() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A day's meal score as a small soft disc: „–" when there is none.
struct PEtelScoreBadge: View {
    let score: Int?
    var size: CGFloat = 30
    private var hue: PCHue {
        guard let s = score else { return .neutral }
        return s >= 65 ? .recovery : (s >= 45 ? .food : .load)
    }
    var body: some View {
        Text(score.map(String.init) ?? "–").font(PCFont.number(size * 0.42, .semibold, relativeTo: .footnote))
            .foregroundStyle(hue.text).frame(width: size, height: size)
            .background(Circle().fill(hue.soft))
            .accessibilityHidden(true)
    }
}

// MARK: - Glucose day

/// The estimated glucose day line on the porcelain: the same curve function as the shipping page, a groove of hours,
/// a bead per meal (tap = that meal), the now line while the day is today.
struct PEtelGlucoseCurve: View {
    @Environment(\.pcSkin) private var skin
    let meals: [KVMeal]
    let from: Double
    let to: Double
    let now: Double
    var onMeal: (UUID) -> Void = { _ in }

    private func color(_ level: GlucoseLevel) -> Color {
        switch level { case .low: PC.recovery; case .mid: PC.carbs; case .high: PC.load }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height - 22
            let end = max(from, min(now, to))
            let values = glucoseDayCurve(meals: meals.map { (at: $0.hour, band: $0.glucose) }, from: from, to: end, step: 0.05)
            // a gap (unknown band) breaks the line: each run of known points is drawn on its own
            let pts: [CGPoint?] = values.enumerated().map { i, v in
                v.map { CGPoint(x: (Double(i) * 0.05 / (to - from)) * w, y: h - CGFloat($0) / 1.1 * (h - 8) - 4) }
            }
            let runs: [[CGPoint]] = pts.reduce(into: [[]]) { acc, p in
                if let p { acc[acc.count - 1].append(p) } else if !(acc.last?.isEmpty ?? true) { acc.append([]) }
            }.filter { $0.count > 1 }
            ZStack(alignment: .topLeading) {
                Path { p in p.move(to: CGPoint(x: 0, y: h - 4)); p.addLine(to: CGPoint(x: w, y: h - 4)) }
                    .stroke(PC.ink3.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                Path { p in
                    for run in runs {
                        guard let first = run.first, let last = run.last else { continue }
                        p.move(to: CGPoint(x: first.x, y: h - 4))
                        run.forEach { p.addLine(to: $0) }
                        p.addLine(to: CGPoint(x: last.x, y: h - 4)); p.closeSubpath()
                    }
                }
                .fill(LinearGradient(colors: [PC.load.opacity(0.30), PC.recovery.opacity(0.04)], startPoint: .top, endPoint: .bottom))
                Path { p in
                    for run in runs {
                        guard let first = run.first else { continue }
                        p.move(to: first); run.dropFirst().forEach { p.addLine(to: $0) }
                    }
                }
                .stroke(LinearGradient(colors: [PC.load, PC.carbs, PC.recovery], startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                ForEach(meals) { m in
                    let x = ((m.hour - from) / (to - from)) * w
                    Button { onMeal(m.id) } label: {
                        Circle().fill(m.glucose.map(color) ?? PC.ink3).frame(width: 12, height: 12)
                            .overlay(Circle().strokeBorder(skin.tile, lineWidth: 2))
                            .shadow(color: PC.shade(0.2), radius: 2, y: 1)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress(tick: false))
                    .accessibilityLabel("\(m.name), \(KVModel.time(m.hour)), vércukorhatás: \(m.glucose?.word ?? "nincs adat")")
                    .position(x: x, y: h - 4)
                }
                let nx = ((min(now, to) - from) / (to - from)) * w
                if now < to { Rectangle().fill(PC.coral.opacity(0.7)).frame(width: 1.5, height: h).position(x: nx, y: h / 2).accessibilityHidden(true) }
                ForEach([6, 10, 14, 18, 22], id: \.self) { hr in
                    Text("\(hr):00").font(.system(.caption2, design: .rounded)).monospacedDigit().foregroundStyle(PC.ink2)
                        .position(x: min(max((Double(hr) - from) / (to - from) * w, 16), w - 16), y: h + 13)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Becsült vércukorhatás a nap során, étkezésenként")
    }
}

// MARK: - Goals and factors

struct PEtelGoalRow: View {
    let goal: KVGoal
    var body: some View {
        let over = goal.kind == .limit && (goal.value ?? 0) > goal.goal
        let fraction = goal.goal > 0 ? min((goal.value ?? 0) / goal.goal, 1) : 0
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(goal.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                if goal.own { Text("saját cél").font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText) }
                Spacer(minLength: 8)
                if let v = goal.value {
                    Text("\(fmt(v)) / \(fmt(goal.goal)) \(goal.unit)").font(.system(.footnote, design: .rounded)).monospacedDigit()
                        .foregroundStyle(over ? PC.worse : PC.ink2)
                } else {
                    Text("nincs adat").font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
            }
            PCBar(fraction: fraction, hue: hue(over: over), height: 7)
        }
        .accessibilityElement(children: .combine)
    }

    private func hue(over: Bool) -> PCHue {
        if over { return .petelAlert }
        if goal.kind == .limit { return .neutral }
        switch goal.key {
        case "protein": return .protein
        case "carbs": return .carbs
        case "fat": return .fat
        default: return .food
        }
    }

    private func fmt(_ v: Double) -> String {
        v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded()))
    }
}

/// One quality factor on the shelf: glyph, name, a small bar and the points; a factor without data stays listed.
struct PEtelFactorRow: View {
    let factor: KVFactor

    private var hue: PCHue { factor.points < 0 ? .petelAlert : (factor.isLimit ? .neutral : .recovery) }
    private var fraction: Double { factor.max > 0 ? min(abs(factor.points) / factor.max, 1) : 0 }
    private var rounded: String {
        let v = factor.points.rounded()
        return v > 0 ? "+\(Int(v))" : (v < 0 ? "−\(Int(abs(v)))" : "0")
    }

    var body: some View {
        PCShelfRow(symbol: factor.icon, hue: hue, title: factor.name, opens: true) {
            HStack(spacing: 8) {
                if factor.hasData { PCBar(fraction: fraction, hue: hue, height: 6).frame(width: 48) }
                Text(factor.hasData ? rounded : "–").font(PCFont.number(16, .semibold, relativeTo: .subheadline))
                    .foregroundStyle(factor.points > 0 ? PC.better : (factor.points < 0 ? PC.worse : PC.ink3))
                    .lineLimit(1).fixedSize()
                    .frame(minWidth: 30, alignment: .trailing)
            }
        }
        .opacity(factor.hasData ? 1 : 0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(factor.hasData ? "\(factor.name), \(rounded) pont" : "\(factor.name), nincs adat")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - The week: menu and shopping list

struct PEtelWeekDoors: View {
    let menu: EvadMenuStore
    let onOpen: (KajaRoot.Week) -> Void

    var body: some View {
        PCTray {
            Button { onOpen(.menu) } label: {
                PCShelfRow(symbol: "calendar", hue: .food, title: "Heti menü", opens: true) {
                    PCSymbol(statusSymbol).font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(statusHue.text).accessibilityHidden(true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Heti menü, \(menuLine)")
            }
            .buttonStyle(PCPress(tick: false))
            if let l = menu.list {
                let live = l.items.filter { !$0.removed }
                PCRule(inset: 66)
                Button { onOpen(.list) } label: {
                    PCShelfRow(symbol: "cart.fill", hue: .food, title: "Bevásárlólista", opens: true) {
                        if !live.isEmpty {
                            Text("\(live.count(where: \.checked)) / \(live.count)").font(PCFont.number(16, .semibold, relativeTo: .subheadline))
                                .foregroundStyle(PC.ink).lineLimit(1).fixedSize()
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Bevásárlólista, " + (live.isEmpty ? "még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban"))
                }
                .buttonStyle(PCPress(tick: false))
            }
        }
    }

    /// The menu's state as one glyph: approved, waiting for a look, still empty, loading or failed.
    private var statusSymbol: String {
        guard let w = menu.week else { return menu.menuProblem == nil ? "ellipsis" : "exclamationmark.triangle" }
        return switch w.status {
        case "seeding": "square.and.pencil"
        case "none": "plus.circle"
        case "proposed": "hourglass"
        default: "checkmark.circle.fill"
        }
    }

    private var statusHue: PCHue {
        guard let w = menu.week else { return menu.menuProblem == nil ? .neutral : .load }
        return switch w.status {
        case "proposed": .food
        case "none", "seeding": .neutral
        default: .recovery
        }
    }

    private var menuLine: String {
        guard let w = menu.week else { return menu.menuProblem == nil ? "töltöm" : "most nem tudom betölteni" }
        let when = menu.showsNextWeek ? "jövő hét" : "e hét"
        return switch w.status {
        case "seeding": "válaszd ki a recepteket hozzá"
        case "none": when + ", még nincs menü"
        case "proposed": when + ", jóváhagyásra vár"
        default: when + ", jóváhagyva"
        }
    }
}

// MARK: - The day on its hours

/// The whole day on an hour grid: a „+" on every hour, each meal at its time. At accessibility sizes the fixed grid
/// becomes the meals as rows plus one „Étkezés rögzítése órára" menu, so nothing is lost.
struct PEtelDayGrid: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The grid's own width: below 380 pt (every iPhone but the widest) or above the default text size a meal card takes two
    /// lines for its kcal and macros, and the hours grow so back-to-back meals never overlap (mezo-r36n9.421.5).
    @State private var width: CGFloat = 400
    private var twoLine: Bool { width < 380 || typeSize > .large }
    private var hourHeight: CGFloat { twoLine ? 72 : 58 }
    private let from = 6, to = 23
    private let cardInset: CGFloat = 96

    var body: some View {
        if typeSize.isAccessibilitySize { list } else { grid }
    }

    // MARK: Large type: rows

    private var list: some View {
        PCTray {
            ForEach(Array(model.meals.enumerated()), id: \.element.id) { i, m in
                if i > 0 { PCRule(inset: 66) }
                Button { onMeal(m.id) } label: {
                    PCShelfRow(symbol: m.icon, hue: .food, title: m.name,
                               line: "\(KVModel.time(m.hour)) · \(m.kcal) kcal · fehérje \(m.p) g · szénhidrát \(m.c) g · zsír \(m.f) g",
                               opens: true) {
                        PEtelScoreBadge(score: m.score)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(PEtelDayGrid.spoken(m))
                }
                .buttonStyle(PCPress(tick: false))
            }
            if !model.meals.isEmpty { PCRule(inset: 18) }
            Menu {
                ForEach(from..<to, id: \.self) { h in
                    Button(String(format: "%02d:00", h)) { onAdd(h) }
                }
            } label: {
                PCShelfRow(symbol: "plus", hue: .action, title: "Étkezés rögzítése órára")
            }
        }
    }

    // MARK: The grid

    private var grid: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(from..<to, id: \.self) { h in
                    HStack(spacing: 4) {
                        Text(String(format: "%02d:00", h)).font(.system(.caption, design: .rounded)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .foregroundStyle(PC.ink3).frame(width: 44, alignment: .leading)
                        Button { onAdd(h) } label: {
                            Image(systemName: "plus").font(.system(size: 11, weight: .bold)).foregroundStyle(PC.actionText)
                                .frame(width: 26, height: 26).background(Circle().fill(PC.actionSoft))
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress())
                        .accessibilityLabel("Étkezés rögzítése \(h) órára")
                        Rectangle().fill(PC.hairline).frame(height: 1)
                    }
                    .frame(height: hourHeight, alignment: .top)
                }
            }
            if let now = model.nowHour, now >= Double(from), now < Double(to) {
                HStack(spacing: 0) {
                    Circle().fill(PC.coral).frame(width: 7, height: 7)
                    Rectangle().fill(PC.coral).frame(height: 1.5)
                }
                .padding(.leading, 44)
                .offset(y: y(now) + 22 - 3.5)
                .accessibilityHidden(true)
            }
            ForEach(model.meals) { m in
                Button { onMeal(m.id) } label: { mealCard(m) }
                    .buttonStyle(PCPress(tick: false))
                    .padding(.leading, cardInset).offset(y: y(m.hour) + 14)
            }
        }
        .padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 44)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background { PCRaised() }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func y(_ hour: Double) -> CGFloat { CGFloat(min(max(hour, Double(from)), Double(to) - 0.5) - Double(from)) * hourHeight }

    private func mealCard(_ m: KVMeal) -> some View {
        HStack(spacing: 8) {
            PCGlyphSeat(m.icon, hue: .food, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(m.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                // the meal's kcal and its three macros in grams, each by its own icon in its own hue (mezo-r36n9.421.5)
                // narrow screens and larger text: the macros move under the kcal (the hours grow with them)
                Group {
                    if twoLine {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(m.kcal) kcal").foregroundStyle(PC.ink2)
                            macros(m)
                        }
                    } else {
                        HStack(spacing: 5) {
                            Text("\(m.kcal) kcal").foregroundStyle(PC.ink2)
                            macros(m)
                        }
                    }
                }
                .font(.system(.caption2, design: .rounded).weight(.semibold))
                .lineLimit(1)
            }
            Spacer(minLength: 2)
            PEtelScoreBadge(score: m.score, size: 28)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background { PCRaised(radius: 16) }
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PEtelDayGrid.spoken(m))
        .accessibilityAddTraits(.isButton)
    }

    /// The three macros stay at the default size: at larger text they would not fit beside the score, and the
    /// spoken label carries them in full.
    private func macros(_ m: KVMeal) -> some View {
        HStack(spacing: 5) {
            PEtelMealMacro(symbol: "bolt.fill", grams: m.p, hue: .protein)
            PEtelMealMacro(symbol: "leaf.fill", grams: m.c, hue: .carbs)
            PEtelMealMacro(symbol: "drop.fill", grams: m.f, hue: .fat)
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    /// What a meal says to VoiceOver: time, name, energy, the three macros, the score.
    static func spoken(_ m: KVMeal) -> String {
        "\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória, fehérje \(m.p), szénhidrát \(m.c), zsír \(m.f) gramm"
            + (m.score.map { ", pontszám \($0)" } ?? "")
    }
}

/// One macro of a meal on the hour grid: its icon in its hue and the grams.
private struct PEtelMealMacro: View {
    let symbol: String
    let grams: Int
    let hue: PCHue
    var body: some View {
        // grams without the unit, as on the shipping card: the icon says which macro, the spoken label says gramm
        HStack(spacing: 1) {
            PCSymbol(symbol).foregroundStyle(hue.text)
            Text("\(grams)").monospacedDigit().foregroundStyle(PC.ink2)
        }
        .fixedSize()
    }
}

// MARK: - Background captures

/// Captures Atlas is still working on, or has finished and waits for one look; or kept on the phone while there is no
/// net. Same states, buttons and the discard confirmation as the shipping job cards.
struct PEtelJobCards: View {
    let cards: [PendingDraft]
    let online: Bool
    let onAction: (PendingCardAction, PendingDraft) -> Void
    @State private var discarding: PendingDraft?

    var body: some View {
        VStack(spacing: PC.gap) {
            ForEach(cards) { card in
                PEtelJobCard(card: card, online: online, onAction: { action in
                    if action == .discard { discarding = card } else { onAction(action, card) }
                })
            }
        }
        .confirmationDialog("Biztosan elveted? A kártya és a fotó véglegesen törlődik.",
                            isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
                            titleVisibility: .visible) {
            Button("Elvetem", role: .destructive) { if let c = discarding { onAction(.discard, c) }; discarding = nil }
            Button("Mégsem", role: .cancel) { discarding = nil }
        }
    }
}

private struct PEtelJobCard: View {
    let card: PendingDraft
    let online: Bool
    let onAction: (PendingCardAction) -> Void

    private var tint: PCHue? {
        switch card.state {
        case .ready: .recovery
        case .failed: .load
        default: nil
        }
    }

    var body: some View {
        PCTile(tint: tint) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    PCGlyphSeat(icon, hue: hue, size: 34)
                    Text(label).font(PCFont.bodyStrong).foregroundStyle(tint?.text ?? PC.ink2)
                        .accessibilityLabel(label + ". " + kajaJobLine(card, online: online))
                    Spacer(minLength: 8)
                    Text(card.capturedAt, format: .dateTime.hour().minute()).font(PCFont.footnote).foregroundStyle(PC.ink2)
                }
                Text(kajaJobTitle(card)).font(PCFont.group).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                // the explaining line stays only where something went wrong; otherwise it is spoken, not shown
                if case .failed = card.state {
                    Text(kajaJobLine(card, online: online)).font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                switch card.state {
                case .waiting:
                    if online { PEtelProgress() }
                case .ready:
                    HStack(spacing: 10) {
                        PCPrimaryButton("Megnézem", compact: true) { onAction(.edit) }
                        PCRoundButton("xmark", label: "Elvetem", size: 40) { onAction(.discard) }
                    }
                case .failed:
                    HStack(spacing: 10) {
                        PCPrimaryButton("Újra", compact: true) { onAction(.retry) }
                        PCRoundButton("xmark", label: "Elvetem", size: 40) { onAction(.discard) }
                    }
                case .photoWaiting:
                    PCPrimaryButton("Fotó feltöltése", compact: true) { onAction(.retryPhoto) }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var icon: String {
        switch card.state {
        case .waiting: online ? "sparkles" : "wifi.slash"
        case .ready: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle"
        case .photoWaiting: "photo"
        }
    }

    private var hue: PCHue {
        switch card.state {
        case .waiting: online ? .food : .neutral
        case .ready: .recovery
        case .failed: .load
        case .photoWaiting: .neutral
        }
    }

    private var label: String {
        switch card.state {
        case .waiting: online ? "Atlas elemzi" : "A telefonon van"
        case .ready: "Kész · jóváhagyásra vár"
        case .failed: "Nem sikerült"
        case .photoWaiting: "A fotó még a telefonon van"
        }
    }
}

/// A calm moving line while Atlas works; a still line under Reduce Motion.
private struct PEtelProgress: View {
    @Environment(\.pcSkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -0.4
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(skin.well)
                Capsule().fill(LinearGradient(colors: [PC.food0, PC.carbs, PC.food0], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * 0.4)
                    .offset(x: reduceMotion ? geo.size.width * 0.3 : geo.size.width * phase)
            }
        }
        .frame(height: 6).clipShape(Capsule())
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: false)) { phase = 1.0 }
        }
        .accessibilityHidden(true)
    }
}

private extension PC {
    /// The faded ends of the moving line.
    static var food0: Color { PC.carbs.opacity(0.05) }
}
