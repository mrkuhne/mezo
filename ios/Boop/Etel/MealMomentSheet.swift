import BoopCore
import BoopDesign
import SwiftUI

// The meal moment's sheet (mezo-r36n9.240, spec §5.2–5.3, look approved in #157, pictures 3 and 4): Boop's score as a
// green ring, five drawn stars, the verdict and the four values, over the page he was on. One pass of 1 s after the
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

    private let hue = Hue.fuel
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
        .presentationBackground { MealMomentGround(hue: hue) }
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
                ring(p).padding(.top, 14)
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

    private func ring(_ p: Double) -> some View {
        let size: CGFloat = 148, value = Double(result.points) / 100
        return ZStack {
            Circle().fill(RadialGradient(colors: [hue.glow.opacity(0.5), .clear], center: .center,
                                         startRadius: size * 0.3, endRadius: size * 0.8))
                .frame(width: size * 1.6, height: size * 1.6).opacity(p)
            Circle().fill(Color(hex: 0x0E1A1C).opacity(0.75)).frame(width: size, height: size)
            Circle().stroke(.white.opacity(0.14), lineWidth: 8).frame(width: size - 8, height: size - 8)
            Circle().trim(from: 0, to: max(0.001, value * p))
                .stroke(AngularGradient(colors: [Color(hex: 0x2E9C74), Color(hex: 0x7FE3B8), Color(hex: 0xDDF6C0)],
                                        center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(0.02, value))),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .frame(width: size - 8, height: size - 8)
                .rotationEffect(.degrees(-90))
                .shadow(color: hue.glow.opacity(0.8), radius: 7)
            StillOrb(palette: hue.orb, size: size - 32, level: value * p)
            Text("\(Int((Double(result.points) * p).rounded()))")
                .font(.nkNumber(54)).monospacedDigit().foregroundStyle(.white)
                .dynamicTypeSize(...DynamicTypeSize.large)          // it lives inside the ring
                .shadow(color: .black.opacity(0.65), radius: 9)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(result.points) pont a százból, Boop értékelése")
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
                .nkInnerCard(radius: 16)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(huInt(final)) \(item.2)")
            }
        }
    }

    private var footer: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
        return CeremonyFooter {
            layout {
                if type.isAccessibilitySize {
                    details
                    quietButton
                } else {
                    quietButton
                    details
                }
            }
        }
    }

    private var details: some View {
        CeremonyButton(title: "Részletek", hue: hue) { pass.skip(); onDetails() }
    }

    private var quietButton: some View {
        Button { dismiss() } label: {
            Text("Vissza a naphoz").nkFont(16, .medium).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.5)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Capsule().fill(.white.opacity(0.1)))
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

/// Fuel's painted sky under the sheet's head, closing into the dark ground.
private struct MealMomentGround: View {
    let hue: Hue
    var body: some View {
        ZStack(alignment: .top) {
            NK.ground
            PaintedLandscape(hue: hue).frame(height: 330)
                .overlay(LinearGradient(stops: [.init(color: Color(hex: 0x08232B).opacity(0.72), location: 0),
                                                .init(color: Color(hex: 0x0A2A2E).opacity(0.5), location: 0.5),
                                                .init(color: NK.ground, location: 1)],
                                        startPoint: .top, endPoint: .bottom))
        }
        .accessibilityHidden(true)
    }
}
