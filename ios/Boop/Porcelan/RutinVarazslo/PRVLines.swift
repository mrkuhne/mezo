import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 28 · Rutin varázsló (`mezo-r36n9.421.44`): the wizard's chapters and its words, as pure values
//
// The wizard draws `RutinWizardFlow.swift`'s moves. What only the drawing needs (which chapter a page sits in, the
// chapter bar's mark, the recap's rows, the finale's lines) is worked out here, so a test reads it.

/// The wizard's six chapters: the drawn bar's grooves and the coloured overline of each page. The Rutin's own hue (teal)
/// for what is about him and his goal, each part in its own colour (training rose, food honey, sleep violet).
enum PRVChapter: Int, CaseIterable {
    case rolad, cel, edzes, etel, alvas, jovahagy

    var name: String {
        switch self {
        case .rolad: "Rólad"
        case .cel: "A célod"
        case .edzes: "Edzés"
        case .etel: "Étel"
        case .alvas: "Alvás"
        case .jovahagy: "Jóváhagyás"
        }
    }
    var hue: PCHue {
        switch self {
        case .rolad, .cel, .jovahagy: .recovery
        case .edzes: .load
        case .etel: .food
        case .alvas: .lavender
        }
    }
    var symbol: String {
        switch self {
        case .rolad: "figure.stand"
        case .cel: "target"
        case .edzes: "dumbbell.fill"
        case .etel: "fork.knife"
        case .alvas: "moon.fill"
        case .jovahagy: "checklist"
        }
    }
    /// The pages of the chapter, in the wizard's order.
    var pages: [RutinStep] {
        switch self {
        case .rolad: [.rolad, .ismerlek]
        case .cel: [.cel, .eletmod]
        case .edzes: [.edzes, .sport, .het, .hangsuly, .program, .mezo, .napok, .izmok]
        case .etel: [.arany, .hatas, .etelKoz, .etkezes, .celok, .kiegeszitok, .receptek, .kamra, .menu]
        case .alvas: [.alvasKoz, .alvas, .lancaid]
        case .jovahagy: [.jovahagy]
        }
    }
    /// The chapter a page belongs to; nil for the intro, the loader and the finale (they carry no bar).
    static func of(_ step: RutinStep) -> PRVChapter? { allCases.first { $0.pages.contains(step) } }
}

enum PRVLines {
    /// The chapter bar's mark on a page: the chapter, and how far into it this page is. „Láncaid" counts only when the
    /// Szokások feature is on (it is skipped otherwise).
    static func mark(_ step: RutinStep, lancaidOn: Bool) -> PCStepMark? {
        guard let c = PRVChapter.of(step) else { return nil }
        let pages = c.pages.filter { lancaidOn || $0 != .lancaid }
        let at = (pages.firstIndex(of: step) ?? 0) + 1
        return PCStepMark(chapter: c.rawValue, of: PRVChapter.allCases.count, fraction: Double(at) / Double(pages.count), name: c.name)
    }

    /// „dec. 28. – febr. 21." The Rutin's first and last day (a hyphen, never an arrow in text).
    static func range(start: Date, weeks: Int, calendar: Calendar = .current) -> String {
        let end = calendar.date(byAdding: .day, value: weeks * 7 - 1, to: start) ?? start
        return "\(day(start)) – \(day(end))"
    }
    static func day(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMM d."
        return f.string(from: date)
    }
    /// „Hétfőn indul, dec. 28." / „Ma indul" / the fixed start of a running Rutin.
    static func starts(_ draft: RutinDraft, start: Date, calendar: Calendar = .current, today: Date) -> String {
        if calendar.isDate(start, inSameDayAs: today) { return "Ma indul" }
        if draft.seasonId != nil { return "Indult: \(day(start))" }
        let on = ["Vasárnap", "Hétfőn", "Kedden", "Szerdán", "Csütörtökön", "Pénteken", "Szombaton"][calendar.component(.weekday, from: start) - 1]
        return "\(on) indul, \(day(start))"
    }

    /// The approve step's one action, word for word as today.
    static func approveTitle(_ draft: RutinDraft, today: Date) -> String {
        draft.needsProgramme ? "Edzésprogramot választok"
            : draft.seasonId != nil ? "Jóváhagyom a változást"
            : draft.startsToday(today) ? "Jóváhagyom — ma indul" : "Jóváhagyom — hétfőn indul"
    }
    /// The same at the accessibility text sizes, where the long one would be cut: the lead card says when it starts.
    static func approveShort(_ draft: RutinDraft) -> String {
        draft.needsProgramme ? "Programot választok" : "Jóváhagyom"
    }
    /// A new block with two alternating weeks begins on a Monday; the running Rutin's other changes do not wait for it.
    private static func waitsForMonday(_ draft: RutinDraft, today: Date) -> Bool {
        draft.seasonId != nil && draft.blockTemplateId != nil && draft.alternates && Calendar.current.component(.weekday, from: today) != 2
    }
    private static let newBlockOnMonday = "Az új edzésblokkod hétfőn indul, addig a mostani tart."

    /// What the approve means, in one sentence (today's footer line).
    static func approveMeans(_ draft: RutinDraft, today: Date) -> String {
        draft.seasonId != nil ? "Jóváhagyás után a változás azonnal él." + (waitsForMonday(draft, today: today) ? " \(newBlockOnMonday)" : "")
            : "Jóváhagyás után minden egyszerre áll be. Addig semmi nem változik az appban."
    }

    /// The week's energy in one line: one number when every day is the same, else the range.
    static func kcalLine(_ kcals: [Double]) -> String {
        guard let lo = kcals.min(), let hi = kcals.max() else { return "" }
        return lo == hi ? "\(prvK(lo)) kcal naponta" : "\(prvK(lo))–\(prvK(hi)) kcal naponta"
    }

    /// The finale's checklist: only what this Rutin really set (today's lines).
    static func finale(blockBuilt: Bool, startToday: Bool, recipes: Bool, sleep: String, supplements: Bool) -> [String] {
        var l = ["Kalóriacél beállítva"]
        if blockBuilt { l.append(startToday ? "Edzésblokk kész, ma indul" : "Edzésblokk kész, a Rutinnal indul") }
        if recipes { l.append("Receptek kiválasztva a heti menühöz") }
        l.append("Alvásigény beállítva: \(sleep)")
        if supplements { l.append("Kiegészítők a napi listádon") }
        return l
    }
    /// The finale's sentence (today's): a change lives at once, a new Rutin starts today or on its first day.
    static func finaleText(_ draft: RutinDraft, start: Date, today: Date) -> String {
        if draft.seasonId != nil {
            return waitsForMonday(draft, today: today) ? "A változás él. \(newBlockOnMonday)" : "A változás él: a mai naptól ezzel számolok."
        }
        if draft.startsToday(today) { return "Ma indulunk." }
        let on = ["Vasárnap", "Hétfőn", "Kedden", "Szerdán", "Csütörtökön", "Pénteken", "Szombaton"][Calendar.current.component(.weekday, from: start) - 1]
        return "\(on) indulunk, \(day(start)) Addig minden marad a régiben."
    }

    /// The loader's rows, each with what it really holds (no sample numbers): the block's name and length, the picked
    /// recipes; a row with nothing real to say has no second line.
    static func building(blockName: String?, weeks: Int, recipes: Int) -> [(symbol: String, hue: PCHue, title: String, line: String?)] {
        [("flame.fill", .recovery, "Kalóriacél és makrók", nil),
         ("dumbbell.fill", .load, "Edzésblokk", blockName.map { "\($0), \(weeks) hét" }),
         ("calendar", .load, "A heted", "edzés, sport, pihenő a helyén"),
         ("fork.knife", .food, "Heti menü", recipes > 0 ? "\(recipes) receptedből" : nil),
         ("basket.fill", .food, "Bevásárlólista", "polcok szerint rendezve"),
         ("moon.fill", .lavender, "Alvás és emlékeztetők", "lefekvés, kiegészítők")]
    }

    /// The pace of a goal in its meaning: kilos a week when his weight is known, the share of it otherwise.
    static func pace(_ pct: Double, weightKg: Double?) -> String {
        if let w = weightKg { return "\(rtDec(w * pct / 100, 2)) kg" }
        return "\(String(format: "%.2g", pct).replacingOccurrences(of: ".", with: ",")) %"
    }
}

/// 2546.4 → „2 546": a whole number with a space every three digits that never breaks the line.
func prvK(_ v: Double) -> String { piThousands(Int(v.rounded())) }
