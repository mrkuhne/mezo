import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 6 · „Mit tud rólam Atlas" — the pure rules (`mezo-r36n9.421.35`)
//
// What the Porcelán page decides apart from its views, so it is tested: which hue and which clay icon a topic, a
// group or a person wears, the spoken count, the shelves' foot lines, the review's summary. The data and every
// action are `TudasStore`'s and `LearningPauseStore`'s, shared with the old screen; only the face is new.

enum PTudasLook {
    /// The feature has no main page, so the page is neutral (#274); a topic's mark wears the hue of the area its
    /// facts belong to, the same as the chat's „Tudom rólad" sheet (row 3b): health violet, training rose, fuel
    /// honey, life teal.
    static func topicHue(_ key: String) -> PCHue { PChatDetailLook.topicHue(key) }

    static func topicSymbol(_ key: String) -> String { PChatDetailLook.topicSymbol(key) }

    /// A group wears its topic's hue; a person's group stays neutral.
    static func groupHue(_ page: TudasPage?, _ groupID: String) -> PCHue {
        groupID.hasPrefix("person|") || groupID == TudasShelves.endedGroupID ? .neutral : groupHue(page?.group(groupID))
    }

    /// The same for a group already in hand (the review keeps its groups from when it opened).
    static func groupHue(_ group: TudasGroup?) -> PCHue {
        guard let group, !group.id.hasPrefix("person|"), group.id != TudasShelves.endedGroupID else { return .neutral }
        return topicHue(group.topic)
    }

    /// The server's group drawing (`PortraitArt`, an old-look art key) as the system symbol whose clay icon stands for
    /// it; an unknown key falls back to the open book of „Mit tud rólam Atlas".
    static func symbol(art: String) -> String {
        switch art {
        case "ikon-ball": "volleyball.fill"
        case "ikon-bed": "bed.double.fill"
        case "ikon-caffeine": "cup.and.saucer.fill"
        case "ikon-chat": "bubble.left.fill"
        case "ikon-cycling": "figure.outdoor.cycle"
        case "ikon-evening": "moon.fill"
        case "ikon-file", "ikon-text": "doc.text.fill"
        case "ikon-heart-rate": "heart.fill"
        case "ikon-hike", "ikon-steps": "figure.walk"
        case "ikon-hrv": "waveform.path.ecg"
        case "ikon-journal": "book.fill"
        case "ikon-memory": "brain"
        case "ikon-morning": "sunrise.fill"
        case "ikon-recovery": "leaf.fill"
        case "ikon-sleep": "moon.zzz.fill"
        case "ikon-supplements": "pills.fill"
        case "ikon-swim": "figure.pool.swim"
        case "ikon-target": "target"
        case "ikon-trend": "chart.line.uptrend.xyaxis"
        case "ikon-weight": "scalemass.fill"
        case "ikon-yoga": "figure.yoga"
        case "ikon-question": "questionmark.bubble.fill"
        case "ikon-search": "magnifyingglass"
        default: "book.pages.fill"
        }
    }

    /// A group's clay icon: its own drawing, or its topic's mark when the server gave only the general one.
    static func groupSymbol(_ group: TudasGroup) -> String {
        group.art == "ikon-facts" && group.topic != "people" ? topicSymbol(group.topic) : symbol(art: group.art)
    }

    /// The old hero's spoken count, one for one: „12 dolog 4 témában, 2 ember".
    static func countLabel(_ page: TudasPage) -> String {
        let people = page.people.count
        return "\(page.factCount) dolog \(page.topics.count) témában" + (people > 0 ? ", \(people) ember" : "")
    }

    /// The fresh shelf's foot: the day he said it, else where it came from (the old card's foot).
    static func freshFoot(_ ref: TudasFactRef) -> String {
        TudasShelves.shortDate(ref.fact.createdAt) ?? ref.fact.sourceWord
    }

    /// The most-used shelf's foot: the place it helped most („leginkább: reggeli üzenet").
    static func usedFoot(_ ref: TudasFactRef) -> String {
        ref.fact.use?.rows.first.map { "leginkább: \($0.label)" } ?? ""
    }

    /// The most-used shelf's count („12×"), carried by the old card's eyebrow.
    static func usedCount(_ ref: TudasFactRef) -> String { "\(ref.fact.use?.total ?? 0)×" }

    /// The review's closing sentence, the old one word for word.
    static func reviewSummary(confirmed: Int, fixed: Int, forgotten: Int) -> String {
        var parts: [String] = []
        if confirmed > 0 { parts.append("\(confirmed) dolgot megerősítettél") }
        if fixed > 0 { parts.append("\(fixed) dolgot kijavítottál") }
        if forgotten > 0 { parts.append("\(forgotten) dolgot elfelejtettem") }
        guard !parts.isEmpty else { return "Most nem változott semmi." }
        let text = parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " és " + parts.last!
        return text + "."
    }

    /// The certainty's line under its word, the old one.
    static func confirmations(_ fact: TudasFact) -> String {
        fact.confirmations == 0 ? "Még egyszer sem erősítetted meg"
                                : "\(fact.confirmations)× megerősítve\(fact.ownerConfirmed ? " · te is" : "")"
    }

    /// The use card's title, the old one, with the multiplier's ending agreeing with the number („7-szer",
    /// „3-szor", „5-ször"), where the old card always wrote „-szor".
    static func useTitle(_ total: Int) -> String {
        total == 0 ? "Az elmúlt hónapban nem használtam" : "Az elmúlt hónapban \(total)-\(timesEnding(total)) használtam"
    }

    /// The ending of „n-szor" by the number's last spoken word (egy·két·négy·hét·kilenc·tíz·negyven·ötven·hetven·
    /// kilencven·ezer → szer; öt → ször; the rest → szor).
    static func timesEnding(_ n: Int) -> String {
        let n = abs(n)
        if n % 10 != 0 { return ["", "szer", "szer", "szor", "szer", "ször", "szor", "szer", "szor", "szer"][n % 10] }
        if n % 100 != 0 { return ["", "szer", "szor", "szor", "szer", "szer", "szor", "szer", "szor", "szer"][(n / 10) % 10] }
        if n % 1000 != 0 { return "szor" }          // száz
        return n % 1_000_000 != 0 ? "szer" : "szor"  // ezer · millió
    }

    /// What VoiceOver reads for a card: the parts joined by „. ", without a doubled full stop where a fact already
    /// ends in one.
    static func spoken(_ parts: [String?]) -> String {
        parts.compactMap { $0?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            .map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }.joined(separator: ". ")
    }

    /// The most-used card's count as it is said: „22-szer használtam" (the card shows „22×").
    static func spokenUse(_ ref: TudasFactRef) -> String {
        let n = ref.fact.use?.total ?? 0
        return "\(n)-\(timesEnding(n)) használtam"
    }

    /// An ended card as it is said: „Korábban, nov. 28-ig · lejárt: <the fact>” (one label, the old wording last).
    static func spokenEnded(_ ref: TudasFactRef) -> String {
        "Korábban, \(ref.fact.endedLine ?? TudasShelves.howWord(nil)): \(ref.fact.text)"
    }

    static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
