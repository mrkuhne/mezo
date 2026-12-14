import SwiftUI
import BoopCore
import BoopDesign

/// Set by the Atrium shell on its five main pages: a page that has an Atrium face shows it instead of its own head,
/// week strip and ground (the shell draws the header, the shared day and the room behind it).
private struct AtriumHostedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var atriumHosted: Bool {
        get { self[AtriumHostedKey.self] }
        set { self[AtriumHostedKey.self] = newValue }
    }
}

/// **Étel in the Atrium** (mezo-r36n9.428): how do I eat, and how does it fit my day? In front of the window two glass
/// instruments float at different depths — the energy arch (eaten against the day's frame, with what was burned) beside
/// the three macros, and the day's score as a small ring on the arch's shoulder. The floor carries what `KajaPage`
/// carries, in the same order: analyses on their way, quality and glucose, the search door, the weekly menu, the goals,
/// macros, net energy, the estimated glucose line, every quality factor and the day's hour grid with its „+".
///
/// It is a face only: `KajaRoot` keeps the store, the loads, every pushed page and sheet; the callbacks are the same.
struct AtriumEtelPage: View {
    let model: KVModel
    let stale: Bool
    let onPick: (String) -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    let onRefresh: @MainActor () async -> Void
    @State private var grams = true
    @Environment(AtriumChrome.self) private var chrome

    var body: some View {
        AtriumPage(room: .etel, onRefresh: onRefresh) { m in
            hero(m)
        } floor: {
            floor
        }
        .onAppear { publishMarks(); follow() }
        .onChange(of: model.date) { _, _ in publishMarks() }
        .onChange(of: model.week.map(\.date)) { _, _ in publishMarks() }
        .onChange(of: chrome.day) { _, _ in if chrome.room == .etel { follow() } }
        .onChange(of: chrome.room) { _, r in if r == .etel { follow() } }
    }

    /// The shared day leads: when it differs from the shown day, the store reads it.
    private func follow() {
        if chrome.ymd != model.date { onPick(chrome.ymd) }
    }

    /// The week strip's marks on Étel: each day's score as a part-filled ring.
    private func publishMarks() {
        var marks: [String: ATDayMark] = [:]
        for d in model.week { if let s = d.score { marks[d.date] = .part(Double(s) / 100) } }
        chrome.marks[.etel] = marks
    }

    // MARK: Hero

    private func hero(_ m: ATSceneMetrics) -> some View {
        let fraction: Double? = model.kcalGoal > 0 ? Double(model.eaten) / Double(model.kcalGoal) : nil
        let dial = min(150, m.width * 0.36)
        // round 3: the score sits on its own block above the energy block (it used to hang over the macros)
        return VStack(alignment: .trailing, spacing: 10) {
            Spacer(minLength: 0)
            scoreRing.padding(.trailing, AT.margin)
            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(spacing: 4) {
                        ATArchDial(fraction: fraction, value: "\(model.eaten)", unit: "kcal", label: "Megevett",
                                   hue: .sand, width: dial)
                        // round 3 text diet: the frame and the burn as glyphs; the words go to VoiceOver
                        HStack(spacing: 10) {
                            Label("\(model.kcalGoal)", systemImage: "scope")
                            if let b = model.burned { Label("\(b)", systemImage: "flame.fill") }
                        }
                        .font(.caption.weight(.medium)).foregroundStyle(AT.ink2).labelStyle(ATTightLabel())
                        .accessibilityElement(children: .ignore).accessibilityLabel(energyLine)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                    Rectangle().fill(AT.hairline).frame(width: 1).padding(.vertical, 10).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 12) {
                        macro("Fehérje", model.protein, model.proteinGoal, .protein)
                        macro("Szénhidrát", model.carbs, model.carbsGoal, .carbs)
                        macro("Zsír", model.fat, model.fatGoal, .fat)
                    }
                    .frame(maxWidth: .infinity)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16).padding(.vertical, 16)
                .atSlab(radius: AT.slabRadius)
                .padding(.horizontal, AT.margin)
                .padding(.bottom, 6)
            }
        }
    }

    private var energyLine: String {
        var parts = ["\(model.kcalGoal) kcal keret"]
        if let b = model.burned { parts.append("\(b) égetve") }
        return parts.joined(separator: " · ")
    }

    private func macro(_ name: String, _ value: Double, _ goal: Double, _ hue: ATHue) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(name).font(.caption.weight(.semibold)).foregroundStyle(AT.ink2)
                Spacer(minLength: 4)
                Text("\(Int(value.rounded()))").font(.atNumber(15, relativeTo: .subheadline)).foregroundStyle(AT.ink)
                    + Text(goal > 0 ? " / \(Int(goal.rounded())) g" : " g").font(.caption2).foregroundStyle(AT.ink3)
            }
            ATLevel(fraction: goal > 0 ? value / goal : nil, hue: hue, height: 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(Int(value.rounded())) gramm" + (goal > 0 ? ", cél \(Int(goal.rounded())) gramm" : ""))
    }

    /// The day's score on the arch's shoulder; locked until enough is logged, and it opens what the score is made of.
    private var scoreRing: some View {
        Button { onOpen(.score) } label: {
            VStack(spacing: 3) {
                ATRing(fraction: model.locked ? nil : model.score.map { Double($0) / 100 }, hue: .sage, size: 58, line: 4) {
                    if model.locked {
                        Image(systemName: "lock").font(.system(size: 15, weight: .regular)).foregroundStyle(AT.ink3)
                    } else {
                        Text(model.score.map(String.init) ?? "–").font(.atNumber(21, relativeTo: .title3)).foregroundStyle(AT.ink)
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 12)
            .atSlab(RoundedRectangle(cornerRadius: 24, style: .continuous), interactive: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.locked ? "Étel-pontszám, még zárva, rögzíts még \(model.kcalToUnlock) kcal-t"
                            : "Étel-pontszám: \(model.score.map(String.init) ?? "nincs")" + (model.score != nil && !model.summary.isEmpty ? ". \(model.summary)" : ""))
        .accessibilityHint("Megnyitja, miből áll a pontszám")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Floor

    @ViewBuilder private var floor: some View {
        VStack(alignment: .leading, spacing: 10) {
            if stale {
                ATChip(text: "Nincs net — a legutóbb mentett állapot", symbol: "wifi.slash")
            }
            // round 3 text diet: the day's sentence is gone (the ring and the bars say it; VoiceOver reads it on the ring);
            // only what is missing for the score stays, as a lock and a number
            if model.locked && model.isToday {
                ATChip(text: "+\(model.kcalToUnlock) kcal", symbol: "lock")
                    .accessibilityLabel("Rögzíts még \(model.kcalToUnlock) kcal-t a mai pontszámhoz")
            }
        }
        .padding(.horizontal, AT.margin)
        .atArrive(0)

        VStack(spacing: VK.gap) {
            if !pending.isEmpty { KajaJobCards(cards: pending, online: online, onAction: onCard) }
            KVSmallCards(model: model)
            KVSearchButton(onOpen: { onOpen(.search) })
            if let menu { KVWeekCard(menu: menu, onOpen: onWeek) }
            KVGoalsCard(model: model, onOpen: { onOpen(.goals) })
            KVMacroCard(model: model, grams: $grams)
            KVNetEnergyCard(model: model)
            if !model.meals.isEmpty { KVGlucoseCard(model: model, onMeal: onMeal) }
        }
        .padding(.horizontal, 16)

        ATSection(title: "Minőségi tényezők", inset: false) {
            KVFactorList(factors: KVFactor.all(model.factors), onTap: onFactor).padding(.horizontal, 16)
        }

        ATSection(title: "Idővonal", inset: false) {
            VStack(alignment: .leading, spacing: 12) {
                if model.meals.isEmpty {
                    Text(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzített étkezés.")
                        .font(.subheadline).foregroundStyle(AT.ink3).frame(maxWidth: .infinity, alignment: .leading)
                }
                KVDayGrid(model: model, onMeal: onMeal, onAdd: onAdd)
            }
            .padding(.horizontal, 16)
        }
    }
}

/// Étel before its first read lands, or when it cannot: the instruments as bones, or why there is nothing.
struct AtriumEtelEmpty: View {
    let problem: FoodFetchError?
    let loading: Bool
    let onRetry: () -> Void
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        AtriumPage(room: .etel) { _ in
            VStack {
                Spacer(minLength: 0)
                HStack(spacing: 18) {
                    ATBone(width: 120, height: 60, radius: 30)
                    VStack(alignment: .leading, spacing: 14) { ATBone(width: 110); ATBone(width: 90); ATBone(width: 100) }
                }
                .frame(maxWidth: .infinity).padding(.vertical, 26)
                .atSlab(radius: AT.slabRadius)
                .padding(.horizontal, AT.margin).padding(.bottom, 6)
                .opacity(waiting ? 1 : 0.5)
                .accessibilityHidden(true)
            }
        } floor: {
            if waiting {
                VStack(alignment: .leading, spacing: 14) {
                    ATBone(width: 230, height: 16); ATBone(width: 180)
                    ATBone(height: 90, radius: 22).padding(.top, 10)
                    ATBone(height: 60, radius: 22)
                }
                .padding(.horizontal, AT.margin)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Töltöm a napot")
            } else {
                ATEmpty(glyph: .etel, title: problem == .offline ? "Nincs net" : "Most nem érem el",
                        text: problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                        button: "Újra", action: onRetry)
                    .padding(.horizontal, AT.margin)
            }
        }
    }
}

/// Icon and value close together (the text diet's glyph + number pairs).
struct ATTightLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) { configuration.icon.foregroundStyle(AT.ink3); configuration.title }
    }
}
