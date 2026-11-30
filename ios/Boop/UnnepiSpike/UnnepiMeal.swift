#if DEBUG
import SwiftUI
import BoopDesign

// MARK: - The meal moment: a short native sheet over the day

struct UnnepiMealSheet: View {
    let meal: UMeal
    let still: Bool
    let onDetails: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @State private var start: Date?
    @State private var settled: Bool
    @State private var haptic = 0
    @State private var hapticDone = false
    @State private var contentHeight: CGFloat = 520
    @State private var footerHeight: CGFloat = 90
    @AccessibilityFocusState private var resultFocused: Bool

    private let hue = Hue.fuel
    private static let landing = 0.5, length = 1.0

    init(meal: UMeal, still: Bool, onDetails: @escaping () -> Void) {
        self.meal = meal; self.still = still; self.onDetails = onDetails
        _settled = State(initialValue: still && USpikeFlags.freeze == nil)
    }

    var body: some View {
        TimelineView(.animation(paused: settled || start == nil || USpikeFlags.freeze != nil)) { timeline in
            let t = USpikeFlags.freeze ?? (settled ? Self.length
                : start.map { min(Self.length, timeline.date.timeIntervalSince($0) / USpikeFlags.slow) } ?? 0)
            sheet(t)
        }
        .overlay {
            if !settled {
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { playHaptic(); settled = true }
                    .accessibilityHidden(true)
            }
        }
        .presentationDetents(type.isAccessibilitySize ? [.large] : [.height(contentHeight + footerHeight)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(34)
        .presentationBackground { USheetGround(hue: hue) }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(weight: .light), trigger: haptic)
        .task {
            resultFocused = true
            guard USpikeFlags.freeze == nil else { return }
            guard !settled else { playHaptic(); return }
            try? await Task.sleep(for: .seconds(Self.landing))      // first the sheet lands, then the pass
            guard !settled else { return }
            start = Date()
            try? await Task.sleep(for: .seconds(0.8 * USpikeFlags.slow))
            if !settled { playHaptic() }
            try? await Task.sleep(for: .seconds((Self.length - 0.8) * USpikeFlags.slow + 0.05))
            settled = true
        }
    }

    private func playHaptic() { guard !hapticDone else { return }; hapticDone = true; haptic += 1 }

    private func ease(_ x: Double) -> Double { 1 - pow(1 - min(1, max(0, x)), 3) }

    private func sheet(_ t: Double) -> some View {
        let p = ease(t / 0.8)
        let told = ease((t - 0.8) / 0.2)
        return ScrollView {
            VStack(spacing: 0) {
                header
                ring(p).padding(.top, 14)
                Text("Boop értékelése".uppercased()).nkFont(10, .medium, design: .monospaced).tracking(1.5)
                    .foregroundStyle(.white.opacity(0.72)).padding(.top, 12)
                stars(t).padding(.top, 12)
                Text(meal.verdict)
                    .nkFont(27, design: .serif).foregroundStyle(.white)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                    .opacity(told).offset(y: (1 - told) * 8)
                values(p).padding(.top, 16)
                if let quiet = meal.quiet {
                    HStack(spacing: 8) {
                        NKGlyph("clock-ink", .white.opacity(0.75), size: 14)
                        Text(quiet).nkFont(13).foregroundStyle(.white.opacity(0.78))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 14)
                }
            }
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 4)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .modifier(USpikeScroll())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer
                .opacity(told)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { footerHeight = $0 }
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text("A NAPOD RÉSZE LETT").nkFont(10, .semibold, design: .monospaced).tracking(1.6)
                .foregroundStyle(.white.opacity(0.85))
            Text(meal.name).nkFont(26, design: .serif).foregroundStyle(.white)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text(meal.time).nkFont(14).foregroundStyle(.white.opacity(0.8))
        }
        .shadow(color: .black.opacity(0.4), radius: 5)
        .accessibilityElement(children: .combine)
    }

    private func ring(_ p: Double) -> some View {
        let size: CGFloat = 148, value = Double(meal.points) / 100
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
            Text("\(Int((Double(meal.points) * p).rounded()))")
                .font(.nkNumber(54)).monospacedDigit().foregroundStyle(.white)
                .dynamicTypeSize(...DynamicTypeSize.large)          // it lives inside the ring
                .shadow(color: .black.opacity(0.65), radius: 9)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(meal.points) pont a százból, Boop értékelése")
    }

    private func stars(_ t: Double) -> some View {
        HStack(spacing: 8) {
            ForEach(0..<5, id: \.self) { i in
                let n = meal.stars
                let lit = n > 1 ? 0.15 + 0.65 * Double(i) / Double(n - 1) : 0.5
                UIgnitingStar(target: i < n ? .full : .outline, size: 36,
                              age: i < n && t >= lit ? (settled ? 5 : t - lit) : nil)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(uStarsSpoken(Double(meal.stars)))
        .accessibilityFocused($resultFocused)
    }

    private func values(_ p: Double) -> some View {
        let items = [("kcal", meal.kcal, "kcal"), ("g fehérje", meal.protein, "gramm fehérje"),
                     ("g szénhidrát", meal.carbs, "gramm szénhidrát"), ("g zsír", meal.fat, "gramm zsír")]
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: type >= .xxLarge ? 2 : 4)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(items, id: \.0) { item in
                VStack(spacing: 3) {
                    Text(uNumber(Int((Double(item.1) * p).rounded())))
                        .nkFont(22, .medium).monospacedDigit().foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(item.0).nkFont(11).foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12).padding(.horizontal, 3)
                .nkInnerCard(radius: 16)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(item.1) \(item.2)")
            }
        }
    }

    private var footer: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
        return UFooter {
            layout {
                if type.isAccessibilitySize {
                    UPrimaryButton(title: "Részletek", hue: hue, action: onDetails)
                    quietButton
                } else {
                    quietButton
                    UPrimaryButton(title: "Részletek", hue: hue, action: onDetails)
                }
            }
        }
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
private struct USheetGround: View {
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
#endif
