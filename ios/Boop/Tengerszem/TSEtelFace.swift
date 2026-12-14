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

    // MARK: headline — two small glass chips: what gave the most (up) and what took the most (down); the sentence is spoken

    private func headline(_ m: KVModel) -> some View {
        HStack(spacing: 8) {
            if m.locked {
                chip("lock", m.isToday ? "+\(huInt(m.kcalToUnlock)) kcal" : "kevés rögzítés", TS.ink2)
            } else if m.score != nil {
                let up = Self.pick(m.summary, after: "Legtöbbet ad: ")
                let down = Self.pick(m.summary, after: "Legtöbbet von le: ")
                if up == nil && down == nil {
                    Text(verbatim: m.summary).font(TSType.label).foregroundStyle(TS.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let up { chip("arrow.up", up, TS.sageText) }
                if let down { chip("arrow.down", down, TS.blushText) }
            } else {
                chip("fork.knife", "nincs rögzítés", TS.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(headlineSpoken(m))
        .accessibilityAddTraits(.isHeader)
    }

    private func chip(_ symbol: String, _ text: String, _ tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.footnote.weight(.semibold)).foregroundStyle(tint)
            Text(verbatim: text).font(TSType.label).foregroundStyle(TS.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .tsGlass(in: Capsule(), .inner)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// The word after a key of Atlas's sentence ("Legtöbbet ad: fehérje."), at most two words, cut at a hyphen.
    private static func pick(_ summary: String, after key: String) -> String? {
        guard let r = summary.range(of: key) else { return nil }
        var rest = String(summary[r.upperBound...])
        if let end = rest.range(of: ". ") { rest = String(rest[..<end.lowerBound]) }
        rest = rest.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        if let dash = rest.firstIndex(of: "-") { rest = String(rest[..<dash]) }
        let words = rest.split(separator: " ").prefix(2).joined(separator: " ")
        return words.isEmpty ? nil : words
    }

    private func headlineSpoken(_ m: KVModel) -> String {
        if m.locked {
            return m.isToday ? "Rögzíts még \(huInt(m.kcalToUnlock)) kcal-t a mai pontszámhoz." : "Kevés rögzítés ezen a napon."
        }
        if m.score != nil { return m.summary }
        return m.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés."
    }

    // MARK: net energy panel — the number, the day score badge, the balance track, égetett / evett, the one action

    private func netPanel(_ m: KVModel, proxy: ScrollViewProxy) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let net = m.net ?? m.eaten - (m.burned ?? 0)   // the old card's own reading of the server's numbers
        let signed = net > 0 ? "+" + huInt(net) : huInt(net)
        let title = m.burned == nil ? "Evett energia" : "Nettó energia"
        let scaled = m.burned != nil || m.eaten > 0
        let burnedSpoken: String = m.burned.map { "\(huInt($0)) kilokalória" } ?? "nincs adat"
        let spoken = "\(title): \(signed) kilokalória. Égetett: \(burnedSpoken), evett: \(huInt(m.eaten)) kilokalória."
        let tiles = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                            : AnyLayout(HStackLayout(spacing: 10))
        return TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                // Leading anchor: the figure; trailing anchor: the day score (one row, centred).
                if stacked {
                    VStack(alignment: .leading, spacing: TS.stack) {
                        netFigure(signed, spoken: spoken)
                        scoreBadge(m)
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        netFigure(signed, spoken: spoken)
                        scoreBadge(m)
                    }
                }
                if scaled {
                    TSEtelBalance(fraction: (Double(min(max(net, -1500), 1500)) + 1500) / 3000)
                        .accessibilityHidden(true)
                }
                // The two kcal cells share the width; the „+" is the row's trailing anchor.
                if stacked {
                    VStack(alignment: .leading, spacing: 10) {
                        tilesPair(m, tiles)
                        logButton(m, proxy: proxy)
                    }
                } else {
                    HStack(alignment: .center, spacing: 10) {
                        tilesPair(m, tiles)
                        logButton(m, proxy: proxy)
                    }
                }
            }
        }
    }

    private func netFigure(_ signed: String, spoken: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: signed).font(TSType.hero).foregroundStyle(TS.ink)
                .lineLimit(1).minimumScaleFactor(0.55)
                .contentTransition(.numericText())
            Text("kcal").font(TSType.small).foregroundStyle(TS.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func tilesPair(_ m: KVModel, _ layout: AnyLayout) -> some View {
        layout {
            TSIconValue("flame", m.burned.map(huInt) ?? "–", unit: "kcal", tint: TS.sageText, label: "Égetett")
                .tsEtelInner()
            TSIconValue("fork.knife", huInt(m.eaten), unit: "kcal", tint: TS.sageText, label: "Evett")
                .tsEtelInner()
        }
        .accessibilityHidden(true)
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

    /// Today: the page's own composer, at „now" (as the „+" of an hour still ahead). A past day: the hours open,
    /// since an hour's „+" is how that day takes a meal (the old page's backdating rule).
    @ViewBuilder private func logButton(_ m: KVModel, proxy: ScrollViewProxy) -> some View {
        if m.isToday {
            TSRoundButton("plus", label: "Étkezés rögzítése", kind: .primary, size: 44, action: input.onLog)
                .accessibilityHint("Megnyitja a rögzítést: fotó, leírás, recept, kamra vagy vonalkód")
        } else {
            TSRoundButton("clock", label: "Étkezés rögzítése erre a napra", kind: .primary, size: 44) {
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
                HStack(spacing: 8) {
                    TSBone(110, height: 34, radius: 17)
                    TSBone(110, height: 34, radius: 17)
                }
                .padding(.horizontal, 4)
                TSPanel {
                    VStack(alignment: .leading, spacing: TS.stack) {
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
                    }
                }
                TSPanel {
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
