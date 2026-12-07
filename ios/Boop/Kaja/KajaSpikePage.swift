#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.288.8): the Kaja page, top to bottom in the owner's order. See KajaSpikeFixtures.

struct KajaSpikeRoot: View {
    let onClose: () -> Void
    @State private var sub: String?
    @State private var meal: KSMeal?
    @State private var factor: KSFactor?

    var body: some View {
        let asked = KajaSpike.asked ?? "page"
        let model = KSModel.make(locked: asked == "locked")
        ZStack {
            KajaSpikePage(model: model, onClose: onClose,
                          onOpen: { s in withAnimation(.smooth) { sub = s } },
                          onMeal: { m in withAnimation(.smooth) { meal = m } },
                          onFactor: { f in withAnimation(.smooth) { factor = f } })
            if let sub {
                Group {
                    switch sub {
                    case "search": KajaSpikeSearchPage { withAnimation(.smooth) { self.sub = nil } }
                    case "goals": KajaSpikeGoalsPage(model: model) { withAnimation(.smooth) { self.sub = nil } }
                    default: KajaSpikeScorePage(model: model) { withAnimation(.smooth) { self.sub = nil } }
                    }
                }
                .transition(.move(edge: .trailing)).zIndex(2)
            }
            if let factor {
                KajaSpikeFactorPage(factor: factor) { withAnimation(.smooth) { self.factor = nil } }
                    .transition(.move(edge: .trailing)).zIndex(3)
            }
            if let meal {
                KajaSpikeMealPage(meal: meal) { withAnimation(.smooth) { self.meal = nil } }
                    .transition(.move(edge: .trailing)).zIndex(3)
            }
        }
        .onAppear {
            if ["search", "goals", "score"].contains(asked) { sub = asked }
            if asked == "meal" { meal = model.meals[2] }
            if asked == "factor" { factor = model.factors[0] }
        }
    }
}

struct KajaSpikePage: View {
    let model: KSModel
    let onClose: () -> Void
    let onOpen: (String) -> Void
    let onMeal: (KSMeal) -> Void
    let onFactor: (KSFactor) -> Void
    @State private var grams = true

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VK.gap) {
                    KSHero(model: model, onClose: onClose, onScore: { onOpen("score") })
                    VStack(spacing: VK.gap) {
                        KSSmallCards(model: model)
                        KSSearchButton(onOpen: { onOpen("search") })
                        KSGoalsCard(model: model, onOpen: { onOpen("goals") }).ksTint(KajaHue.kaja.strong, at: .topTrailing, strength: 0.16)
                        KSMacroCard(model: model, grams: $grams).ksTint(VK.fat, at: .topLeading, strength: 0.16).ksTint(VK.protein, at: .bottomTrailing, strength: 0.14).id("mid")
                        KSNetEnergyCard(model: model).ksTint(VK.terheles, at: .bottomLeading, strength: 0.16).ksTint(VK.alvas, at: .topTrailing, strength: 0.14)
                        KSGlucoseCard(model: model).ksTint(VK.terheles2, at: .top, strength: 0.14)
                        if !model.factors.isEmpty {
                            VKSectionTitle("Minőségi tényezők").id("factors")
                            KSFactorList(factors: model.factors.sorted { abs($0.points) > abs($1.points) }, onTap: onFactor)
                        }
                        VKSectionTitle("Idővonal").id("bottom")
                        KSDayGrid(model: model, onMeal: onMeal)
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
            .task {
                guard let to = KajaSpike.scroll else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
        }
        .background(KajaSpike.ground.ignoresSafeArea())
    }
}

extension View {
    /// A soft wash of colour under a card's glass, from one corner (as S4 round 6).
    func ksTint(_ color: Color, at corner: UnitPoint = .topLeading, strength: Double = 0.22) -> some View {
        background(RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous)
            .fill(RadialGradient(colors: [color.opacity(strength), color.opacity(0)], center: corner, startRadius: 0, endRadius: 340)))
    }
}

// MARK: - Hero: back, title + date, calendar, week strip, the big ring

private struct KSHero: View {
    let model: KSModel
    let onClose: () -> Void
    let onScore: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                Button(action: onClose) {
                    Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                        .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                }.buttonStyle(.plain).accessibilityLabel("Vissza")
                VStack(alignment: .leading, spacing: 0) {
                    Text("Kaja").font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                    Text("Ma · december 10., csütörtök").font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer()
                Image(systemName: "calendar").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityLabel("Naptár")
            }
            .padding(.top, 6)
            KSWeekStrip(days: model.days)
            HStack(spacing: 26) {
                KSFork()
                KSDialRing(value: model.locked ? nil : model.score, word: "jó nap", hue: KajaHue.kaja, locked: model.locked)
                KSKnife()
            }
            .padding(.top, 14)
            .padding(.bottom, 4)
            .contentShape(Rectangle())
            .onTapGesture(perform: onScore)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Megnyitja, miből áll a pontszám")
            Group {
                if model.locked {
                    (Text("Rögzíts még ") + Text("\(model.kcalToUnlock) kcal").bold().foregroundStyle(VK.ink)
                     + Text("-t a mai pontszámhoz."))
                } else {
                    Text("Jó nap: a rost és a növények viszik. Vacsorára még kell kb. 60 g fehérje.")
                }
            }
            .font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center).padding(.horizontal, 24)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 26)
        .background { KSHeroPanel() }
    }
}

/// Spike-local lighting: deep olive → moss → teal (our own; becomes `VKHeroTone.kaja` in the build).
private struct KSHeroPanel: View {
    var body: some View {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous)
        return shape.fill(MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.45], [1, 0.55], [0, 1], [0.5, 1], [1, 1],
        ], colors: [c(0.22, 0.30, 0.08), c(0.16, 0.26, 0.10), c(0.08, 0.22, 0.22),
                    c(0.26, 0.34, 0.10), c(0.12, 0.19, 0.11), c(0.08, 0.16, 0.17),
                    c(0.10, 0.12, 0.07), c(0.08, 0.09, 0.08), c(0.07, 0.09, 0.10)]))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.clear, .white.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            .padding(.top, -400)
            .allowsHitTesting(false)
    }
}

/// Spike copy of S4's week strip (production uses S4's `VKWeekStrip`): the mark is the day's Kaja ring.
private struct KSWeekStrip: View {
    let days: [KSDay]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { d in
                VStack(spacing: 8) {
                    Text(d.letter).font(.caption.weight(.semibold)).foregroundStyle(d.isSelected ? VK.ink : VK.ink3)
                    Text(d.number).font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(d.isSelected ? VK.ink : VK.ink2)
                    ZStack {
                        Circle().stroke(VK.track, lineWidth: 4)
                        if let s = d.score {
                            Circle().trim(from: 0, to: Double(s) / 100)
                                .stroke(KajaHue.kaja.strong, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .shadow(color: KajaHue.kaja.strong.opacity(0.6), radius: 4)
                        } else if d.id <= 3 {
                            Image(systemName: "lock.fill").font(.system(size: 9, weight: .bold)).foregroundStyle(VK.ink3)
                        }
                    }
                    .frame(width: 30, height: 30)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background {
                    if d.isSelected {
                        RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.12))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 1))
                    }
                }
            }
        }
    }
}

// MARK: - Small cards: Minőség · Vércukorhatás

private struct KSSmallCards: View {
    let model: KSModel
    var body: some View {
        HStack(spacing: VK.gap) {
            small(icon: "rosette", title: "Minőség", value: model.locked ? nil : "Jó", sub: "8 jó tényező", fraction: 0.72)
            small(icon: "waveform.path.ecg", title: "Vércukorhatás", value: model.locked ? nil : "Közepes", sub: "1 várható kiugrás", fraction: 0.45)
        }
    }
    private func small(icon: String, title: String, value: String?, sub: String, fraction: Double) -> some View {
        VKCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                VKCardHead(icon: icon, title: title, arrow: false)
                if let value {
                    Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                    VKTickBar(fraction: fraction, hue: KajaHue.kaja.strong, count: 22)
                    Text(sub).font(.footnote).foregroundStyle(VK.ink3)
                } else {
                    Text("–").font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink3)
                    Text("zárva").font(.footnote).foregroundStyle(VK.ink3)
                }
            }
        }
    }
}

// MARK: - One search door: Receptek · Ételek · Kamra

private struct KSSearchButton: View {
    let onOpen: () -> Void
    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").font(.headline).foregroundStyle(KajaHue.kaja.light)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Receptek, ételek, kamra").font(.headline).foregroundStyle(VK.ink)
                    Text("12 recept · 34 étel · 8 a kamrában").font(.footnote).foregroundStyle(VK.ink3)
                }
                Spacer()
                Image(systemName: "barcode.viewfinder").font(.title3).foregroundStyle(VK.ink2)
            }
            .padding(16)
            .background { VKCardBackground(radius: 22) }
            .ksTint(KajaHue.kaja.strong, at: .leading, strength: 0.18)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Kaja-célok

private struct KSGoalsCard: View {
    let model: KSModel
    let onOpen: () -> Void
    var body: some View {
        let (met, of) = model.goalsMet
        Button(action: onOpen) {
            VKCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKCardHead(icon: "target", title: "Kaja-célok", trailing: "\(met) / \(of) teljesült")
                    group("Energia és makrók", model.goalsEnergy)
                    group("Érd el", Array(model.goalsTarget.prefix(2)), more: model.goalsTarget.count - 2)
                    group("Ne lépd túl", model.goalsLimit)
                }
            }
        }
        .buttonStyle(.plain)
    }
    private func group(_ title: String, _ goals: [KSGoal], more: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title.uppercased()).font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(VK.ink3)
                Spacer()
                if more > 0 { Text("+\(more) vitamin, ásványi anyag").font(.caption2).foregroundStyle(VK.ink3) }
            }
            ForEach(goals) { g in KSGoalBar(goal: g, compact: true) }
        }
    }
}

struct KSGoalBar: View {
    let goal: KSGoal
    var compact = false
    var body: some View {
        let over = goal.kind == .limit && (goal.value ?? 0) > goal.goal
        let fraction = min((goal.value ?? 0) / goal.goal, 1)
        let color: Color = goal.kind == .limit ? (over ? VK.worse : VK.ink2) : KajaHue.kaja.strong
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(goal.name).font(compact ? .footnote.weight(.medium) : .subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                if goal.own { Text("saját cél").font(.caption2.weight(.semibold)).foregroundStyle(KajaHue.kaja.light) }
                Spacer()
                if let v = goal.value {
                    Text("\(fmt(v)) / \(fmt(goal.goal)) \(goal.unit)").font(.footnote).monospacedDigit()
                        .foregroundStyle(over ? VK.worse : VK.ink2)
                } else {
                    Text("nincs adat").font(.footnote).foregroundStyle(VK.ink3)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    if goal.value != nil {
                        Capsule().fill(color).frame(width: max(geo.size.width * fraction, 4))
                            .shadow(color: color.opacity(0.5), radius: 4)
                    }
                    if goal.kind == .limit {
                        Rectangle().fill(.white.opacity(0.5)).frame(width: 1.5).offset(x: geo.size.width - 1.5)
                    }
                }
            }
            .frame(height: compact ? 5 : 7)
        }
        .accessibilityElement(children: .combine)
    }
    private func fmt(_ v: Double) -> String {
        v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded()))
    }
}

// MARK: - Makrók

private struct KSMacroCard: View {
    let model: KSModel
    @Binding var grams: Bool
    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Makrók").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    Spacer()
                    HStack(spacing: 0) {
                        seg("g", grams) { grams = true }
                        seg("%", !grams) { grams = false }
                    }
                    .padding(3).background(Capsule().fill(.white.opacity(0.08)))
                }
                HStack(alignment: .top, spacing: 14) {
                    col(model.fat, model.fatGoal, "Zsír", VK.fat, kcalPer: 9)
                    col(model.carbs, model.carbsGoal, "Szénhidrát", VK.carbs, kcalPer: 4)
                    col(model.protein, model.proteinGoal, "Fehérje", VK.protein, kcalPer: 4)
                }
            }
        }
    }
    private func seg(_ t: String, _ on: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(on ? VK.ink : VK.ink3)
                .frame(width: 40, height: 30).background(Capsule().fill(on ? .white.opacity(0.16) : .clear))
        }.buttonStyle(.plain)
    }
    private func col(_ v: Double, _ goal: Double, _ name: String, _ hue: Color, kcalPer: Double) -> some View {
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        return VStack(alignment: .leading, spacing: 10) {
            VKDots(fraction: v / goal, hue: hue, cols: 8, rows: 6)
            Text(grams ? "\(Int(v)) g" : "\(Int((v * kcalPer / max(total, 1) * 100).rounded())) %")
                .font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
            Text(name).font(.subheadline.weight(.medium)).foregroundStyle(hue)
            Text("cél \(Int(goal)) g").font(.caption).foregroundStyle(VK.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Nettó energia

private struct KSNetEnergyCard: View {
    let model: KSModel
    var body: some View {
        let net = model.eaten - (model.burned ?? 0)
        VKCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        VKNumber("\(net)", unit: "kcal")
                        Text("Nettó energia").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    Spacer()
                    HStack(spacing: 14) {
                        label("flame.fill", VK.terheles, model.burned.map(String.init) ?? "–", "égetett")
                        label("fork.knife", VK.fat, "\(model.eaten)", "evett")
                    }
                }
                KSNetScale(net: Double(net))
            }
        }
    }
    private func label(_ icon: String, _ c: Color, _ v: String, _ t: String) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.footnote.weight(.bold)).foregroundStyle(c)
                Text(v).font(.headline).monospacedDigit().foregroundStyle(VK.ink)
            }
            Text(t).font(.caption).foregroundStyle(VK.ink3)
        }
    }
}

private struct KSNetScale: View {
    let net: Double
    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                let x = (min(max(net, -1500), 1500) + 1500) / 3000 * w
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [VK.worse, VK.terheles, VK.terheles2, .white.opacity(0.85), VK.fat, VK.alvas],
                                                  startPoint: .leading, endPoint: .trailing))
                        .frame(height: 10)
                        .shadow(color: VK.fat.opacity(0.4), radius: 6)
                    Circle().fill(KajaSpike.ground).frame(width: 20, height: 20)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                        .offset(x: x - 10)
                }
                .frame(height: 20)
            }
            .frame(height: 20)
            HStack {
                ForEach(["−1500", "−750", "0", "+750", "+1500"], id: \.self) { t in
                    Text(t).font(.caption2).monospacedDigit().foregroundStyle(VK.ink3)
                    if t != "+1500" { Spacer() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Vércukorhatás day curve (estimated)

private struct KSGlucoseCard: View {
    let model: KSModel
    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VKCardHead(icon: "waveform.path.ecg", title: "Vércukorhatás ma", arrow: false)
                    Text("becsült").font(.caption2.weight(.bold)).foregroundStyle(VK.ink3)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().strokeBorder(VK.ink3, lineWidth: 1))
                }
                KSGlucoseCurve(meals: model.meals, from: 6, to: 22, now: 16.9)
                    .frame(height: 120)
                HStack(spacing: 14) {
                    legend(KajaHue.kaja.strong, "szépen simít")
                    legend(VK.terheles2, "szelídebb domb")
                    legend(VK.terheles, "megdobja")
                }
            }
        }
    }
    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption2).foregroundStyle(VK.ink3) }
    }
}

struct KSGlucoseCurve: View {
    let meals: [KSMeal]
    let from: Double
    let to: Double
    let now: Double
    var hourLabels = true

    private func height(_ level: Int) -> Double { [0.28, 0.55, 0.95][level] }
    private func color(_ level: Int) -> Color { [KajaHue.kaja.strong, VK.terheles2, VK.terheles][level] }

    /// Each meal: a 3-hour bump of its band's height; overlaps add up (capped).
    private func value(at h: Double) -> Double {
        var v = 0.0
        for m in meals {
            guard let g = m.glucose else { continue }
            let t = h - m.hour
            guard t > 0, t < 3 else { continue }
            let rise = 0.7
            let shape = t < rise ? sin(t / rise * .pi / 2) : exp(-(t - rise) * 1.4)
            v += height(g) * shape
        }
        return min(v, 1.1)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height - 22
            let xs = stride(from: from, through: min(now, to), by: 0.05).map { $0 }
            let pts = xs.map { CGPoint(x: (($0 - from) / (to - from)) * w, y: h - CGFloat(value(at: $0)) / 1.1 * (h - 8) - 4) }
            ZStack(alignment: .topLeading) {
                // baseline
                Path { p in p.move(to: CGPoint(x: 0, y: h - 4)); p.addLine(to: CGPoint(x: w, y: h - 4)) }
                    .stroke(VK.hairline, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                // area + line
                Path { p in
                    guard let first = pts.first, let last = pts.last else { return }
                    p.move(to: CGPoint(x: first.x, y: h - 4))
                    pts.forEach { p.addLine(to: $0) }
                    p.addLine(to: CGPoint(x: last.x, y: h - 4)); p.closeSubpath()
                }
                .fill(LinearGradient(colors: [VK.terheles.opacity(0.35), KajaHue.kaja.strong.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                Path { p in
                    guard let first = pts.first else { return }
                    p.move(to: first); pts.dropFirst().forEach { p.addLine(to: $0) }
                }
                .stroke(LinearGradient(colors: [VK.terheles, VK.terheles2, KajaHue.kaja.light], startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                .shadow(color: VK.terheles.opacity(0.5), radius: 6)
                // meal markers on the time axis
                ForEach(meals) { m in
                    let x = ((m.hour - from) / (to - from)) * w
                    Circle().fill(m.glucose.map(color) ?? VK.ink3).frame(width: 9, height: 9)
                        .overlay(Circle().strokeBorder(KajaSpike.ground, lineWidth: 2))
                        .position(x: x, y: h - 4)
                }
                // now line
                let nx = ((now - from) / (to - from)) * w
                Rectangle().fill(.white.opacity(0.35)).frame(width: 1, height: h).position(x: nx, y: h / 2)
                // hour labels
                ForEach(hourLabels ? [6, 10, 14, 18, 22] : [], id: \.self) { hr in
                    Text("\(hr):00").font(.caption2).monospacedDigit().foregroundStyle(VK.ink3)
                        .position(x: min(max((Double(hr) - from) / (to - from) * w, 16), w - 16), y: h + 13)
                }
            }
        }
        .accessibilityLabel("Becsült vércukorhatás a nap során: egy közepes domb reggel és délben, egy kiugrás délután")
    }
}

// MARK: - Minőségi tényezők — all on the page, each its own colour, tap → detail sheet

struct KSFactorList: View {
    let factors: [KSFactor]
    let onTap: (KSFactor) -> Void
    var body: some View {
        VStack(spacing: 8) {
            ForEach(factors) { f in
                Button { onTap(f) } label: { KSFactorRow(factor: f) }.buttonStyle(.plain)
            }
        }
    }
}

struct KSFactorRow: View {
    let factor: KSFactor
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(factor.hue.opacity(0.22))
                Image(systemName: factor.icon).font(.system(size: 14, weight: .bold)).foregroundStyle(factor.hue)
            }.frame(width: 34, height: 34)
            Text(factor.name).font(.body.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 6)
            KSFactorBar(points: factor.points, max: factor.max, limit: factor.isLimit, hue: factor.hue).frame(width: 70, height: 12)
            Text(signed).font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(factor.points > 0 ? VK.better : (factor.points < 0 ? VK.worse : VK.ink3))
                .frame(width: 42, alignment: .trailing)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background { VKCardBackground(radius: 18) }
        .ksTint(factor.hue, at: .leading, strength: 0.12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
    var signed: String {
        let v = factor.points
        let s = v == floor(v) ? String(Int(abs(v))) : String(format: "%.1f", abs(v)).replacingOccurrences(of: ".", with: ",")
        return v > 0 ? "+\(s)" : (factor.isLimit ? "−\(s)" : s)
    }
}

/// Positive: a fill from the left in the factor's colour; a limit: a tick at its threshold, red past it.
struct KSFactorBar: View {
    let points: Double
    let max: Double
    let limit: Bool
    let hue: Color
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let f = Swift.min(abs(points) / max, 1)
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track).frame(height: 6)
                if limit {
                    Rectangle().fill(.white.opacity(0.45)).frame(width: 1.5, height: 12).offset(x: w * 0.35)
                    if f > 0 { Capsule().fill(VK.worse).frame(width: w * 0.65 * f, height: 6).offset(x: w * 0.35) }
                    Circle().fill(.white).frame(width: 11, height: 11).offset(x: w * 0.35 + w * 0.65 * f - 5.5)
                } else {
                    Capsule().fill(LinearGradient(colors: [hue.opacity(0.55), hue], startPoint: .leading, endPoint: .trailing))
                        .frame(width: Swift.max(w * f, 6), height: 6)
                    Circle().fill(.white).frame(width: 11, height: 11).offset(x: Swift.max(w * f - 5.5, 0))
                        .shadow(color: hue, radius: 4)
                }
            }
            .frame(height: 12)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Idővonal — the full day on the page: hour grid, „+" on every hour, meals as small cards

struct KSDayGrid: View {
    let model: KSModel
    let onMeal: (KSMeal) -> Void
    private let hourHeight: CGFloat = 58
    private let from = 6, to = 23

    var body: some View {
        VKCard(padding: 12) {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(from..<to, id: \.self) { h in
                        HStack(spacing: 8) {
                            Text(String(format: "%02d:00", h)).font(.caption).monospacedDigit()
                                .foregroundStyle(h == 16 ? KajaHue.water : VK.ink3).frame(width: 40, alignment: .leading)
                            Image(systemName: "plus").font(.caption2.weight(.bold)).foregroundStyle(VK.ink3)
                                .frame(width: 24, height: 24).background(Circle().fill(.white.opacity(0.06)))
                                .accessibilityLabel("Étkezés rögzítése \(h) órára")
                            Rectangle().fill(VK.hairline).frame(height: 1)
                        }
                        .frame(height: hourHeight, alignment: .top)
                    }
                }
                Rectangle().fill(KajaHue.water).frame(height: 1.5)
                    .offset(y: y(16.9) + 11).padding(.leading, 40)
                marker(at: 15.0, length: 1.0, title: "Felsőtest A · 62 perc · 410 kcal égetve", color: VK.terheles, icon: "dumbbell.fill")
                ForEach(model.meals) { m in
                    Button { onMeal(m) } label: { mealCard(m) }.buttonStyle(.plain)
                        .padding(.leading, 74).offset(y: y(m.hour) + 2)
                }
            }
        }
    }

    private func y(_ hour: Double) -> CGFloat { CGFloat(hour - Double(from)) * hourHeight }

    private func mealCard(_ m: KSMeal) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(KajaHue.kaja.strong.opacity(0.22))
                Image(systemName: m.icon).font(.system(size: 13, weight: .bold)).foregroundStyle(KajaHue.kaja.light)
            }.frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(spacing: 7) {
                    Text("\(m.kcal) kcal").foregroundStyle(VK.ink2)
                    Text("Zs \(m.f)").foregroundStyle(VK.fat)
                    Text("Sz \(m.c)").foregroundStyle(VK.carbs)
                    Text("F \(m.p)").foregroundStyle(VK.protein)
                }.font(.caption2.weight(.semibold)).monospacedDigit()
            }
            Spacer(minLength: 4)
            KSMiniScore(score: m.score)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background { VKCardBackground(radius: 16) }
        .ksTint(KajaHue.kaja.strong, at: .leading, strength: 0.14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(m.name), \(m.kcal) kilokalória, pontszám \(m.score)")
    }

    private func marker(at hour: Double, length: Double, title: String, color: Color, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.caption.weight(.bold)).foregroundStyle(color)
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2).lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10).padding(.top, 6)
        .frame(height: CGFloat(length) * hourHeight - 6, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.10))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1)))
        .padding(.leading, 74)
        .offset(y: y(hour) + 3)
    }
}

/// A meal's own score as a small ring with the number.
struct KSMiniScore: View {
    let score: Int
    var size: CGFloat = 34
    var body: some View {
        ZStack {
            Circle().stroke(VK.track, lineWidth: 3.5)
            Circle().trim(from: 0, to: Double(score) / 100)
                .stroke(KajaHue.kaja.strong, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))
            Text("\(score)").font(.system(size: size * 0.34, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(VK.ink)
        }
        .frame(width: size, height: size)
    }
}
#endif
