import SwiftUI
import BoopCore
import BoopDesign

// Étel — the Tengerszem face of the food page (design experiment mezo-r36n9.432, guide §6 row "Étel").
//
// The host (`KajaRoot`, `Kaja/KajaPage.swift`) keeps every store, loader, sheet, push and toast; this file only draws.
// Round 2 (reference kit), every block a glass panel on the lake photograph:
//  · headline: Atlas's sentence as a bold statement with a serif flourish
//  · NETTÓ ENERGIA: the number, the day score badge, the balance track, égetett / evett tiles, „Étkezés rögzítése"
//  · jobs (Függőben), MAI ÉTKEZÉSEK (photo cards | hour grid), MAKRÓK, CÉLOK, MINŐSÉG ÉS VÉRCUKORHATÁS,
//    Minőségi tényezők (folded), TOVÁBB (the doors). Sections live in `TSEtelSections.swift` / `TSEtelExplore.swift`.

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
                VStack(alignment: .leading, spacing: TS.gap) {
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
        headline(m).tsRise(0, shown: shown)
        netPanel(m, proxy: proxy).tsRise(1, shown: shown)
        if !input.pending.isEmpty {
            TSEtelJobs(cards: input.pending, online: input.online, onAction: input.onCard)
                .tsRise(2, shown: shown)
        }
        TSEtelMeals(model: m, gridOpen: gridBinding(m), onMeal: input.onMeal, onAdd: input.onAdd)
            .tsRise(3, shown: shown)
        TSEtelMacros(model: m, grams: $grams).tsRise(4, shown: shown)
        TSEtelGoals(model: m, onOpen: { input.onOpen(.goals) }).tsRise(5, shown: shown)
        TSEtelQuality(model: m, onMeal: input.onMeal).tsRise(6, shown: shown)
        TSEtelFactors(model: m, open: $factorsOpen, onFactor: input.onFactor).tsRise(7, shown: shown)
        TSEtelDoors(menu: input.menu, onSearch: { input.onOpen(.search) }, onWeek: input.onWeek)
            .tsRise(8, shown: shown)
    }

    private func gridBinding(_ m: KVModel) -> Binding<Bool> {
        Binding(get: { gridOpen ?? m.meals.isEmpty }, set: { gridOpen = $0 })
    }

    // MARK: headline — Atlas's one sentence on the photograph: bold sans, the second clause as the serif flourish

    private func headline(_ m: KVModel) -> some View {
        headlineText(m)
            .foregroundStyle(TS.ink).lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
    }

    private func headlineText(_ m: KVModel) -> Text {
        let bold = Font.system(.title, design: .default).weight(.bold)
        let flourish = Font.system(.title, design: .serif).italic()
        if m.locked {
            if m.isToday {
                return Text("Rögzíts még \(Text(verbatim: "\(huInt(m.kcalToUnlock)) kcal").font(bold))-t a mai pontszámhoz.").font(bold)
            }
            return Text("Kevés rögzítés ezen a napon.").font(bold)
        }
        if m.score != nil {
            let s = m.summary
            if let r = s.range(of: ". ") {
                let first = String(s[..<r.lowerBound]) + "."
                let rest = String(s[r.upperBound...])
                return Text("\(Text(verbatim: first).font(bold)) \(Text(verbatim: rest).font(flourish))")
            }
            return Text(verbatim: s).font(bold)
        }
        return Text(m.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.").font(bold)
    }

    // MARK: net energy panel — the number, the day score badge, the balance track, égetett / evett, the one action

    private func netPanel(_ m: KVModel, proxy: ScrollViewProxy) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let net = m.net ?? m.eaten - (m.burned ?? 0)   // the old card's own reading of the server's numbers
        let signed = net > 0 ? "+" + huInt(net) : huInt(net)
        let title = m.burned == nil ? "Evett energia" : "Nettó energia"
        let scaled = m.burned != nil || m.eaten > 0
        let burnedSpoken: String = m.burned.map { "\(huInt($0)) kilokalória" } ?? "nincs adat"
        var spoken = "\(title): \(signed) kilokalória. Égetett: \(burnedSpoken), evett: \(huInt(m.eaten)) kilokalória."
        if scaled { spoken += " A mínusz 1500 és plusz 1500 közötti skálán." }
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                             : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        let tiles = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                            : AnyLayout(HStackLayout(spacing: 10))
        return TSPanel(title) {
            VStack(alignment: .leading, spacing: 14) {
                layout {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(verbatim: signed).font(TSType.hero).foregroundStyle(TS.ink)
                                .lineLimit(1).minimumScaleFactor(0.55)
                                .contentTransition(.numericText())
                            Text("kcal").font(TSType.small).foregroundStyle(TS.ink2)
                        }
                        if m.burned == nil {
                            Text("nincs mozgásadat").font(TSType.small).foregroundStyle(TS.ink2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken)
                    scoreBadge(m)
                }
                if scaled {
                    VStack(spacing: 6) {
                        TSEtelBalance(fraction: (Double(min(max(net, -1500), 1500)) + 1500) / 3000)
                        HStack(spacing: 4) {
                            Text(verbatim: "−1500")
                            Spacer(minLength: 4)
                            Text(verbatim: "0")
                            Spacer(minLength: 4)
                            Text(verbatim: "+1500")
                        }
                        .font(.caption2).monospacedDigit().foregroundStyle(TS.ink2)
                    }
                    .accessibilityHidden(true)
                }
                tiles {
                    fact("bolt", m.burned.map(huInt) ?? "–", "égetett")
                    fact("flame", huInt(m.eaten), "evett")
                }
                .accessibilityHidden(true)
                logButton(m, proxy: proxy)
            }
        }
    }

    /// The day's food score as a small soft round badge with a thin ring; a tap opens the score page, as the old dial.
    private func scoreBadge(_ m: KVModel) -> some View {
        Button { input.onOpen(.score) } label: {
            VStack(spacing: 4) {
                ZStack {
                    Color.clear.tsGlass(in: Circle(), .inner)
                    Circle().strokeBorder(TS.track, lineWidth: 4).padding(3)
                    if !m.locked, let s = m.score {
                        Circle().trim(from: 0, to: Double(s) / 100).stroke(TS.sage, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .rotationEffect(.degrees(-90)).padding(5)
                        Text(verbatim: String(s)).font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(TS.ink)
                    } else if m.locked {
                        Image(systemName: "lock").font(.title3).foregroundStyle(TS.ink)
                    } else {
                        Text(verbatim: "–").font(.title3).foregroundStyle(TS.ink2)
                    }
                }
                .frame(width: 64, height: 64)
                if m.locked {
                    Text("zárva").font(.caption.weight(.medium)).foregroundStyle(TS.ink2)
                } else if let w = m.dayWord {
                    Text(verbatim: w).font(.caption.weight(.medium)).foregroundStyle(TS.sageText)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .frame(minWidth: TS.touch, minHeight: TS.touch)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .contentShape(Rectangle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel(scoreSpoken(m))
        .accessibilityHint("Megnyitja, miből áll a pontszám")
    }

    private func scoreSpoken(_ m: KVModel) -> String {
        if m.locked { return "Étkezési pontszám: zárva" }
        guard let s = m.score else { return "Étkezési pontszám: nincs adat" }
        return "Étkezési pontszám: \(s) a 100-ból" + (m.dayWord.map { ", \($0)" } ?? "")
    }

    /// Burned is the bolt, eaten the flame (owner rule 2026-12-08): two tiles of nested glass.
    private func fact(_ symbol: String, _ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.footnote).foregroundStyle(TS.sageText)
                Text(verbatim: label).font(TSType.small).foregroundStyle(TS.ink2)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(verbatim: value).font(TSType.numberS).foregroundStyle(TS.ink)
                Text("kcal").font(.caption).foregroundStyle(TS.ink2)
            }
        }
        .tsEtelInner()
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

    /// The page's own shape while the first read is in flight: the headline, the net panel, then a meals panel.
    private var skeleton: some View {
        TSSkeleton("Az étkezési nap") {
            VStack(alignment: .leading, spacing: TS.gap) {
                VStack(alignment: .leading, spacing: 10) {
                    TSBone(250, height: 24)
                    TSBone(180, height: 24)
                }
                .padding(.horizontal, 4)
                TSPanel("Nettó energia") {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 14) {
                            TSBone(160, height: 48)
                            Spacer(minLength: 0)
                            TSBone(64, height: 64, radius: 32)
                        }
                        TSBone(height: 8)
                        HStack(spacing: 10) {
                            TSBone(height: 64, radius: 14)
                            TSBone(height: 64, radius: 14)
                        }
                        TSBone(height: 48, radius: 12)
                    }
                }
                TSPanel("Mai étkezések") {
                    HStack(spacing: 12) {
                        TSBone(height: 170, radius: 20)
                        TSBone(height: 170, radius: 20)
                    }
                }
            }
        }
    }
}

/// The balance as the reference's slider: a thin soft track, a sage fill, a white knob; the tick is zero.
struct TSEtelBalance: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, knob: CGFloat = 24
            let x = (w - knob) * CGFloat(min(max(fraction, 0), 1))
            ZStack(alignment: .leading) {
                Capsule().fill(TS.track).frame(height: 6)
                Capsule().fill(TS.sage.opacity(0.55)).frame(width: x + knob / 2, height: 6)
                Rectangle().fill(TS.ink3.opacity(0.5)).frame(width: 1.5, height: 14).position(x: w / 2, y: knob / 2)
                Circle().fill(.white).frame(width: knob, height: knob)
                    .overlay { Circle().strokeBorder(TS.sage.opacity(0.35), lineWidth: 1) }
                    .shadow(color: Color(red: 0.18, green: 0.24, blue: 0.27).opacity(0.22), radius: 4, y: 2)
                    .offset(x: x)
            }
            .frame(height: knob)
        }
        .frame(height: 24)
        .accessibilityHidden(true)
    }
}

/// The kit's icons are outline (guide §3): the filled glyphs the old page chose, without their fill.
func tsEtelOutline(_ symbol: String) -> String {
    symbol.hasSuffix(".fill") ? String(symbol.dropLast(5)) : symbol
}
