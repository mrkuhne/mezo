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
    private var addHour: Int { Self.addHour(isToday: model.isToday, nowHour: model.nowHour) }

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
            // Atlas's score leads the row (owner, 2026-12-19: no meal picture in front, the score there, with a
            // small spark on its corner)
            PEtelScoreSeal(score: m.score)
            VStack(alignment: .leading, spacing: 5) {
                Text(m.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2).multilineTextAlignment(.leading)
                // one line of values, all the same weight (owner, 2026-12-19: no time, the energy is not a subtitle):
                // protein, carbohydrate, fat, then the energy
                if !typeSize.isAccessibilitySize {
                    // one line where it fits; the energy drops under the macros on a narrow phone with big numbers
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { macros(m); PEtelMacroValue(macro: .kcal, amount: m.kcal) }
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 10) { macros(m) }
                            PEtelMacroValue(macro: .kcal, amount: m.kcal)
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                } else {
                    // large text: the same four values in words, free to wrap
                    Text("fehérje \(m.p) g · szénhidrát \(m.c) g · zsír \(m.f) g · \(m.kcal) kcal")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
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

    @ViewBuilder private func macros(_ m: KVMeal) -> some View {
        PEtelMacroValue(macro: .protein, amount: m.p)
        PEtelMacroValue(macro: .carbs, amount: m.c)
        PEtelMacroValue(macro: .fat, amount: m.f)
    }

    /// The hour the „+" asks for: the next one on today (still to come, so the composer takes „now"), noon on a past day.
    static func addHour(isToday: Bool, nowHour: Double?) -> Int {
        isToday ? Int((nowHour ?? 12).rounded(.down)) + 1 : 12
    }

    /// What a meal row says to VoiceOver: name, the three macros, energy, the score (no time: owner, 2026-12-19).
    static func spoken(_ m: KVMeal) -> String {
        "\(m.name), fehérje \(m.p), szénhidrát \(m.c), zsír \(m.f) gramm, \(m.kcal) kilokalória"
            + (m.score.map { ", pontszám \($0)" } ?? "")
    }
}

/// Energy or one macro of a meal as a value: its own icon, then the number in ink (the energy with its unit). The
/// icon says which macro it is; the row's spoken label says it in words.
struct PEtelMacroValue: View {
    let macro: DayMacro
    let amount: Int

    var body: some View {
        HStack(spacing: 3) {
            PEtelMacroIcon(macro: macro, size: 17)
            Text(macro == .kcal ? "\(amount) kcal" : "\(amount)").monospacedDigit().foregroundStyle(PC.ink)
        }
        .font(.system(.footnote, design: .rounded).weight(.semibold))
        .lineLimit(1).fixedSize()
    }
}

/// **A macro's own clay icon** (owner, 2026-12-19: „kapjon saját ikont a makró"): the drumstick for protein, the loaf
/// for carbohydrate, the avocado for fat, the flame for energy — the same picture on the meal rows, the three macro
/// tiles and the search rows. With the icon set off (the old look's symbols) the plain symbol in the macro's hue.
struct PEtelMacroIcon: View {
    let macro: DayMacro
    var size: CGFloat = 17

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
        Group {
            if PCIconSet.on {
                Image(a.picture).resizable().scaledToFit().frame(width: size, height: size)
            } else {
                Image(systemName: a.symbol).font(.system(size: size * 0.8, weight: .bold)).foregroundStyle(a.hue.text)
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

/// **Atlas's score of a meal as a small seal:** the number on a soft disc of its hue, a rim filled as far as the
/// score reaches, and a small spark on its top right corner — Atlas gave this number (owner, 2026-12-19: „a jobb
/// felső sarkában legyen egy pici spark szerűség, nem kell mozognia"). Nothing moves. No score: „–" on a plain
/// disc, no rim, no spark.
struct PEtelScoreSeal: View {
    let score: Int?
    var size: CGFloat = 46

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
            }
            Text(score.map(String.init) ?? "–").font(PCFont.number(size * 0.38, .semibold, relativeTo: .footnote))
                .foregroundStyle(hue.text)
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .topTrailing) {
            if score != nil {
                PCSymbol("sparkle").font(.system(size: size * 0.24, weight: .bold)).foregroundStyle(hue.strong)
                    .offset(x: size * 0.08, y: -size * 0.08)
            }
        }
        .accessibilityHidden(true)
    }
}
