#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Workout close, two steps in one cover

/// The pass. One clock: every moving part is a pure function of `t`.
private enum Pass {
    static let total = 2.7, starsEnd = 1.7
    static let verdict = 1.75, cards = 2.05, record = 2.35

    static func ease(_ x: Double) -> Double { 1 - pow(1 - min(1, max(0, x)), 3) }
    static func ramp(_ t: Double, _ from: Double, _ length: Double) -> Double { ease((t - from) / length) }

    /// When star `i` lights: an even beat left to right, the last earned one on `starsEnd`.
    static func lights(_ i: Int, stars: Double) -> Double? {
        let n = Int(stars.rounded(.up))
        guard i < n else { return nil }
        guard n > 1 else { return starsEnd - 0.4 }
        let first = 0.45
        return first + (starsEnd - first) * pow(Double(i) / Double(n - 1), 1.08)
    }
}

struct UnnepiWorkout: View {
    let workout: UWorkout
    /// Reduce Motion from the system, or the spike's own switch.
    let still: Bool
    let onDone: () -> Void

    @Environment(\.dynamicTypeSize) private var type
    @State private var start = Date()
    @State private var settled: Bool
    @State private var details = USpikeFlags.step == 2
    @State private var hapticDone = false
    @State private var haptic = 0
    @State private var note = ""
    @State private var editingNote = false
    @State private var kcalShown: Bool
    @State private var eyebrowHeight: CGFloat = 14
    @AccessibilityFocusState private var resultFocused: Bool

    private let hue = Hue.mozgas

    init(workout: UWorkout, still: Bool, onDone: @escaping () -> Void) {
        self.workout = workout; self.still = still; self.onDone = onDone
        let calm = still || workout.review || USpikeFlags.step == 2
        _settled = State(initialValue: calm && USpikeFlags.freeze == nil)
        _kcalShown = State(initialValue: workout.kcalDelay == 0)
    }

    var body: some View {
        GeometryReader { g in
            let safeTop = g.safeAreaInsets.top
            // Without a record card there is room, so the stage itself grows (never wider than the phone).
            let tall = (g.size.height + safeTop) / 860
            let k = min(g.size.width / 340, workout.records.isEmpty ? max(0.86, min(1.24, tall * 1.2)) : max(0.8, min(1, tall)))
            ZStack {
                NK.ground.ignoresSafeArea()
                if details {
                    UnnepiDetails(workout: workout, kcalShown: kcalShown, note: $note, editingNote: $editingNote,
                                  safeTop: safeTop, onBack: { withAnimation(change) { details = false } }, onDone: onDone)
                        .transition(still ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                } else {
                    stepOne(width: g.size.width, k: k, safeTop: safeTop)
                        .transition(still ? .opacity : .move(edge: .leading).combined(with: .opacity))
                }
            }
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.success, trigger: haptic)
        .task { await run() }
        .task(id: details) {
            guard details, !kcalShown else { return }
            try? await Task.sleep(for: .seconds(workout.kcalDelay))
            withAnimation(.easeOut(duration: 0.6)) { kcalShown = true }
        }
        .sheet(isPresented: $editingNote) { UnnepiNoteSheet(text: $note) }
    }

    private var change: Animation { .spring(response: 0.5, dampingFraction: 0.9) }

    /// The only timers there are: the haptic's beat and the moment the frame clock stops.
    private func run() async {
        resultFocused = true
        if let until = USpikeFlags.freeze { start = Date().addingTimeInterval(-until); return }
        guard !settled else {
            if !workout.review, USpikeFlags.step != 2 { playHaptic() }
            return
        }
        start = Date()
        try? await Task.sleep(for: .seconds(Pass.starsEnd * USpikeFlags.slow))
        if !settled { playHaptic() }
        try? await Task.sleep(for: .seconds((Pass.total - Pass.starsEnd) * USpikeFlags.slow + 0.05))
        settled = true
    }

    private func playHaptic() {
        guard !hapticDone, workout.stars != nil else { return }
        hapticDone = true; haptic += 1
    }

    // MARK: Step one

    private func stepOne(width: CGFloat, k: CGFloat, safeTop: CGFloat) -> some View {
        TimelineView(.animation(paused: settled || USpikeFlags.freeze != nil)) { timeline in
            let t = USpikeFlags.freeze ?? (settled ? Pass.total : min(Pass.total, timeline.date.timeIntervalSince(start) / USpikeFlags.slow))
            page(t: t, width: width, k: k, safeTop: safeTop)
        }
        .overlay {
            // A tap anywhere during the pass only finishes it.
            if !settled {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                    .onTapGesture { playHaptic(); settled = true }
                    .accessibilityHidden(true)
            }
        }
    }

    private func page(t: Double, width: CGFloat, k: CGFloat, safeTop: CGFloat) -> some View {
        let stage = UStage(workout: workout, k: k)
        let stageTop: CGFloat = 14 + eyebrowHeight + 12
        return ScrollView {
            VStack(spacing: 0) {
                Text(workout.eyebrow.uppercased())
                    .nkFont(11, .semibold, design: .monospaced).tracking(1.7)
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.4), radius: 4)
                    .multilineTextAlignment(.center)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { eyebrowHeight = $0 }
                    .padding(.top, 14)
                Color.clear.frame(height: stage.height + 12)
                    .accessibilityElement()
                    .accessibilityLabel(workout.stars.map(uStarsSpoken) ?? workout.verdict)
                    .accessibilityFocused($resultFocused)
                    .padding(.top, 12)
                verdict(t)
                VStack(spacing: 12) {
                    if !workout.records.isEmpty { URecordCard(records: workout.records, t: t - Pass.record) }
                    UNumbersCard(workout: workout, hue: hue, p: Pass.ramp(t, Pass.cards, 0.6))
                        .opacity(Pass.ramp(t, Pass.cards, 0.35))
                        .offset(y: (1 - Pass.ramp(t, Pass.cards, 0.45)) * 18)
                }
                .padding(.top, 22)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) {
                // The whole painted stage belongs to the page: it scrolls away with it, so no text ever slides
                // over a bright sky.
                UStageView(stage: stage, workout: workout, hue: hue, t: t, width: width,
                           top: safeTop + stageTop)
                    .padding(.top, -safeTop)
            }
            .nkTopBounceLock()
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(!settled)
        .modifier(UStatusVeil(safeTop: safeTop))
        .modifier(USpikeScroll())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            UFooter {
                UPrimaryButton(title: "Részletek", hue: hue, chevron: true) {
                    withAnimation(change) { details = true }
                }
            }
            .opacity(Pass.ramp(t, Pass.total - 0.3, 0.3))
            .offset(y: (1 - Pass.ramp(t, Pass.total - 0.3, 0.3)) * 24)
        }
    }

    private func verdict(_ t: Double) -> some View {
        let p = Pass.ramp(t, Pass.verdict, 0.45)
        return VStack(spacing: 6) {
            Text(workout.verdict)
                .nkFont(42, design: .serif).foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .fixedSize(horizontal: false, vertical: true)
            Text(workout.subtitle)
                .nkFont(16).foregroundStyle(.white.opacity(0.86))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .shadow(color: .black.opacity(0.55), radius: 8)
        .opacity(p)
        .scaleEffect(0.94 + 0.06 * p)
        .offset(y: (1 - p) * 14)
    }
}

// MARK: - The stage: sky, rays, orb, star arc

struct UStage {
    let k: CGFloat
    let hasStars: Bool
    let orb: CGFloat
    let radius: CGFloat
    /// Star sizes and their angle on the arc, left to right.
    static let sizes: [CGFloat] = [48, 62, 86, 62, 48]
    static let angles: [Double] = [-63, -33, 0, 33, 63]

    init(workout: UWorkout, k: CGFloat) {
        self.k = k
        hasStars = workout.stars != nil
        orb = 150 * k
        radius = 152 * k
    }
    var orbY: CGFloat { hasStars ? 43 * k + radius : orb / 2 + 64 }
    var height: CGFloat { orbY + orb / 2 + 14 }

    func star(_ i: Int) -> CGPoint {
        let a = Self.angles[i] * .pi / 180
        return CGPoint(x: sin(a) * radius, y: orbY - cos(a) * radius)
    }
}

private struct UStageView: View {
    let stage: UStage, workout: UWorkout, hue: Hue
    let t: Double, width: CGFloat, top: CGFloat

    var body: some View {
        let ratio = workout.ratio ?? 0
        let rise = Pass.ease(t / Pass.starsEnd)
        let warm = workout.stars == nil ? 0.45 : 0.55 + 0.45 * ratio
        let skyHeight = (top + stage.orbY + stage.orb * 0.2) / 0.62
        let orbY = top + stage.orbY + (1 - rise) * 120 * stage.k
        let center = width / 2
        ZStack(alignment: .top) {
            ULand(hue: hue).equatable().padding(.horizontal, -30).frame(width: width, height: skyHeight)
            // Night over the sky: it thins as the orb comes up. The top stays deep, so the gold has something to
            // shine against.
            LinearGradient(colors: [Color(hex: 0x0B1030), Color(hex: 0x1B1638), Color(hex: 0x0D1218)],
                           startPoint: .top, endPoint: .bottom)
                .opacity(0.94 - 0.94 * rise * warm)
                .frame(height: skyHeight)
            LinearGradient(stops: [.init(color: Color(hex: 0x0D1136).opacity(0.86), location: 0),
                                   .init(color: Color(hex: 0x1E1B48).opacity(0.62), location: 0.36),
                                   .init(color: .clear, location: 0.62)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: skyHeight)
            // The sun's own light, behind the orb.
            URays(warm: warm).equatable()
                .frame(width: 540 * stage.k, height: 540 * stage.k)
                .scaleEffect(0.6 + 0.4 * rise)
                .rotationEffect(.degrees(-8 + 8 * rise))
                .opacity(rise * warm * 0.9)
                .position(x: center, y: orbY)
                .frame(height: skyHeight)
            StillOrb(palette: hue.orb, size: stage.orb, level: workout.stars == nil ? 0 : ratio * rise)
                .saturation(workout.stars == nil ? 0.45 : 1.15)
                .brightness(workout.stars == nil ? 0 : 0.07 * rise)
                .background {
                    Circle().fill(RadialGradient(colors: [Color(hex: 0xFFD98C).opacity(0.8 * warm), hue.glow.opacity(0.3), .clear],
                                                 center: .center, startRadius: stage.orb * 0.3, endRadius: stage.orb * 0.9))
                        .frame(width: stage.orb * 1.8, height: stage.orb * 1.8)
                        .opacity(rise)
                }
                .position(x: center, y: orbY)
                .frame(height: skyHeight)
            // The near hills again, softly masked, in front of the orb: it comes up out of them.
            ULand(hue: hue).equatable().padding(.horizontal, -30).frame(width: width, height: skyHeight)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0.66), .init(color: .black, location: 0.76)],
                                     startPoint: .top, endPoint: .bottom))
            LinearGradient(stops: [.init(color: .clear, location: 0.56),
                                   .init(color: NK.ground.opacity(0.55), location: 0.68),
                                   .init(color: NK.ground, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: skyHeight)
            if let stars = workout.stars {
                starArc(stars: stars, center: center)
                    .frame(height: skyHeight)
            }
        }
        .frame(width: width, height: skyHeight, alignment: .top)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func starArc(stars: Double, center: CGFloat) -> some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                let p = stage.star(i)
                let lit = Pass.lights(i, stars: stars)
                UIgnitingStar(target: uFill(stars, i), size: UStage.sizes[i] * stage.k,
                              age: lit.flatMap { t >= $0 ? t - $0 : nil })
                    .rotationEffect(.degrees(UStage.angles[i] * 0.3))
                    .position(x: center + p.x, y: top + p.y)
            }
            if t < Pass.total {
                USparks(bursts: (0..<5).compactMap { i in
                    guard let lit = Pass.lights(i, stars: stars), t > lit else { return nil }
                    let p = stage.star(i)
                    return (CGPoint(x: center + p.x, y: top + p.y), t - lit, Double(UStage.sizes[i] / 62) * stage.k)
                } + (stars == 5 && t > 1.78 ? (0..<5).map { i in
                    // Five out of five: the whole arc throws one more shower together.
                    let p = stage.star(i)
                    return (CGPoint(x: center + p.x, y: top + p.y), t - 1.78, 1.7 * stage.k)
                } : []))
            }
        }
    }
}

/// The painted land, drawn once: its inputs never change during the pass.
private struct ULand: View, Equatable {
    let hue: Hue
    nonisolated static func == (a: ULand, b: ULand) -> Bool { a.hue == b.hue }
    var body: some View { PaintedLandscape(hue: hue) }
}

private struct URays: View, Equatable {
    let warm: Double
    nonisolated static func == (a: URays, b: URays) -> Bool { a.warm == b.warm }
    var body: some View {
        Canvas { ctx, s in
            let c = CGPoint(x: s.width / 2, y: s.height / 2), r = s.width / 2
            ctx.blendMode = .plusLighter
            ctx.addFilter(.blur(radius: 7))
            for i in 0..<18 {
                let a = Double(i) / 18 * 2 * .pi, half = 0.045 + 0.04 * abs(sin(Double(i) * 2.4))
                let reach = r * (0.72 + 0.28 * abs(cos(Double(i) * 1.7)))
                var p = Path()
                p.move(to: c)
                p.addLine(to: CGPoint(x: c.x + cos(a - half) * reach, y: c.y + sin(a - half) * reach))
                p.addLine(to: CGPoint(x: c.x + cos(a + half) * reach, y: c.y + sin(a + half) * reach))
                p.closeSubpath()
                ctx.fill(p, with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE2A0).opacity(0.42), Color(hex: 0xFFC070).opacity(0)]),
                                                  center: c, startRadius: r * 0.2, endRadius: reach))
            }
        }
    }
}

// MARK: - Cards

/// A solid enough ground for a card: text reads the same wherever the page is scrolled.
private struct UCard: ViewModifier {
    var gold = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        content
            .background {
                shape.fill(Color(hex: 0x1A222C).opacity(0.94))
                    .overlay {
                        if gold {
                            shape.fill(LinearGradient(colors: [Color(hex: 0xC9782A).opacity(0.42), Color(hex: 0x8A4A1C).opacity(0.14)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                        }
                    }
                    .overlay(shape.stroke(LinearGradient(colors: gold ? [NK.gold.opacity(0.85), NK.gold.opacity(0.2)]
                                                                      : [.white.opacity(0.18), .white.opacity(0.04)],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
            }
    }
}

private struct URecordCard: View {
    let records: [URecord]
    /// Seconds since the card started to settle (negative before).
    let t: Double
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let p = Pass.ramp(t, 0, 0.35)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                NKGlyph("medal-sun", NK.gold, size: 34)
                    .background {
                        Circle().fill(RadialGradient(colors: [Color(hex: 0xFFB347).opacity(0.5), .clear], center: .center,
                                                     startRadius: 0, endRadius: 36)).frame(width: 72, height: 72)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text("EZ A TIÉD MOSTANTÓL").nkFont(10, .semibold, design: .monospaced).tracking(1.5)
                        .foregroundStyle(NK.gold)
                    Text("\(records.count) új rekord").nkFont(23, design: .serif).foregroundStyle(.white)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(records.enumerated()), id: \.element.id) { i, record in
                    if i > 0 { Rectangle().fill(.white.opacity(0.1)).frame(height: 0.5) }
                    row(record)
                }
            }
            .padding(.horizontal, 15)
            .nkInnerCard()
        }
        .padding(14)
        .modifier(UCard(gold: true))
        .shadow(color: Color(hex: 0xFFA63D).opacity(0.28 * p), radius: 20)
        .opacity(p)
        .scaleEffect(0.93 + 0.07 * p)
        .offset(y: (1 - p) * 20)
    }

    /// The `.235` closing row as approved: name, gold level label, „előtte …", the new value on the right
    /// (under the label at the largest sizes).
    private func row(_ record: URecord) -> some View {
        HStack(spacing: 12) {
            NKGlyph("medal-sun", NK.gold, size: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.name).nkFont(15, .medium).foregroundStyle(.white)
                Text(record.label).nkFont(13).foregroundStyle(NK.gold.opacity(0.95))
                if type.isAccessibilitySize {
                    Text(record.value).nkFont(16, .medium).foregroundStyle(NK.gold)
                }
                Text("előtte \(record.before)").nkFont(12, design: .monospaced).foregroundStyle(.white.opacity(0.6))
            }
            Spacer(minLength: 0)
            if !type.isAccessibilitySize {
                Text(record.value).nkFont(16, .medium).foregroundStyle(NK.gold)
            }
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

private struct UNumbersCard: View {
    let workout: UWorkout, hue: Hue
    let p: Double
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let items = [(workout.setsDone, "szett"), (workout.reps, "ismétlés")]
            // Without any weight there is nothing to move: no „0 kg" under a perfect bodyweight workout.
            + (workout.volume > 0 || workout.setsDone == 0 ? [(workout.volume, "kg megmozgatva")] : [])
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                if i > 0, !type.isAccessibilitySize {
                    Rectangle().fill(.white.opacity(0.12)).frame(width: 0.5, height: 44)
                }
                VStack(spacing: 3) {
                    Text(uNumber(Int((Double(item.0) * p).rounded())))
                        .nkFont(31, .medium).monospacedDigit().foregroundStyle(hue.glow)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(item.1).nkFont(12).foregroundStyle(.white.opacity(0.72)).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(item.0) \(item.1)")
            }
        }
        .padding(.vertical, 18).padding(.horizontal, 8)
        .modifier(UCard())
    }
}

// MARK: - Step two

private struct UnnepiDetails: View {
    let workout: UWorkout
    let kcalShown: Bool
    @Binding var note: String
    @Binding var editingNote: Bool
    let safeTop: CGFloat
    let onBack: () -> Void, onDone: () -> Void

    @Environment(\.dynamicTypeSize) private var type
    private let hue = Hue.mozgas

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                recap
                if let kcal = workout.kcal, kcalShown { kcalCard(kcal).transition(.opacity) }
                if !workout.muscles.isEmpty { muscleCard }
                if !workout.review { noteRow }
                if type.isAccessibilitySize { backButton }
                if workout.stars != nil {
                    Text("A csillagok a tervezett szettekből, ismétlésekből és súlyból számolnak.")
                        .nkFont(12).foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 18).padding(.top, 4)
                }
            }
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 22)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) {
                ZStack {
                    ULand(hue: hue).equatable()
                    LinearGradient(stops: [.init(color: Color(hex: 0x0D1136).opacity(0.72), location: 0),
                                           .init(color: Color(hex: 0x1E1B48).opacity(0.45), location: 0.5),
                                           .init(color: NK.ground, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .frame(height: 300)
                .padding(.top, -safeTop)
                .accessibilityHidden(true)
            }
            .nkTopBounceLock()
        }
        .scrollIndicators(.hidden)
        .modifier(UStatusVeil(safeTop: safeTop))
        .modifier(USpikeScroll())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            UFooter {
                VStack(spacing: 2) {
                    UPrimaryButton(title: workout.review ? "Vissza" : "Vissza a mai napra", hue: hue, action: onDone)
                    if !type.isAccessibilitySize { backButton }
                }
            }
        }
    }

    private var backButton: some View {
        Button(action: onBack) {
            Text("Vissza az értékeléshez").nkFont(15, .medium).foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var recap: some View {
        VStack(spacing: 10) {
            if let stars = workout.stars { UStarRow(stars: stars, size: 30) }
            Text(workout.verdict).nkFont(30, design: .serif).foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(workout.eyebrow).nkFont(13).foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
        }
        .shadow(color: .black.opacity(0.5), radius: 6)
        .padding(.bottom, 8)
    }

    private func kcalCard(_ kcal: Int) -> some View {
        let source = workout.kcalFromWatch ? "az órád mérte" : "becslés · az órád pontosítja"
        let value = workout.kcalFromWatch ? uNumber(kcal) : "kb. \(uNumber(kcal))"
        return HStack(spacing: 18) {
            if !type.isAccessibilitySize {
                ZStack {
                    StillOrb(palette: hue.orb, size: 76, level: 0.7)
                        .background { Circle().fill(hue.glow.opacity(0.4)).blur(radius: 18).frame(width: 90, height: 90) }
                    NKGlyph("flame-peach", .white, size: 28).shadow(color: .black.opacity(0.45), radius: 5)
                }
                .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                                      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                layout {
                    Text(value).nkFont(40, .medium).foregroundStyle(hue.glow).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Text("kcal").nkFont(17).foregroundStyle(.white.opacity(0.8)).fixedSize()
                }
                Text(source).nkFont(13).foregroundStyle(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .modifier(UCard())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(workout.kcalFromWatch ? "\(kcal) kilokalória, az órád mérte"
                                                  : "Körülbelül \(kcal) kilokalória, becslés")
    }

    private var muscleCard: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 18))
                                              : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Capsule().fill(hue.glow).frame(width: 3, height: 13)
                Text("AMIT MA MEGDOLGOZTATTÁL").nkFont(10, .medium, design: .monospaced).tracking(1.6)
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            layout {
                NKBodyMap(workout.muscles.map { NKBodyHeat(muscle: $0.muscle, level: $0.level) }, hue: hue)
                    .frame(maxHeight: 176)
                VStack(spacing: 11) {
                    ForEach(workout.muscles, id: \.muscle) { row in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(muscleName(row.muscle).capitalizedFirst).nkFont(13).foregroundStyle(.white.opacity(0.9))
                                NKLevelBar(level: row.level, hue: hue)
                            }
                            Text("\(row.sets)").nkFont(15, .medium, design: .monospaced)
                                .foregroundStyle(.white.opacity(0.8)).fixedSize()
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(muscleName(row.muscle)), \(row.sets) szett")
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .modifier(UCard())
    }

    private var noteRow: some View {
        Button { editingNote = true } label: {
            HStack(spacing: 12) {
                NKGlyph("book-sage", .white.opacity(0.85), size: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hogy ment?").nkFont(15, .medium).foregroundStyle(.white)
                    Text(note.isEmpty ? "Írd ide, ha van mit." : note)
                        .nkFont(13).foregroundStyle(.white.opacity(0.72))
                        .lineLimit(3).multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(16)
            .modifier(UCard())
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

/// Spike stand-in for the note: it opens and keeps the text on the row, but sends nothing.
private struct UnnepiNoteSheet: View {
    @Binding var text: String
    @State private var draft = ""
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Hogy ment?").nkFont(28, design: .serif).foregroundStyle(.white)
            TextField("Írd ide, ha van mit.", text: $draft, axis: .vertical)
                .nkFont(17).foregroundStyle(.white).lineLimit(4...10)
                .focused($focused)
                .padding(16).nkGlass(20)
                .onChange(of: draft) { if draft.count > 1000 { draft = String(draft.prefix(1000)) } }
            Spacer(minLength: 0)
            UPrimaryButton(title: "Mentem", hue: .mozgas) { text = draft; dismiss() }
        }
        .padding(.horizontal, 20).padding(.top, 30).padding(.bottom, 12)
        .presentationDetents([.medium, .large])
        .presentationBackground(NK.ground).presentationCornerRadius(34).presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .onAppear { draft = text; focused = true }
    }
}

// MARK: - Shared bits

struct UPrimaryButton: View {
    let title: String, hue: Hue
    var chevron = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).nkFont(17, .semibold).lineLimit(1).minimumScaleFactor(0.5)
                if chevron { Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)) }
            }
            .foregroundStyle(NK.ground)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Capsule().fill(hue.glow))
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

/// The buttons' own ground at the bottom of the page: content fades out under it.
struct UFooter<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content()
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 8)
            .background {
                LinearGradient(stops: [.init(color: NK.ground.opacity(0), location: 0),
                                       .init(color: NK.ground.opacity(0.96), location: 0.28),
                                       .init(color: NK.ground, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: .bottom)
            }
    }
}

/// Once the page is scrolled, the status bar gets a dark veil so nothing reads through it.
private struct UStatusVeil: ViewModifier {
    let safeTop: CGFloat
    @State private var scrolled = false
    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 12 } action: { scrolled = $1 }
            .overlay(alignment: .top) {
                LinearGradient(stops: [.init(color: NK.ground, location: 0), .init(color: NK.ground.opacity(0.9), location: 0.6),
                                       .init(color: NK.ground.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: safeTop + 22)
                    .ignoresSafeArea(edges: .top)
                    .opacity(scrolled ? 1 : 0)
                    .animation(.easeOut(duration: 0.2), value: scrolled)
                    .allowsHitTesting(false)
            }
    }
}
#endif
