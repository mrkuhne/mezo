import Foundation
import BoopCore

/// What the Porcelán Sport page derives on top of `SportLogic` (row 23, `mezo-r36n9.421.21`): which scene and object
/// stand for the day, which of the hero's numbers stay (the week's count is drawn as the dial), and what VoiceOver says
/// for the words the text diet removed. Pure, so it is tested (`PSportTextTests`); every word still comes from
/// `SportLogic`.
enum PSportText {
    /// The page's one scene: today's sport, else the week's next one, else the last of the week; nothing known = the
    /// one getting ready (the old room's rule, `SportRoom.heroScene`).
    static func scene(_ week: SportOverview?, today: String) -> String {
        let all = (week?.days ?? []).flatMap { d in d.sport.filter { $0.state != "SKIPPED" }.map { (d.date, $0) } }
        let item = (all.first { $0.0 == today } ?? all.first { $0.0 > today } ?? all.last)?.1
        return item.map { TrainScene.sport($0.kind, label: $0.label) } ?? TrainScene.anySport
    }

    /// The object shown when the profile has no sex (the Edzés page's sport card uses the same three).
    static func object(_ kind: SportKind) -> (name: String, symbol: String) {
        switch kind {
        case .volleyball: ("pc-obj-ropi", "volleyball.fill")
        case .running, .hike: ("pc-obj-futas", "figure.run")
        default: ("pc-obj-sport", "stopwatch.fill")
        }
    }

    /// The hero's numbers without the week's done / planned: the lead card draws that one as its dial.
    static func leadFigures(_ hero: SportHero, count: SportWeekCount?) -> [SportFigure] {
        let shown = sportRing(count)
        guard shown.level != nil else { return hero.figures }
        return hero.figures.filter { !($0.lit && $0.value == shown.display) }
    }

    /// The lead's words for VoiceOver: the eyebrow (day part, clock), the headline and the session's line, in one go.
    static func leadSpoken(_ hero: SportHero, head: SportHead) -> String {
        let eyebrow = hero.eyebrow.lowercased().replacingOccurrences(of: " · ", with: ", ")
        return [firstUpper(eyebrow), head.headline, hero.line].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". ")
    }

    /// The day page of the week row: the day and its lines, said once („Szerda, ma: kondi 7:00, kész; röplabda 18:00").
    static func daySpoken(_ d: SportDayCard) -> String { sportCardLabel(d) }

    /// The four inner pages of the Sport page, in the old room's order.
    static let tabs = ["Ma", "Hét", "Napló", "Test"]

    private static func firstUpper(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
