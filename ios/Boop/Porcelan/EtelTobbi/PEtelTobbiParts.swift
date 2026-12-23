import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the small parts of the two food-setting sheets (Átépítés 16, `mezo-r36n9.421.62`).

/// **How the day's energy splits:** the grams with their own clay icon, and under them one bar cut in the macros' hues,
/// each piece as wide as its share with the percent written in it. The largest text sizes list them as rows.
struct PDietMacroBar: View {
    let macros: [PDietMacro]
    @Environment(\.dynamicTypeSize) private var typeSize

    private func hue(_ m: DayMacro) -> PCHue { m == .protein ? .protein : (m == .fat ? .fat : .carbs) }

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(macros, id: \.name) { m in
                    HStack(spacing: 10) {
                        PEtelMacroIcon(macro: m.macro, size: 34)
                        Text("\(m.grams)\u{00A0}g, \(m.percent)%").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    }
                }
            }
        } else {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ForEach(macros, id: \.name) { m in
                        HStack(spacing: 6) {
                            PEtelMacroIcon(macro: m.macro, size: 26)
                            Text("\(m.grams)\u{00A0}g").font(PCFont.number(19, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                                .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                GeometryReader { g in
                    let room = max(0, g.size.width - 4)
                    HStack(spacing: 2) {
                        ForEach(macros, id: \.name) { m in
                            Rectangle().fill(hue(m.macro).strong)
                                .overlay {
                                    // a very thin piece keeps its width and leaves its number out
                                    if m.share >= 0.1 {
                                        Text("\(m.percent)%").font(.system(.footnote, design: .rounded).weight(.bold)).monospacedDigit()
                                            .foregroundStyle(Color(hex: 0x1B2A3A)).lineLimit(1).minimumScaleFactor(0.7)
                                    }
                                }
                                .frame(width: room * m.share)
                        }
                    }
                    .clipShape(Capsule())
                }
                .frame(height: 26)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }
}

/// A value set on a ruler, with its picture and name over it.
struct PFoodScaleGroup<Seat: View, Scale: View>: View {
    let title: String
    let seat: Seat
    let scale: Scale
    init(_ title: String, @ViewBuilder seat: () -> Seat, @ViewBuilder scale: () -> Scale) {
        self.title = title; self.seat = seat(); self.scale = scale()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                seat
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title).accessibilityAddTraits(.isHeader)
            scale
        }
    }
}

/// The settings could not be read or counted: what is wrong, why, and the retry.
struct PFoodSettingsProblem: View {
    let text: String
    var detail: FoodFetchError?
    var retry: (() -> Void)?
    var body: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCAtlasNote(title: text, text: detail.map(etelProblemLine) ?? "")
            if let retry { PCRoundButton("arrow.clockwise", label: "Újra", action: retry) }
        }
    }
}

struct PFoodSettingsLoading: View {
    let label: String
    var body: some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 12) { PCBone(width: 170, height: 40); PCBone(height: 20); PCBone(height: 26, radius: 13) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
}

/// `PCScale` as ONE adjustable element for VoiceOver, with its name and its value; a swipe up or down steps it, as the
/// `Stepper` it replaces does.
struct PFoodScale: View {
    let label: String
    let value: Double
    let step: Double
    let range: ClosedRange<Double>
    let hue: PCHue
    let format: (Double) -> String
    let onChange: @MainActor @Sendable (Double) -> Void

    var body: some View {
        PCScale(label: label, value: value, step: step, range: range, hue: hue, format: format, onChange: onChange)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label): \(format(value))")     // spoken as the kit's other rulers
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: onChange(VKScale.snap(value + step, step: step, range: range))
                case .decrement: onChange(VKScale.snap(value - step, step: step, range: range))
                default: break
                }
            }
    }
}
