import SwiftUI
import BoopCore
import BoopDesign

// Étel — the Tengerszem face of the food page (design experiment mezo-r36n9.432, guide §6 row "Étel").
//
// The host (`KajaRoot`, `Kaja/KajaPage.swift`) keeps every store, loader, sheet, push and toast; this file only draws.
//  · glance, over the lake: Atlas's one sentence, the day's food score as a tarn, net energy, „Étkezés rögzítése"
//  · jobs right under it: what Atlas is still analysing or waits for one look (never folded)
//  · explore, on the open ground: the day's meals (the full hour grid folded), Makrók, Célok, Minőség +
//    Vércukorhatás with the estimated glucose curve
//  · deep dive: every quality factor (folded) and the doors (Receptek · Ételek · Kamra, Heti menü, Bevásárlólista)
// The sections live in `TSEtelSections.swift`.

extension KajaRoot {
    /// The Tengerszem face (guide §10): the same values and routes the old page gets, drawn from the kit.
    var tsFace: some View { TSEtelFace(input: tsInput) }
}

/// What the Étel face draws and where its controls lead — handed over by the host (`KajaRoot.tsInput`), so the
/// face never reaches into the host's state and copies none of its logic.
struct TSEtelInput {
    /// The shown day; nil while the first read is in flight or failed.
    var model: KVModel?
    /// Nothing to show yet and no problem: the skeleton (also under `-holdLoading YES`).
    var waiting: Bool
    var problem: FoodFetchError?
    /// A cached day is shown because the fresh read failed or is still in flight.
    var stale: Bool
    var pending: [PendingDraft]
    var online: Bool
    /// nil = no running Rutin season (or the menu area is hidden): no weekly menu, no shopping list.
    var menu: EvadMenuStore?
    var onClose: () -> Void
    var onCalendar: () -> Void
    var onOpen: (KajaRoot.Sub) -> Void
    var onMeal: (UUID) -> Void
    var onFactor: (KVFactor) -> Void
    /// The „+" of an hour of the day grid (6…22).
    var onAdd: (Int) -> Void
    /// „Étkezés rögzítése": the page's own composer, as now.
    var onLog: () -> Void
    var onCard: (PendingCardAction, PendingDraft) -> Void
    var onWeek: (KajaRoot.Week) -> Void
    var onRetry: () -> Void
    var refresh: @Sendable () async -> Void
}

struct TSEtelFace: View {
    let input: TSEtelInput
    /// Mounted as the second main tab (no way back needed) or pushed as a room elsewhere (a close button).
    @Environment(\.tsMainTab) private var mainTab
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still
    /// The g / % switch of Makrók (page-local, like the old page).
    @State private var grams = true
    /// The hour grid's fold: nil = automatic (open while the day has no meal), else what he chose.
    @State private var gridOpen: Bool?
    @State private var factorsOpen = false
    @State private var shown = false

    private var day: TSDay { TSDay.shared }

    var body: some View {
        TSPage(weather: .etel, title: TSTab.etel.title, compactDate: day.compact, onCompactDate: input.onCalendar,
               hour: day.plateHour, refresh: input.refresh) {
            TSMainHeader(tab: .etel, marks: marks, markHint: "A nap étkezési pontszáma", onCalendar: input.onCalendar) {
                if !mainTab {
                    TSIconButton("xmark", label: "Bezárás", action: input.onClose)
                        .accessibilityHint("Vissza az előző oldalra")
                }
            }
        } content: {
            ScrollViewReader { proxy in
                VStack(alignment: .leading, spacing: TS.gapL) {
                    if input.stale { staleLine }
                    if let model = input.model {
                        sections(model, proxy: proxy)
                    } else if input.waiting {
                        skeleton
                    } else {
                        TSProblem(input.problem == .offline ? "Nincs net, és ez a nap még nincs elmentve."
                                                            : "Most nem tudom betölteni a napot.",
                                  retry: input.onRetry)
                    }
                }
                .padding(.horizontal, TS.margin)
                .padding(.top, TS.gap)
            }
        }
        .onChange(of: input.model != nil, initial: true) { _, has in if has { shown = true } }
    }

    // MARK: the week's marks: each day's food score fills its pebble (only what the day read already carries)

    private var marks: [String: TSDayMark] {
        var out: [String: TSDayMark] = [:]
        for d in input.model?.week ?? [] {
            if let s = d.score { out[d.date] = .level(Double(s) / 100) }
        }
        return out
    }

    // MARK: the page, top to bottom

    @ViewBuilder private func sections(_ m: KVModel, proxy: ScrollViewProxy) -> some View {
        glance(m, proxy: proxy).tsRise(0, shown: shown)
        if !input.pending.isEmpty {
            TSEtelJobs(cards: input.pending, online: input.online, onAction: input.onCard)
                .tsRise(1, shown: shown)
        }
        TSEtelMeals(model: m, gridOpen: gridBinding(m), onMeal: input.onMeal, onAdd: input.onAdd)
            .tsRise(2, shown: shown)
        TSWaterline()
        TSEtelMacros(model: m, grams: $grams).tsRise(3, shown: shown)
        TSWaterline()
        TSEtelGoals(model: m, onOpen: { input.onOpen(.goals) }).tsRise(4, shown: shown)
        TSWaterline()
        TSEtelQuality(model: m, onMeal: input.onMeal).tsRise(5, shown: shown)
        TSWaterline()
        TSEtelFactors(model: m, open: $factorsOpen, onFactor: input.onFactor).tsRise(6, shown: shown)
        TSEtelDoors(menu: input.menu, onSearch: { input.onOpen(.search) }, onWeek: input.onWeek)
            .tsRise(7, shown: shown)
    }

    private func gridBinding(_ m: KVModel) -> Binding<Bool> {
        Binding(get: { gridOpen ?? m.meals.isEmpty }, set: { gridOpen = $0 })
    }

    // MARK: glance — Atlas's sentence → the tarn and net energy → the one action

    private func glance(_ m: KVModel, proxy: ScrollViewProxy) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
                             : AnyLayout(HStackLayout(alignment: .center, spacing: 20))
        return TSMistPane(padding: 20) {
            VStack(alignment: .leading, spacing: 20) {
                atlasLine(m)
                layout {
                    scoreTarn(m)
                    netEnergy(m)
                }
                logButton(m, proxy: proxy)
            }
        }
    }

    /// The old hero's one sentence, now in Atlas's serif voice.
    private func atlasLine(_ m: KVModel) -> some View {
        HStack(alignment: .top, spacing: 10) {
            TSAtlasMark(size: 22).padding(.top, 5)
            sentence(m)
                .font(TSType.voiceL).foregroundStyle(TS.ink).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func sentence(_ m: KVModel) -> some View {
        if m.locked {
            if m.isToday {
                Text("Rögzíts még \(Text(verbatim: "\(huInt(m.kcalToUnlock)) kcal").bold())-t a mai pontszámhoz.")
            } else {
                Text("Kevés rögzítés ezen a napon.")
            }
        } else if m.score != nil {
            Text(verbatim: m.summary)
        } else {
            Text(m.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")
        }
    }

    /// The day's food score as a tarn; a tap opens the score page, exactly as the old dial.
    private func scoreTarn(_ m: KVModel) -> some View {
        Button { input.onOpen(.score) } label: {
            TSDepthGauge(value: m.locked ? nil : m.score.map { Double($0) / 100 }, tint: TS.ochre, rings: 4,
                         seed: 2.4, size: 132) {
                tarnLabel(m)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .contentShape(Circle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel(scoreSpoken(m))
        .accessibilityHint("Megnyitja, miből áll a pontszám")
    }

    @ViewBuilder private func tarnLabel(_ m: KVModel) -> some View {
        if m.locked {
            VStack(spacing: 4) {
                Image(systemName: "lock").font(.title3.weight(.regular)).foregroundStyle(TS.ink)
                Text("zárva").font(.caption.weight(.medium)).foregroundStyle(TS.ink2)
            }
        } else if let s = m.score {
            VStack(spacing: 0) {
                Text(verbatim: String(s)).font(.system(size: 44, weight: .light)).monospacedDigit()
                    .foregroundStyle(TS.ink).contentTransition(.numericText())
                if let w = m.dayWord {
                    Text(verbatim: w).font(.caption.weight(.medium)).foregroundStyle(TS.ochreText)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 16)
        } else {
            Text(verbatim: "–").font(.system(size: 36, weight: .light)).foregroundStyle(TS.ink2)
        }
    }

    private func scoreSpoken(_ m: KVModel) -> String {
        if m.locked { return "Étkezési pontszám: zárva" }
        guard let s = m.score else { return "Étkezési pontszám: nincs adat" }
        return "Étkezési pontszám: \(s) a 100-ból" + (m.dayWord.map { ", \($0)" } ?? "")
    }

    /// Net energy: the one number of the glance, with its −1500…+1500 meaning as a water level (the tick is 0).
    private func netEnergy(_ m: KVModel) -> some View {
        let net = m.net ?? m.eaten - (m.burned ?? 0)   // the old card's own reading of the server's numbers
        let signed = net > 0 ? "+" + huInt(net) : huInt(net)
        let title = m.burned == nil ? "Evett energia" : "Nettó energia"
        let scaled = m.burned != nil || m.eaten > 0
        let burnedSpoken: String = m.burned.map { "\(huInt($0)) kilokalória" } ?? "nincs adat"
        var spoken = "\(title): \(signed) kilokalória. Égetett: \(burnedSpoken), evett: \(huInt(m.eaten)) kilokalória."
        if scaled { spoken += " A mínusz 1500 és plusz 1500 közötti skálán." }
        return VStack(alignment: .leading, spacing: 8) {
            Text(title).tsEyebrow(TS.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: signed).font(TSType.number).foregroundStyle(TS.ink).contentTransition(.numericText())
                Text("kcal").font(TSType.small).foregroundStyle(TS.ink2)
            }
            if m.burned == nil {
                Text("nincs mozgásadat").font(TSType.small).foregroundStyle(TS.ink2)
            }
            if scaled {
                VStack(spacing: 5) {
                    TSLevel((Double(min(max(net, -1500), 1500)) + 1500) / 3000, tint: TS.ochre, mark: 0.5, height: 8)
                    HStack(spacing: 4) {
                        Text(verbatim: "−1500")
                        Spacer(minLength: 4)
                        Text(verbatim: "0")
                        Spacer(minLength: 4)
                        Text(verbatim: "+1500")
                    }
                    .font(.caption2).monospacedDigit().foregroundStyle(TS.ink2)
                }
            }
            HStack(spacing: 14) {
                fact("bolt", m.burned.map(huInt) ?? "–", "égetett")
                fact("flame", huInt(m.eaten), "evett")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    /// Burned is the bolt, eaten the flame (owner rule 2026-12-08), in the kit's outline set.
    private func fact(_ symbol: String, _ value: String, _ label: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: symbol).font(.footnote).foregroundStyle(TS.ochreText)
            Text(verbatim: value).font(TSType.labelStrong).monospacedDigit().foregroundStyle(TS.ink)
            Text(verbatim: label).font(TSType.small).foregroundStyle(TS.ink2)
        }
    }

    /// Today: the page's own composer, at „now" (as the „+" of an hour still ahead). A past day: the hours open,
    /// since an hour's „+" is how that day takes a meal (the old page's backdating rule).
    @ViewBuilder private func logButton(_ m: KVModel, proxy: ScrollViewProxy) -> some View {
        if m.isToday {
            TSButton("Étkezés rögzítése", icon: "plus", action: input.onLog)
                .accessibilityHint("Megnyitja a rögzítést: fotó, leírás, recept, kamra vagy vonalkód")
        } else {
            TSButton("Étkezés rögzítése erre a napra", icon: "clock") {
                withAnimation(still ? nil : TSMotion.component) { gridOpen = true }
                withAnimation(still ? nil : TSMotion.nav) { proxy.scrollTo(TSEtelMeals.gridID, anchor: .top) }
            }
            .accessibilityHint("Kinyitja a nap óráit: az óra melletti plusz jellel arra az órára rögzítesz")
        }
    }

    // MARK: states

    private var staleLine: some View {
        Label("Nincs net — a legutóbb mentett állapot", systemImage: "wifi.slash")
            .font(TSType.small).foregroundStyle(TS.ink2)
            .accessibilityElement(children: .combine)
    }

    /// The page's own shape while the first read is in flight: the glance pane, then three meal rows.
    private var skeleton: some View {
        TSSkeleton("Az étkezési nap") {
            VStack(alignment: .leading, spacing: TS.gapL) {
                TSMistPane(padding: 20) {
                    VStack(alignment: .leading, spacing: 18) {
                        TSBone(240, height: 20)
                        TSBone(170, height: 20)
                        HStack(spacing: 20) {
                            TSBone(132, height: 132, radius: 66)
                            VStack(alignment: .leading, spacing: 10) {
                                TSBone(90, height: 10)
                                TSBone(130, height: 30)
                                TSBone(height: 8)
                                TSBone(150, height: 12)
                            }
                        }
                        TSBone(height: 50, radius: 16)
                    }
                }
                VStack(alignment: .leading, spacing: 18) {
                    TSBone(170, height: 22)
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 12) {
                            TSBone(42, height: 14)
                            VStack(alignment: .leading, spacing: 6) {
                                TSBone(170)
                                TSBone(120, height: 10)
                            }
                            Spacer(minLength: 8)
                            TSBone(44, height: 44, radius: 22)
                        }
                    }
                }
            }
        }
    }
}

/// The kit's icons are outline (guide §3): the filled glyphs the old page chose, without their fill.
func tsEtelOutline(_ symbol: String) -> String {
    symbol.hasSuffix(".fill") ? String(symbol.dropLast(5)) : symbol
}
