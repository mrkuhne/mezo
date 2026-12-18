import Foundation

/// The Porcelán Edzés page's words, derived from the shared `EdzesFulModel` (A5, `mezo-r36n9.421.3`). Pure, so the
/// sync's parity rules are tested: what the day card writes, what it says to VoiceOver, the back link's words and the
/// week list's day names. The old face (`EdzesFulView`) keeps its own wording; nothing here changes it.
enum PEdzesText {
    /// The companion is Atlas in every visible and spoken string of the new face; the shared model and the chat's
    /// texts still carry the old name („boop · mára", „Boop rakta össze …").
    static func atlas(_ s: String) -> String {
        s.replacingOccurrences(of: "Boop", with: "Atlas").replacingOccurrences(of: "boop", with: "Atlas")
    }

    /// Lines that only repeat a „Pihenőnap" title: the title says it, the line goes (`kanon.md` §5.1).
    static let restRepeats: Set<String> = [
        "Erre a napra nincs edzés tervezve.", "Ezen a napon nem volt edzés.", "A mezociklusod szerint ma nincs edzés.",
    ]

    /// The one quiet line under the day card's title, or nil.
    /// - A workout to start shows it only when Atlas built it (what it does to today's plan, `mezo-r36n9.449`);
    ///   a planned, caught-up or done workout has none (the round buttons and the briefing carry the rest).
    /// - Every other day keeps its line: the next session on a rest day, „Kimaradt" or the planned time on another
    ///   day, the sport of a sport day, the no-connection and no-plan sentences. The week strip that drew missed and
    ///   planned days is gone (#267), so the card is where a picked day says what happened.
    static func line(_ t: EdzesFulToday) -> String? {
        guard let raw = t.line, !raw.isEmpty else { return nil }
        switch t.kind {
        case .loading, .potlas, .done: return nil
        // Atlas's workout is the one that carries `takeTodayLabel` (EdzesRoom's chat branch)
        case .workout: return t.takeTodayLabel != nil ? atlas(raw) : nil
        default:
            if t.title == "Pihenőnap", restRepeats.contains(raw) { return nil }
            return atlas(raw)
        }
    }

    /// The back link's words: „Inkább a tervezettet csinálom" when Atlas's own workout leads the day.
    static func takeToday(_ t: EdzesFulToday) -> String { t.takeTodayLabel ?? "Mégis a mai napot csinálom" }

    /// The „other day" round button: with nothing to start it is the day's only door, and says so.
    static func otherDay(_ t: EdzesFulToday) -> String { t.primary == .none ? "Másik napot csinálok ma" : "Másik nap" }

    /// The week list's day name: „Ma · 10." for today (the strip's today mark), „Kedd · 8." for the others.
    static func weekRowName(_ d: EdzesFulDay) -> String {
        if d.isToday { return "Ma · \(d.number)." }
        let n = EdzesFulBuild.weekdayIndex(d.date).map { EdzesFulBuild.dayNames[$0] } ?? d.letter
        return n.prefix(1).uppercased() + n.dropFirst() + " · \(d.number)."
    }
}
