import Foundation

/// The Porcelán Edzés page's words, derived from the shared `EdzesFulModel` (A5, `mezo-r36n9.421.3`). Pure, so the
// sync's parity rules are tested: what the day card writes, what it says to VoiceOver, the back link's words and the
// week list's day names.
enum PEdzesText {
    /// The companion is Atlas in every visible and spoken string of the new face; the shared model and the chat's
    /// texts still carry the old name („boop · mára", „Boop rakta össze …").
    static func atlas(_ s: String) -> String {
        s.replacingOccurrences(of: "Boop", with: "Atlas").replacingOccurrences(of: "boop", with: "Atlas")
    }

    // MARK: What a card is for (owner, 2026-12-31: „hiányoznak a feliratok a kártyákról … mi miért jó és mire való")
    // One short, quiet line per card whose name alone does not say what it gives him. Never a state, a number or a
    // repeat of the name: those stay where they are.

    /// The build card, while no block runs: what he gives, what he gets and for how long (the wizard's 4–8 weeks).
    /// Facts, no slogan (owner, 2026-12-31: the first one „kicsit marketinges szövegnek hangzik").
    static let rutinAbout = "Megadod a célod, és 4–8 hétre összerakom hozzá az edzéseidet, a napi kalóriádat és az alvásodat."
    /// The two doors; also their VoiceOver hints. Short: side by side each has two lines on the smallest iPhone.
    static let customWorkoutAbout = "Saját edzés a terveden kívül"
    static let customSportAbout = "Futás, röplabda, bármi más"
    /// „A heted terhelése": what the two dials show and what they help him with (the owner's own message, 2026-12-31).
    static let loadAbout = "Ennyi terhelést kaptak a héten az izmaid és a szervezeted a mozgásaidtól. "
        + "Segít megérteni, miért érzed magad frissnek vagy fáradtnak, és megtervezni a következő edzésed."
    /// „Izmok terhelése": what the bars are read for (a bar is how used up the muscle is now).
    static let musclesAbout = "Így látod, melyik izmod pihent már ki, és melyik kér még időt."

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
