import SwiftUI
import BoopCore
import BoopDesign

/// **The day's logged meals as one shelf** (owner, 2026-12-19: „a kártyás sorolás vagy egy kártyán sorolás a logolt
/// ételekre jobban tetszik, ahol van kcal, makró és AI score. koppintásra meg kaja részletek"; row 12,
/// `mezo-r36n9.421.17`). It replaces the hour grid on the Porcelán Étel page: one tray, a row per meal in the order
/// they were eaten — Atlas's score in front, the name, the three macros and the energy — and a tap opens the meal. One „+"
/// in the head logs a meal (now on today, at noon on a past day; the composer sets the time).
struct PEtelMealShelf: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var meals: [KVMeal] { model.meals.sorted { $0.hour < $1.hour } }
    /// The hour the „+" asks for: the next one on today (still to come, so the composer takes „now"), noon on a past day.
    private var addHour: Int { model.isToday ? Int((model.nowHour ?? 12).rounded(.down)) + 1 : 12 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 8) {
                PCGroupHead(model.isToday ? "Mai étkezések" : "Étkezések",
                            line: meals.isEmpty ? (model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzített étkezés.") : nil)
                Spacer(minLength: 0)
                PCRoundButton("plus", label: "Étkezés rögzítése", size: 40) { onAdd(addHour) }
            }
            if !meals.isEmpty {
                PCTray {
                    ForEach(Array(meals.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { PCRule(inset: 74) }
                        Button { onMeal(m.id) } label: { row(m, index: i) }
                            .buttonStyle(PCPress(tick: false))
                    }
                }
            }
        }
    }

    private func row(_ m: KVMeal, index: Int) -> some View {
        HStack(spacing: 12) {
            // Atlas's score leads the row (owner, 2026-12-19: no meal picture in front, the score there, with a rim
            // that catches the light)
            PEtelScoreSeal(score: m.score, delay: Double(index) * 0.5)
            VStack(alignment: .leading, spacing: 5) {
                Text(m.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2).multilineTextAlignment(.leading)
                // one line of values, all the same weight (owner, 2026-12-19: no time, the energy is not a subtitle):
                // protein, carbohydrate, fat, then the energy
                if !typeSize.isAccessibilitySize {
                    HStack(spacing: 10) {
                        PEtelMacroValue(macro: .protein, amount: m.p)
                        PEtelMacroValue(macro: .carbs, amount: m.c)
                        PEtelMacroValue(macro: .fat, amount: m.f)
                        PEtelMacroValue(macro: .kcal, amount: m.kcal)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                } else {
                    Text("\(m.kcal) kcal").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PEtelMealShelf.spoken(m))
        .accessibilityHint("Megnyitja az étkezést")
        .accessibilityAddTraits(.isButton)
    }

    /// What a meal row says to VoiceOver: name, the three macros, energy, the score (no time: owner, 2026-12-19).
    static func spoken(_ m: KVMeal) -> String {
        "\(m.name), fehérje \(m.p), szénhidrát \(m.c), zsír \(m.f) gramm, \(m.kcal) kilokalória"
            + (m.score.map { ", pontszám \($0)" } ?? "")
    }
}

/// Energy or one macro of a meal as a value: its own icon in its hue, then the number in ink (the energy with its
/// unit). The icon says which macro it is; the row's spoken label says it in words.
struct PEtelMacroValue: View {
    let macro: DayMacro
    let amount: Int

    /// The macro's own clay icon once it is drawn (`pc-ico-<key>`); until then the nearest icon of the set stands in.
    private var art: (picture: String, symbol: String, hue: PCHue) {
        switch macro {
        case .protein: ("pc-ico-protein", "bolt.fill", .protein)
        case .carbs: ("pc-ico-carbs", "leaf.fill", .carbs)
        case .fat: ("pc-ico-fat", "drop.fill", .fat)
        case .kcal: ("pc-ico-flame", "flame.fill", .food)
        }
    }

    var body: some View {
        let a = art
        HStack(spacing: 3) {
            Group {
                if PCIconSet.on, UIImage(named: a.picture) != nil {
                    Image(a.picture).resizable().scaledToFit().frame(width: 17, height: 17)
                } else {
                    PCSymbol(a.symbol).foregroundStyle(a.hue.text)
                }
            }
            .accessibilityHidden(true)
            Text(macro == .kcal ? "\(amount) kcal" : "\(amount)").monospacedDigit().foregroundStyle(PC.ink)
        }
        .font(.system(.footnote, design: .rounded).weight(.semibold))
        .lineLimit(1).fixedSize()
    }
}

/// **Atlas's score of a meal as a small seal:** the number on a soft disc of its hue, a rim filled as far as the
/// score reaches, and a glint that rests on the rim and runs around it every few seconds, one row after the other.
/// With Reduce Motion the glint only rests. No score: „–" on a plain disc, no rim, no glint.
struct PEtelScoreSeal: View {
    let score: Int?
    var size: CGFloat = 46
    /// Rows start their glint one after the other, never together.
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turned = false

    private var hue: PCHue {
        guard let s = score else { return .neutral }
        return s >= 65 ? .recovery : (s >= 45 ? .food : .load)
    }
    private var line: CGFloat { size * 0.085 }

    var body: some View {
        ZStack {
            Circle().fill(hue.soft)
            if let score {
                Circle().inset(by: line / 2).stroke(hue.text.opacity(0.16), lineWidth: line)
                Circle().inset(by: line / 2).trim(from: 0, to: CGFloat(min(max(score, 0), 100)) / 100)
                    .stroke(hue.strong, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                // the glint: a short bright arc on the rim; only its rotation animates, its size never changes
                Circle().inset(by: line / 2)
                    .stroke(AngularGradient(stops: [.init(color: .white.opacity(0), location: 0),
                                                    .init(color: .white.opacity(0.95), location: 0.07),
                                                    .init(color: .white.opacity(0), location: 0.16),
                                                    .init(color: .white.opacity(0), location: 1)], center: .center),
                            lineWidth: line)
                    .rotationEffect(.degrees(turned ? 580 : 220))
                    .blendMode(.plusLighter)
            }
            Text(score.map(String.init) ?? "–").font(PCFont.number(size * 0.38, .semibold, relativeTo: .footnote))
                .foregroundStyle(hue.text)
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear {
            guard score != nil, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.5).delay(2.6 + delay).repeatForever(autoreverses: false)) { turned = true }
        }
    }
}
