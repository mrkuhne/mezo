import BoopCore
import BoopDesign
import SwiftUI

// The meal moment's sheet (mezo-r36n9.240, spec §5.2–5.3; Kaja look since mezo-r36n9.298): Boop's score on the Kaja
// dial between the fork and the knife, five drawn stars, the verdict and the four values on glass, over the page he was on. One pass of 1 s after the
// sheet lands; a tap settles it; Reduce Motion shows the end at once. One light haptic.

struct MealMomentSheet: View {
    let moment: MealMoment
    let onDetails: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pass: CeremonyPass
    @State private var contentHeight: CGFloat = 520
    @State private var footerHeight: CGFloat = 90
    @AccessibilityFocusState private var starsFocused: Bool

    private let result: MealResult

    init(moment: MealMoment, onDetails: @escaping () -> Void) {
        self.moment = moment; self.onDetails = onDetails
        result = MealResult(score: moment.meal.score ?? 0)
        _pass = State(initialValue: CeremonyPass(total: CeremonyClock.mealTotal, hapticAt: CeremonyClock.mealTold,
                                                 still: UIAccessibility.isReduceMotionEnabled, silent: false))
    }

    var body: some View {
        TimelineView(.animation(paused: pass.paused)) { timeline in
            sheet(pass.time(at: timeline.date))
        }
        .overlay {
            // Up from the first frame, the landing included: a tap only finishes the pass.
            if !pass.settled {
                Color.clear.contentShape(Rectangle()).onTapGesture { pass.skip() }.accessibilityHidden(true)
            }
        }
        .presentationDetents(type.isAccessibilitySize ? [.large] : [.height(contentHeight + footerHeight)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(34)
        .presentationBackground { MealMomentGround() }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(weight: .light), trigger: pass.hapticCount)
        .onChange(of: reduceMotion) { if reduceMotion { pass.skip() } }
        .task {
            starsFocused = true
            if !pass.settled { try? await Task.sleep(for: .seconds(CeremonyClock.mealLanding)) }   // the sheet lands first
            guard !Task.isCancelled else { return }
            await pass.run()
        }
    }

    private func sheet(_ t: Double) -> some View {
        let p = CeremonyClock.ease(t / CeremonyClock.mealTold)
        let told = CeremonyClock.ramp(t, from: CeremonyClock.mealTold, length: CeremonyClock.mealTotal - CeremonyClock.mealTold)
        return ScrollView {
            VStack(spacing: 0) {
                header
                dial.padding(.top, 14)
                Text("Boop értékelése".uppercased()).nkFont(10, .medium, design: .monospaced).tracking(1.5)
                    .foregroundStyle(.white.opacity(0.72)).padding(.top, 12)
                    .accessibilityHidden(true)
                stars(t).padding(.top, 12)
                Text(result.verdict)
                    .nkFont(27, design: .serif).foregroundStyle(.white)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                    .opacity(max(0.011, told)).offset(y: (1 - told) * 8)
                values(p).padding(.top, 16)
                ForEach(moment.quiet, id: \.self) { line in
                    HStack(spacing: 8) {
                        NKGlyph("clock-ink", .white.opacity(0.75), size: 14)
                        Text(line).nkFont(13).foregroundStyle(.white.opacity(0.78))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 14)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 4)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer
                .opacity(max(0.011, told))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { footerHeight = $0 }
        }
    }

    private var time: String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.locale = Locale(identifier: "hu_HU")
        return f.string(from: moment.meal.loggedAt)
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text("A NAPOD RÉSZE LETT").nkFont(10, .semibold, design: .monospaced).tracking(1.6)
                .foregroundStyle(.white.opacity(0.85))
            Text(mealTitle(moment.meal, slotLabel: etelSlotLabel(moment.meal.slot))).nkFont(26, design: .serif).foregroundStyle(.white)
                // Above this a long Hungarian word breaks in its middle on the SE.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text(time).nkFont(14).foregroundStyle(.white.opacity(0.8))
        }
        .shadow(color: .black.opacity(0.4), radius: 5)
        .accessibilityElement(children: .combine)
    }

    /// The Kaja page's dial between its fork and knife; it fills itself once on appear (Reduce Motion: at once).
    private var dial: some View {
        HStack(spacing: 22) {
            KVFork()
            VKDialRing(value: Double(result.points), word: dialWord, hue: .kaja, size: 156,
                       accessibilityName: "Boop értékelése")
            KVKnife()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(result.points) pont a százból, Boop értékelése")
    }

    private var dialWord: String {
        switch result.stars { case 5: "kiváló"; case 4: "erős"; case 3: "rendben"; case 2: "elmegy"; default: "rögzítve" }
    }

    private func stars(_ t: Double) -> some View {
        HStack(spacing: 8) {
            ForEach(0..<5, id: \.self) { i in
                let lights = CeremonyClock.mealLights(i, stars: result.stars)
                IgnitingStar(target: i < result.stars ? .full : .outline, size: 36,
                             age: lights.flatMap { t >= $0 ? (pass.settled ? 5 : t - $0) : nil })
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(starsSpoken(Double(result.stars)))
        .accessibilityFocused($starsFocused)
    }

    private func values(_ p: Double) -> some View {
        let m = moment.meal.macros
        let items: [(String, Double, String)] = [("kcal", m.kcal, "kcal"), ("g fehérje", m.p, "gramm fehérje"),
                                                 ("g szénhidrát", m.c, "gramm szénhidrát"), ("g zsír", m.f, "gramm zsír")]
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: type >= .xxLarge ? 2 : 4)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(items, id: \.0) { item in
                let final = Int(item.1.rounded())
                VStack(spacing: 3) {
                    Text(huInt(Int((Double(final) * p).rounded())))
                        .nkFont(22, .medium).monospacedDigit().foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(item.0).nkFont(11).foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12).padding(.horizontal, 3)
                .background { KajaGlass(radius: 18) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(huInt(final)) \(item.2)")
            }
        }
    }

    private var footer: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            if type.isAccessibilitySize {
                details
                quietButton
            } else {
                quietButton
                details
            }
        }
        .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 8)
        .background {
            LinearGradient(stops: [.init(color: MealMomentGround.base.opacity(0), location: 0),
                                   .init(color: MealMomentGround.base.opacity(0.96), location: 0.28),
                                   .init(color: MealMomentGround.base, location: 0.5)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    /// White, as the pages' main buttons (Javítás, Megeszem).
    private var details: some View {
        Button { pass.skip(); onDetails() } label: {
            HStack(spacing: 6) {
                Text("Részletek").nkFont(16, .semibold).lineLimit(1).minimumScaleFactor(0.5)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).accessibilityHidden(true)
            }
            .foregroundStyle(MealMomentGround.base)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Capsule().fill(.white.opacity(0.95)))
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }

    private var quietButton: some View {
        Button { dismiss() } label: {
            Text("Vissza a naphoz").nkFont(16, .medium).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.5)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background { KajaGlass(radius: 28) }
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

/// The Kaja ground: the grey of the Kaja page with its lime-to-teal glow at the top, where the dial sits.
private struct MealMomentGround: View {
    static let base = Color(hex: 0x1E1F23)
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0x232428), Self.base], startPoint: .top, endPoint: .bottom)
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.45], [1, 0.55], [0, 1], [0.5, 1], [1, 1],
            ], colors: [Color(red: 0.22, green: 0.30, blue: 0.08), Color(red: 0.16, green: 0.26, blue: 0.10), Color(red: 0.08, green: 0.22, blue: 0.22),
                        Color(red: 0.20, green: 0.28, blue: 0.09), Color(red: 0.12, green: 0.19, blue: 0.11), Color(red: 0.08, green: 0.16, blue: 0.17),
                        Self.base, Self.base, Self.base])
                .frame(height: 380)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
