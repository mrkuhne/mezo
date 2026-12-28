import SwiftUI
import BoopCore
import BoopDesign

/// **The meal moment** (mezo-r36n9.240), Porcelán face: a saved meal with a score, over the page he was on. The title
/// is the meal's name, the one scene beside it (eating); Atlas's score is the big seal of the meal rows
/// (`PEtelScoreSeal`'s look: the number, a rim filled as far as the score, a small still spark), under it the verdict
/// and the four values in one line; the quiet lines that still matter („a fotó még a telefonon vár") with their icon.
/// The sheet lands, then the rim fills once in a second with one light tap; a tap on the sheet finishes it, Reduce
/// Motion shows the end at once. „Részletek" opens the meal's page, the close goes back.
struct PMealMomentSheet: View {
    let moment: MealMoment
    let onDetails: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var fill: Double
    @State private var told: Bool
    @State private var tapped = 0
    @AccessibilityFocusState private var scoreFocused: Bool

    private let result: MealResult

    init(moment: MealMoment, onDetails: @escaping () -> Void) {
        self.moment = moment; self.onDetails = onDetails
        result = MealResult(score: moment.meal.score ?? 0)
        let still = UIAccessibility.isReduceMotionEnabled
        _fill = State(initialValue: still ? 1 : 0)
        _told = State(initialValue: still)
    }

    var body: some View {
        PCSheetPage(mealTitle(moment.meal, slotLabel: etelSlotLabel(moment.meal.slot)), scene: "etkezik",
                    closeLabel: "Vissza a naphoz", onClose: { dismiss() }) {
            VStack(spacing: 16) {
                PMealScoreBig(points: result.points, word: result.word, fill: fill)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(result.points) pont a százból, Atlas értékelése")
                    .accessibilityFocused($scoreFocused)
                Text(result.verdict).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .opacity(told ? 1 : 0.01)
                let m = moment.meal.macros
                PMealMacroTiles(kcal: m.kcal, p: m.p, c: m.c, f: m.f, big: true)
            }
            .frame(maxWidth: .infinity)
            ForEach(moment.quiet, id: \.self) { line in
                PMealWellLine(symbol: "clock", text: line)
            }
        } foot: {
            PCPrimaryButton("Részletek", symbol: "chevron.right") { settle(); onDetails() }
                .opacity(told ? 1 : 0.01)
                .allowsHitTesting(told)   // until it shows, a tap only finishes the pass
        }
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { if !told { settle() } })
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(moment.quiet.isEmpty ? 570 : 640), .large])
        .presentationBackground { PCGround(lean: .pale).environment(\.pcSkin, .etel) }
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
        .environment(\.pcSkin, .etel)
        .vkScheme()
        .sensoryFeedback(.impact(weight: .light), trigger: tapped)
        .task {
            scoreFocused = true
            guard !told else { return }
            try? await Task.sleep(for: .seconds(CeremonyClock.mealLanding))   // the sheet lands first
            guard !Task.isCancelled, !told else { return }
            withAnimation(.easeOut(duration: CeremonyClock.mealTold)) { fill = 1 }
            try? await Task.sleep(for: .seconds(CeremonyClock.mealTold))
            guard !Task.isCancelled, !told else { return }
            tapped += 1
            withAnimation(.easeOut(duration: CeremonyClock.mealTotal - CeremonyClock.mealTold)) { told = true }
        }
    }

    /// A tap (or „Részletek") finishes the pass at once.
    private func settle() {
        guard !told else { return }
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { fill = 1; told = true }
        tapped += 1
    }
}

/// Atlas's score, big: the meal rows' seal grown to the moment's hero, its rim drawn as far as `fill` of the score.
struct PMealScoreBig: View {
    let points: Int
    let word: String
    let fill: Double
    var size: CGFloat = 132

    private var hue: PCHue { points >= 65 ? .recovery : (points >= 45 ? .food : .load) }
    private var line: CGFloat { size * 0.075 }

    var body: some View {
        ZStack {
            Circle().fill(hue.soft)
            Circle().inset(by: line / 2).stroke(hue.text.opacity(0.16), lineWidth: line)
            Circle().inset(by: line / 2).trim(from: 0, to: CGFloat(min(max(points, 0), 100)) / 100 * fill)
                .stroke(hue.strong, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: -2) {
                Text("\(points)").font(PCFont.number(size * 0.36, .semibold, relativeTo: .largeTitle))
                Text(word).font(.system(size: size * 0.115, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(hue.text).dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .topTrailing) {
            PCSymbol("sparkle", size: size * 0.2).foregroundStyle(hue.strong)
                .offset(x: size * 0.04, y: -size * 0.04)
        }
    }
}
