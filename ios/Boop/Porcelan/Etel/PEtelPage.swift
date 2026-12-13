import SwiftUI
import BoopCore
import BoopDesign

/// **Étel in Porcelán** (experiment mezo-r36n9.438): „how do I eat". The same dumb-view contract as `KajaPage`
/// (`KajaRoot` keeps every store, sheet, destination and the day) — only the face is new:
/// Glance = the shared header, the week strip with the day-score rings, the day's food score on its plate with the
/// plate object beside it and „what is still open today";
/// Explore = background captures, quality · glucose, the search door, the weekly menu, energy and macros, the
/// estimated glucose day, goals, every quality factor, and the day on its hour grid with a „+" on every hour.
struct PEtelPage: View {
    let model: KVModel
    let stale: Bool
    let onClose: () -> Void
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    /// nil = no running Rutin, so there is no weekly menu.
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    /// Today's `yyyy-MM-dd` (so the strip marks the real today even while a past day is shown).
    var today = ""
    var onToday: () -> Void = {}
    /// A week before (-1) or after (+1), asked by a drag on the strip.
    var onShift: (Int) -> Void = { _ in }

    @Environment(\.openAccount) private var openAccount
    @Environment(\.pcTabRoot) private var tabRoot
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var grams = true

    var body: some View {
        PCPage(tab: .etel, lean: nil) {
            PCHeader(isToday: model.isToday, onCalendar: onCalendar, onSettings: openAccount, onToday: onToday) {
                // pushed as a room (not the tab root) the page keeps a way back
                if !tabRoot { PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onClose) }
            }
        } content: {
            PCWeekStrip(days: weekDays, hue: .food, onPick: onPick, onShift: onShift)
                .padding(.bottom, -8)
            if stale {
                Label("Nincs net — a legutóbb mentett állapot", systemImage: "wifi.slash")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).padding(.top, -12)
            }
            hero
            if !pending.isEmpty { PEtelJobCards(cards: pending, online: online, onAction: onCard) }
            Group {
                readouts
                searchDoor
                if let menu { PEtelWeekDoors(menu: menu, onOpen: onWeek) }
            }
            Group {
                energy
                macros
                if !model.meals.isEmpty { glucose }
            }
            Group {
                goals
                factors
                timeline
            }
        }
    }

    // MARK: - The week

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    /// The server's week with its ring marks; the strip's own Monday-first week when the read came without one.
    private var weekDays: [VKWeekDay] {
        guard !model.week.isEmpty else { return pcWeek(selected: pcDate(model.date) ?? Date()) }
        return model.week.enumerated().map { i, d in
            let number = String(Int(d.date.suffix(2)) ?? 0)
            let letter = Self.letters[i % 7]
            let mark: VKWeekDay.Mark = d.score.map { .ring(Double($0) / 100) } ?? .none
            let spoken = d.score.map { "pontszám \($0)" } ?? (d.locked ? "zárva" : "nincs pontszám")
            return VKWeekDay(date: d.date, letter: letter, number: number, isToday: d.date == today,
                             isSelected: d.date == model.date, mark: mark, accessibility: "\(letter) \(number), \(spoken)")
        }
    }

    // MARK: - Hero: the food score on its plate

    private var heroWord: String {
        if model.locked { return "Még zárva" }
        return model.dayWord.map(kajaSentence) ?? "Nincs pontszám"
    }

    private var heroSentence: Text {
        if model.locked {
            return model.isToday
                ? Text("Rögzíts még **\(model.kcalToUnlock) kcal**-t a mai pontszámhoz.")
                : Text("Kevés rögzítés ezen a napon.")
        }
        if model.score != nil { return Text(model.summary) }
        return Text(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")
    }

    private var hero: some View {
        let dialSize: CGFloat = typeSize.isAccessibilitySize ? 150 : 168
        let dial = PCDial(value: model.locked ? nil : model.score.map(Double.init), hue: .food, size: dialSize,
                          accessibilityName: "Étel-pontszám")
        return VStack(spacing: PC.gap) {
            Button { onOpen(.score) } label: {
                PCTile {
                    VStack(spacing: 14) {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .bottom, spacing: 6) {
                                dial
                                PCObject("pc-obj-etel", fallback: "fork.knife", hue: .food, size: 96)
                            }
                            dial
                        }
                        .frame(maxWidth: .infinity)
                        VStack(spacing: 4) {
                            Text(heroWord).font(PCFont.group).foregroundStyle(PC.ink)
                            heroSentence.font(PCFont.body).foregroundStyle(PC.ink2)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                        remaining
                    }
                }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Étel-pontszám, \(model.locked ? "zárva" : (model.score.map { "\($0) pont" } ?? "nincs pontszám")). \(heroWord)")
            .accessibilityHint("Megnyitja, miből áll a pontszám")
        }
    }

    /// What is still open today — worked out from the goals, never a made-up number.
    @ViewBuilder private var remaining: some View {
        if model.isToday, model.kcalGoal > 0 {
            let leftKcal = model.kcalGoal - model.eaten
            let leftProtein = Int((model.proteinGoal - model.protein).rounded())
            PCWell(padding: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Még hátra mára").pcLabel()
                    if leftKcal > 0 {
                        HStack(spacing: 24) {
                            PCStat("Energia", value: huInt(leftKcal), unit: "kcal", hue: .food, size: 22)
                            if leftProtein > 0 { PCStat("Fehérje", value: "\(leftProtein)", unit: "g", hue: .protein, size: 22) }
                            Spacer(minLength: 0)
                        }
                    } else {
                        Text("A mai energiacélt elérted.").font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Quality · glucose

    private var readouts: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PC.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PC.gap))
        return layout {
            readout("Minőség", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                    sub: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", fraction: model.qualityFraction)
            readout("Vércukorhatás", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                    sub: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                    fraction: max(0.05, 1 - Double(model.spikes) / 3))
        }
    }

    private func readout(_ title: String, value: String?, sub: String, fraction: Double) -> some View {
        PCWell(padding: 14, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).pcLabel()
                if let value {
                    Text(value).font(PCFont.display(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                        .lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                    PEtelTicks(fraction: fraction)
                    Text(sub).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("–").font(PCFont.display(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink3)
                    Text(model.locked ? "zárva" : "nincs adat").font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Search door

    private var searchDoor: some View {
        Button { onOpen(.search) } label: {
            PCTile(padding: 14) {
                HStack(spacing: 12) {
                    PCGlyphSeat("magnifyingglass", hue: .action, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Receptek, ételek, kamra").font(PCFont.tile).foregroundStyle(PC.ink)
                        Text("Keress, és egy érintéssel rögzítsd").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a kereső oldalt")
    }

    // MARK: - Energy

    private var energy: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        let goal = model.kcalGoal
        return VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Energia", line: model.burned == nil ? "Evett energia, mozgásadat nélkül" : "Evett és égetett energia")
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    PCStat("Evett", value: huInt(model.eaten), unit: "kcal", hue: .food, size: 34)
                    Spacer(minLength: 8)
                    if goal > 0 { PCStat("Cél", value: huInt(goal), unit: "kcal", size: 22) }
                }
                if goal > 0 { PCBar(fraction: Double(model.eaten) / Double(goal), hue: .food, height: 10) }
                HStack(alignment: .firstTextBaseline) {
                    PCStat("Égetett", value: model.burned.map { huInt($0) } ?? "–", unit: model.burned == nil ? nil : "kcal", size: 22)
                    Spacer(minLength: 8)
                    if model.burned != nil { PCStat("Nettó", value: huInt(net), unit: "kcal", size: 22) }
                }
                // The scale shows as soon as either side has a number (owner 2026-12-08).
                if model.burned != nil || model.eaten > 0 { PEtelNetScale(net: Double(net)) }
            }
        }
    }

    // MARK: - Macros

    private var macros: some View {
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 18)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 8) {
                PCGroupHead("Makrók", line: grams ? "grammban, a céltól számolva" : "az energia százalékában")
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    PCChip("g", selected: grams) { withAnimation(PCMotion.micro) { grams = true } }
                    PCChip("%", selected: !grams) { withAnimation(PCMotion.micro) { grams = false } }
                }
            }
            layout {
                macroColumn("Fehérje", model.protein, model.proteinGoal, .protein, kcalPer: 4, total: total)
                macroColumn("Szénhidrát", model.carbs, model.carbsGoal, .carbs, kcalPer: 4, total: total)
                macroColumn("Zsír", model.fat, model.fatGoal, .fat, kcalPer: 9, total: total)
            }
        }
    }

    private func macroColumn(_ name: String, _ v: Double, _ goal: Double, _ hue: PCHue, kcalPer: Double, total: Double) -> some View {
        let pct = Int((v * kcalPer / max(total, 1) * 100).rounded())
        return VStack(spacing: 8) {
            // a goal of 0 never divides: the arc stays empty and the number still reads
            PCDial(value: goal > 0 ? v : 0, max: goal > 0 ? goal : 1, hue: hue, size: 96,
                   valueText: grams ? "\(Int(v))" : "\(pct)", unit: grams ? "g" : "%", accessibilityName: name)
            Text(name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
            Text("cél \(Int(goal)) g").font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Glucose day

    private var glucose: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                PCGroupHead("Vércukorhatás ma", line: "étkezésenként, becsülve")
                Spacer(minLength: 8)
                PCStatusPill("becsült", hue: .neutral).padding(.top, 4)
            }
            PCWell(padding: 14, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 12) {
                    PEtelGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                        .frame(height: 132)
                    HStack(spacing: 14) {
                        legend(PC.recovery, "szépen simít")
                        legend(PC.carbs, "szelídebb domb")
                        legend(PC.load, "megdobja")
                    }
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
            }
        }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(t).font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    // MARK: - Goals

    private var goals: some View {
        let (met, of) = model.goalsMet
        return VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Étel-célok", line: of == 0 ? nil : "\(met) / \(of) teljesült", door: "Részletek") { onOpen(.goals) }
            Button { onOpen(.goals) } label: {
                PCTile {
                    VStack(alignment: .leading, spacing: 16) {
                        goalGroup("Energia és makrók", model.goalsEnergy)
                        goalGroup("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                        goalGroup("Ne lépd túl", model.goalsLimit)
                    }
                }
            }
            .buttonStyle(PCPress())
            .accessibilityHint("Megnyitja az Étel-célokat")
        }
    }

    @ViewBuilder private func goalGroup(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title).pcLabel()
                    Spacer()
                    if more > 0 { Text("+\(more) további cél").font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink3) }
                }
                ForEach(goals) { PEtelGoalRow(goal: $0) }
            }
        }
    }

    // MARK: - Quality factors

    private var factors: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Minőségi tényezők", line: "Mindegyik megmutatja, mennyit ad vagy von le a napból")
            PCTray {
                let all = KVFactor.all(model.factors)
                ForEach(Array(all.enumerated()), id: \.element.id) { i, f in
                    if i > 0 { PCRule(inset: 66) }
                    Button { onFactor(f) } label: { PEtelFactorRow(factor: f) }
                        .buttonStyle(PCPress(tick: false))
                }
            }
        }
    }

    // MARK: - The day on its hours

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Idővonal", line: model.meals.isEmpty
                        ? (model.isToday ? "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." : "Erre a napra nincs rögzített étkezés.")
                        : "A + jellel bármelyik órára rögzíthetsz")
            PEtelDayGrid(model: model, onMeal: onMeal, onAdd: onAdd)
        }
    }
}

// MARK: - Loading and error (KajaRoot's own states)

/// The first read of a day is on its way, or failed: the one-row header and the strip stay (the day can still be
/// changed), the body is quiet bones or a calm error tile with „Újra". Never a made-up number.
struct PEtelStateFace: View {
    let problem: FoodFetchError?
    let loading: Bool
    /// The day being asked for.
    let shown: Date
    let isToday: Bool
    let onClose: () -> Void
    let onPick: (String) -> Void
    let onShift: (Int) -> Void
    let onCalendar: () -> Void
    let onToday: () -> Void
    let onRetry: () -> Void

    @Environment(\.openAccount) private var openAccount
    @Environment(\.pcTabRoot) private var tabRoot
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        PCPage(tab: .etel, lean: nil) {
            PCHeader(isToday: isToday, onCalendar: onCalendar, onSettings: openAccount, onToday: onToday) {
                if !tabRoot { PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onClose) }
            }
        } content: {
            PCWeekStrip(days: pcWeek(selected: shown), hue: .food, onPick: onPick, onShift: onShift)
                .padding(.bottom, -8)
            if waiting { PEtelSkeleton() } else { errorTile }
        }
    }

    private var errorTile: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat(problem == .offline ? "wifi.slash" : "exclamationmark.triangle", hue: .load, size: 40)
                Text(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.")
                    .font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            PCSecondaryButton("Újra", symbol: "arrow.clockwise", action: onRetry)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PC.tilePadding)
        .background { PCPressed(radius: PC.tileRadius) }
        .accessibilityElement(children: .contain)
    }
}

/// Bones in the shape of what comes: the score plate, two readings, a door, a macro row.
struct PEtelSkeleton: View {
    var body: some View {
        VStack(spacing: PC.gap) {
            VStack(spacing: 14) {
                PCBone(width: 168, height: 168, radius: 84)
                PCBone(width: 130, height: 18)
                PCBone(width: 220, height: 12)
            }
            .frame(maxWidth: .infinity)
            .padding(PC.tilePadding)
            .background { PCRaised() }
            HStack(spacing: PC.gap) {
                PCBone(height: 96, radius: PC.tileRadius)
                PCBone(height: 96, radius: PC.tileRadius)
            }
            PCBone(height: 68, radius: PC.tileRadius)
            PCBone(height: 150, radius: PC.tileRadius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap betöltése folyamatban")
    }
}
