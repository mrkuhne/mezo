import SwiftUI
import BoopCore
import BoopDesign

// Heti tanulás's Porcelán parts (row 26, `mezo-r36n9.421.34`): the week's seven days, the „Miért" rows (a pure
// builder, tested), what learning needs, the weeks strip, the day's mark sheet and the „i" sheet.

// MARK: - Miért (pure)

/// What the „Miért" group says for a week's explanation: the method sentence and the reason rows, in the classic page's
/// words. The classic headline („Elég jó napod és mérésed volt…") is left out on the owner's word (look round 2026-12-21).
struct PHTWhy: Equatable {
    struct Row: Equatable {
        let symbol: String
        let title: String
        let line: String
        /// true = met, false = not met, nil = a plain fact.
        let ok: Bool?
    }
    let method: String
    let rows: [Row]

    init(_ x: TDExplanation, card: TDWeeklyCard?) {
        let needDays = card?.minUsableDays ?? 4, needWeigh = card?.minWeighInDays ?? 2
        method = "A felírt evésedet összevetettem azzal, ahogy a súlytrended mozgott. Ha kevesebbet mutat a mérleg, mint amit az evésed alapján várnék, többet égetsz, mint gondoltam — és fordítva."
        var r: [Row] = [
            Row(symbol: "calendar", title: "Jó napok", line: "\(x.usableDays) volt, \(needDays) kell", ok: x.usableDays >= needDays),
            Row(symbol: "scalemass.fill", title: "Mérések", line: "\(x.weighInDays) volt, \(needWeigh) kell", ok: x.weighInDays >= needWeigh),
        ]
        if x.unloggedDays > 0 || !x.excludedDays.isEmpty {
            r.append(Row(symbol: "calendar.badge.minus", title: "Kihagyott napok",
                         line: "\(x.unloggedDays + x.excludedDays.count) nap nem számított: üres vagy szokatlanul kevés volt", ok: nil))
        }
        for e in x.waterEvents {
            r.append(Row(symbol: "drop.fill", title: "Víz-ingadozás",
                         line: "\(tdDateText(e.date, year: false)): \(e.kg > 0 ? "+" : "−")\(tdKg(abs(e.kg))) kg, ezt kiszűrtem", ok: nil))
        }
        rows = r
    }
}

struct PHTWhyRow: View {
    let row: PHTWhy.Row
    let hue: PCHue
    var body: some View {
        HStack(spacing: 12) {
            PCGlyphSeat(row.symbol, hue: hue, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(row.line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if let ok = row.ok {
                PCSymbol(ok ? "checkmark" : "xmark").font(.subheadline.weight(.heavy))
                    .foregroundStyle(ok ? PC.better : PC.worse).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(minHeight: 56)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.title): \(row.line)" + (row.ok.map { $0 ? ", megvan" : ", nincs meg" } ?? ""))
    }
}

// MARK: - The week's days

extension TDDayKind {
    /// The day's mark in Porcelán: good and confirmed in green, suspicious warm, marked incomplete red, unlogged quiet.
    var pcColor: Color {
        switch self {
        case .good, .confirmedComplete: PC.better
        case .unlogged: PC.ink3
        case .suspicious: PCHue.food.strong
        case .markedIncomplete: PC.worse
        }
    }
}

/// Seven days: a day he can mark is raised (it opens its sheet), the rest are pressed in; the mark, the kcal and a dot
/// for a weigh-in. At the accessibility sizes the days become rows so nothing is clipped.
struct PHTDayStrip: View {
    let tiles: [TDDayTile]
    let hue: PCHue
    let onPick: (TDDayTile) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 8) { ForEach(tiles) { row($0) } }
        } else {
            HStack(spacing: 6) { ForEach(tiles) { cell($0) } }
        }
    }

    private func label(_ d: TDDayTile) -> String {
        "\(d.weekday) \(tdDateText(d.date, year: false)): \(d.kind.word)" + (d.kcal.map { ", \($0) kilokalória" } ?? "")
            + (d.weighed ? ", mérés volt" : "")
    }

    private func mark(_ d: TDDayTile) -> some View {
        PCSymbol(d.kind.symbol).font(.caption.weight(.heavy))
            .foregroundStyle(d.kind == .unlogged ? PC.ink3 : PC.onAction)
            .frame(width: 26, height: 26)
            .background(Circle().fill(d.kind == .unlogged ? PC.ink3.opacity(0.16) : d.kind.pcColor))
    }

    @ViewBuilder private func surface(_ d: TDDayTile, radius: CGFloat) -> some View {
        if d.markable { PCRaised(radius: radius) } else { PCPressed(radius: radius) }
    }

    private func cell(_ d: TDDayTile) -> some View {
        Button { if d.markable { onPick(d) } } label: {
            VStack(spacing: 6) {
                Text(d.weekday).font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(PC.ink2)
                mark(d)
                Text(d.kcal.map { tdKcal($0) } ?? "–").font(PCFont.number(12, .semibold, relativeTo: .caption2)).monospacedDigit()
                    .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                Circle().fill(d.weighed ? PC.ink2 : .clear).frame(width: 5, height: 5)
            }
            .padding(.vertical, 10).frame(maxWidth: .infinity)
            .background { surface(d, radius: 16) }
        }
        .buttonStyle(PCPress())
        .allowsHitTesting(d.markable)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(d))
        .accessibilityRemoveTraits(d.markable ? [] : .isButton)
        .accessibilityHint(d.markable ? "Megnyitja a nap jelölését" : "")
    }

    private func row(_ d: TDDayTile) -> some View {
        Button { if d.markable { onPick(d) } } label: {
            HStack(spacing: 12) {
                mark(d)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(d.weekday) · \(tdDateText(d.date, year: false))").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(d.kind.word + (d.kcal.map { " · \(tdKcal($0)) kcal" } ?? "") + (d.weighed ? " · mérés" : ""))
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if d.markable {
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
            }
            .padding(14)
            .background { surface(d, radius: 18) }
        }
        .buttonStyle(PCPress())
        .allowsHitTesting(d.markable)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(d))
        .accessibilityRemoveTraits(d.markable ? [] : .isButton)
        .accessibilityHint(d.markable ? "Megnyitja a nap jelölését" : "")
    }
}

// MARK: - What learning needs

/// One need: its icon, its name, the days as small cells (the needed one ringed) and „have / need".
struct PHTNeedRow: View {
    let label: String
    let symbol: String
    let have: Int
    let need: Int
    let hue: PCHue
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            HStack(spacing: 10) {
                PCGlyphSeat(symbol, hue: hue, size: 34)
                Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    Capsule().fill(i < have ? hue.strong : PC.ink3.opacity(0.18)).frame(width: 9, height: 18)
                        .overlay { if i == need - 1 { Capsule().strokeBorder(PC.ink2, lineWidth: 1.4).padding(-3) } }
                }
            }
            // A fixed check slot and a fixed number column, so every row's bars and numbers stand in one line.
            HStack(spacing: 4) {
                PCSymbol("checkmark").font(.caption.weight(.heavy)).foregroundStyle(PC.better)
                    .frame(width: 14).opacity(have >= need ? 1 : 0)
                Text("\(have)/\(need)").font(PCFont.number(16, .semibold, relativeTo: .subheadline)).monospacedDigit()
                    .foregroundStyle(have >= need ? PC.ink : PC.ink2)
                    .frame(minWidth: 32, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(have), kell \(need)")
    }
}

/// The new learner: a dial filling to 10 good days, with the rule beside it.
struct PHTCollecting: View {
    let have: Int?
    let need: Int
    let hue: PCHue
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let n = min(have ?? 0, need)
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        layout {
            PCDial(value: have.map { Double(min($0, need)) }, max: Double(need), hue: hue, size: 92,
                   valueText: have.map { _ in "\(n)" }, unit: "/ \(need)", accessibilityName: "Jól felírt napok")
            VStack(alignment: .leading, spacing: 6) {
                Text("Még gyűjtöm a napokat").font(PCFont.tile).foregroundStyle(PC.ink)
                Text("Az első tanuláshoz 4 hét alatt 10 jól felírt nap kell. Addig a képlet szerinti alapot használom.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(have.map { "Még gyűjtöm a napokat: \(min($0, 10)) / 10" } ?? "Még gyűjtöm a napokat")
        .accessibilityValue("Az első tanuláshoz 4 hét alatt 10 jól felírt nap kell. Addig a képlet szerinti alapot használom.")
    }
}

// MARK: - The weeks

/// The reviewed weeks as capsule bars of the applied base (zoomed to its range), coloured by status; the picked week's
/// number is pressed in under it (the day-picking strip of row 12, `kanon.md` §10). A tap picks the week.
struct PHTWeeksStrip: View {
    let weeks: [TDWeek]
    let selected: String?
    let hue: PCHue
    let onPick: (String) -> Void

    var body: some View {
        let values = weeks.map(\.appliedBaseKcal)
        let lo = Double((values.min() ?? 0) - 60), hi = Double((values.max() ?? 1) + 20)
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(Array(weeks.enumerated()), id: \.element.weekStart) { i, w in
                let on = w.weekStart == selected
                let frac = (Double(w.appliedBaseKcal) - lo) / max(hi - lo, 1)
                Button { onPick(w.weekStart) } label: {
                    VStack(spacing: 6) {
                        Text(on ? tdKcal(w.appliedBaseKcal) : " ").font(PCFont.number(11, .semibold, relativeTo: .caption2))
                            .foregroundStyle(PC.ink).fixedSize()
                        GeometryReader { g in
                            ZStack(alignment: .bottom) {
                                Capsule().fill(PC.ink3.opacity(0.10))
                                Capsule().fill(PHT.barColor(w.status, page: hue)).frame(height: max(10, g.size.height * frac))
                            }
                        }
                        .frame(width: 12)
                        .frame(height: 110)
                        Text(i == weeks.count - 1 ? "most" : "\(weeks.count - 1 - i)")
                            .font(.system(.caption2, design: .rounded).weight(on ? .bold : .regular)).monospacedDigit()
                            .foregroundStyle(on ? hue.text : PC.ink3).lineLimit(1).minimumScaleFactor(0.7)
                            .frame(width: 26, height: 22)
                            .background { if on { PCPressed(radius: 11, tint: hue) } }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress(tick: false))
                .accessibilityLabel("\(tdWeekRange(w.weekStart)): \(w.appliedBaseKcal) kilokalória, \(tdStatusWord(w.status))")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                .accessibilityHint("Megmutatja ezt a hetet")
            }
        }
    }
}

// MARK: - A quiet line (offline, no data, error)

struct PHTQuietLine: View {
    let symbol: String
    let text: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            PCSymbol(symbol).font(.footnote.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The day's mark sheet

/// A logged day: how many kcal, why it was judged so, and two big raised answers „Teljes volt" / „Hiányos volt"
/// (+ „Jelölés törlése" once marked). After a mark: what it did, the base before (struck) and after, and „Kész".
struct PHTDaySheet: View {
    let tile: TDDayTile
    let store: TestadatokStore
    let tab: PCTab
    let onMarked: () async -> Void
    @State private var result: (complete: Bool?, r: TDMarkResult)?
    @State private var busy = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var marked: Bool { tile.kind == .markedIncomplete || tile.kind == .confirmedComplete }
    private var hue: PCHue { tab.skin.hue }
    private var title: String { "\(PHTSheetDay.long(tile.weekday)), \(tdDateText(tile.date, year: false))" }

    var body: some View {
        PCSheetPage(title, scene: "iras", onClose: { dismiss() }) {
            PCWell(padding: PC.tilePadding, radius: PC.wellRadius) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        PCSymbol("flame.fill").font(.title3).accessibilityHidden(true)
                        Text(tile.kcal.map { tdKcal($0) } ?? "–").font(PCFont.number(40, .semibold, relativeTo: .largeTitle))
                            .foregroundStyle(PC.ink)
                        Text("kcal felírva").font(PCFont.body).foregroundStyle(PC.ink2)
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(tile.kcal.map { tdKcal($0) } ?? "nincs") kilokalória felírva")
                    PCStatusPill(tile.kind.word, hue: kindHue)
                    Text(tile.kind.why).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let res = result {
                done(res)
            } else {
                ask
            }
        }
        .environment(\.pcSkin, tab.skin)
    }

    private var kindHue: PCHue {
        switch tile.kind {
        case .good, .confirmedComplete: hue
        case .suspicious: .food
        case .markedIncomplete: .load
        case .unlogged: .neutral
        }
    }

    @ViewBuilder private var ask: some View {
        Text("Te tudod a legjobban. Ha jelölöd, újraszámolom a hetet.").font(PCFont.body).foregroundStyle(PC.ink2)
            .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
        if store.offline { PHTQuietLine(symbol: "wifi.slash", text: "Ehhez internet kell. Amint lesz net, itt jelölhetsz.") }
        if let error {
            Text(error).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
        }
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            answer("Teljes volt", symbol: "checkmark", on: tile.kind == .confirmedComplete, color: PC.better) { mark(true) }
            answer("Hiányos volt", symbol: "xmark", on: tile.kind == .markedIncomplete, color: PC.worse) { mark(false) }
        }
        .disabled(busy || store.offline)
        .opacity(busy || store.offline ? 0.5 : 1)
        if marked {
            HStack {
                Spacer(minLength: 0)
                PCSecondaryButton("Jelölés törlése", symbol: "arrow.uturn.backward") { mark(nil) }
                    .disabled(busy || store.offline)
                Spacer(minLength: 0)
            }
        }
        if busy {
            HStack(spacing: 8) { ProgressView().tint(PC.ink3); Text("Jelölöm…").font(PCFont.footnote).foregroundStyle(PC.ink3) }
                .frame(maxWidth: .infinity)
        }
    }

    /// One big answer: raised; the answer already given sits pressed in.
    private func answer(_ title: String, symbol: String, on: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 10) {
                PCSymbol(symbol).font(.title3.weight(.heavy)).foregroundStyle(PC.onAction)
                    .frame(width: 44, height: 44).background(Circle().fill(color))
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 18)
            .background { if on { PCPressed(radius: PC.wellRadius) } else { PCRaised(radius: PC.wellRadius) } }
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private func done(_ res: (complete: Bool?, r: TDMarkResult)) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(res.complete == true ? "Beszámítottam ezt a napot." : res.complete == false ? "Kihagyom ezt a napot."
                 : "Töröltem a jelölést, újra én döntök erről a napról.")
                .font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if let b = res.r.appliedBaseBeforeKcal, let a = res.r.appliedBaseAfterKcal {
                PCWell(padding: PC.tilePadding, radius: PC.wellRadius, tint: hue, lead: true) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            if a != b {
                                Text(tdKcal(b)).foregroundStyle(PC.ink3)
                                PCSymbol("arrow.right").font(.system(size: 18, weight: .bold)).foregroundStyle(PC.ink3)
                                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
                            }
                            Text(tdKcal(a)).foregroundStyle(PC.ink).contentTransition(.numericText())
                        }
                        .font(PCFont.number(34, .semibold, relativeTo: .title)).lineLimit(1).minimumScaleFactor(0.6)
                        Text(a == b ? "kcal alap · nem változott" : "kcal alap").font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Eddig \(b), új \(a) kcal alap, " + (a == b ? "nem változott" : "\(tdSigned(a - b)) kcal"))
            } else {
                Text("Az alapod még a képletből jön, ezt a napot a következő tanulásnál veszem figyelembe.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            PCPrimaryButton("Kész") { dismiss() }
        }
        .transition(.opacity)
    }

    private func mark(_ complete: Bool?) {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do throws(PlanFetchError) {
                let r = try await store.mark(tile.date, complete: complete)
                withAnimation(reduceMotion ? nil : .smooth) { result = (complete, r) }
                await onMarked()
            } catch {
                self.error = tdErrorText(error)
            }
        }
    }
}

/// The weekday's full name for the sheet's title („K" → „Kedd").
enum PHTSheetDay {
    static func long(_ short: String) -> String {
        switch short {
        case "H": "Hétfő"
        case "K": "Kedd"
        case "Sze": "Szerda"
        case "Cs": "Csütörtök"
        case "P": "Péntek"
        case "Szo": "Szombat"
        case "V": "Vasárnap"
        default: short
        }
    }
}

// MARK: - „Hogyan számolok?" — the „i" sheet

struct PHTInfoSheet: View {
    let collecting: Bool
    let usable28: Int?
    let tab: PCTab
    @Environment(\.dismiss) private var dismiss

    private var parts: [(String, String)] {
        [("Képlet és tanult alap", "Az elején egy képletből becsülöm, mennyit égetsz: a korodból, a magasságodból, a súlyodból és az életmódodból. Utána hetente összevetem azzal, amit felírsz, és ahogy a súlyod mozog — így az alap egyre inkább rólad szól."),
         ("Miért hagyok ki napokat?", "Ha egy nap nem írtál fel semmit, vagy szokatlanul keveset a szokásos napjaidhoz képest, valószínűleg hiányos. Ezeket kihagyom, hogy ne higgyem azt, kevesebbet eszel, mint valójában. Te bármikor jelölheted: teljes volt vagy hiányos."),
         // The lead no longer shows the ± (owner, 2026-12-21), so the part says what it means without the sign.
         ("Mennyire vagyok biztos?", "Minél több jó napod és mérésed van, annál biztosabb az alap, és annál bátrabban igazítok rajta."),
         ("Az elején", collecting
            ? "Az első tanuláshoz 4 hét alatt 10 jól felírt nap kell. Még gyűjtöm a napokat: \(min(usable28 ?? 0, 10)) / 10."
            : "Az első tanuláshoz 4 hét alatt 10 jól felírt nap kellett. Azóta hetente 4 jó nap és 2 mérés elég egy frissítéshez.")]
    }

    var body: some View {
        PCSheetPage("Hogyan számolok?", scene: "tervez", onClose: { dismiss() }) {
            PCWell(padding: 0, radius: PC.wellRadius) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(parts.enumerated()), id: \.offset) { i, p in
                        if i > 0 { PCRule(inset: 18) }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(p.0).font(PCFont.bodyStrong).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                            Text(p.1).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                                .lineSpacing(2)
                        }
                        .padding(.horizontal, 18).padding(.vertical, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .environment(\.pcSkin, tab.skin)
    }
}
