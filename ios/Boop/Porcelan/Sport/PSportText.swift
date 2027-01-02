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

    /// The object that stands for a sport where no picture fits (the Edzés page's sport card uses the same three).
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
    /// With no sport today the eyebrow repeats the headline, so it is left out and the next session is named instead.
    static func leadSpoken(_ hero: SportHero, head: SportHead) -> String {
        if hero.moment == .none {
            return [head.headline, leadLine(hero)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". ")
        }
        let eyebrow = hero.eyebrow.lowercased().replacingOccurrences(of: " · ", with: ", ")
        return [firstUpper(eyebrow), head.headline, hero.line].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". ")
    }

    /// The line under the lead's headline. With no sport today it names the next one (the old hero's big title):
    /// „Legközelebb: Röplabda · szerda 18:00"; „Ezen a héten nincs több" stands alone.
    static func leadLine(_ hero: SportHero) -> String? {
        guard hero.moment == .none else { return hero.line }
        guard hero.eyebrow.contains("LEGKÖZELEBB") else {
            return [hero.title, hero.line].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
        return "Legközelebb: " + [hero.title, hero.line].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Shared sentences still say the app's old name in one place (a capacity skip); the new face says Atlas.
    static func atlas(_ s: String) -> String { s.replacingOccurrences(of: "Boop ", with: "Atlas ") }

    /// The day page of the week row: the day and its lines, said once („Szerda, ma: kondi 7:00, kész; röplabda 18:00").
    static func daySpoken(_ d: SportDayCard) -> String { sportCardLabel(d) }

    /// The four inner pages of the Sport page, in the old room's order.
    static let tabs = ["Ma", "Hét", "Napló", "Test"]

    private static func firstUpper(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
