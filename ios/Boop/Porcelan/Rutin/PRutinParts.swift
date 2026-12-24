import SwiftUI
import BoopCore
import BoopDesign

// Row 27 of the Atlas · Porcelán rebuild (`mezo-r36n9.421.32`): the Rutin page and its card. The twenty-step builder is
// row 28: until then every „Építsük fel" / „Rutin módosítása" opens today's `RutinWizardCover`, untouched.

/// **The Rutin door**: every caller opens the Rutin page through here (the Ma card and the running Rutin's scene in
/// both looks, later the weight page's 12-week sheet), so the switch picks the screen in one place.
enum RutinDoor {
    @MainActor @ViewBuilder
    static func page(hub: RutinHub) -> some View {
        if PorcelanLook.on {
            PRutinPage(hub: hub)
        } else {
            RutinPage(hub: hub)
        }
    }
}

/// The area's colours and symbols in Porcelán.
enum PRutin {
    /// The page wears Ma's teal: Rutin has no main page of its own and its card lives on Ma (as Szokások, #282).
    static var tab: PCTab { .ma }
    static let hue: PCHue = .recovery
}

/// The same values and wording the old page builds inline, as pure functions (one source for the new page's text).
@MainActor enum PRutinLines {
    /// „dec. 1. – febr. 23." — the season's two ends, as the old page's head line.
    static func dates(start: String, end: String) -> String { "\(RutinHub.day(start)) – \(RutinHub.day(end))" }

    /// How much of the sleep need the nights reach, 0…1; nil without both numbers.
    static func sleepFraction(avgMin: Int?, needMin: Int?) -> Double? {
        guard let a = avgMin, let n = needMin else { return nil }
        return min(1, Double(a) / Double(max(n, 1)))
    }

    /// „Ma mérve 81,6 kg" / „Tegnap mérve …" / „3 napja mérve …"; nil before the weigh-in is read.
    static func latest(kg: Double?, daysAgo: Int?) -> String? {
        guard let kg, let days = daysAgo else { return nil }
        let when = days <= 0 ? "Ma mérve" : (days == 1 ? "Tegnap mérve" : "\(days) napja mérve")
        return "\(when) \(rtDec(kg)) kg"
    }

    /// The pace word, as the old page says it.
    static func pace(_ status: String) -> String { RutinPage.pace(status) }

    /// The sleep-and-food place while its note is missing: what it still waits for, or that nothing was found.
    /// Nil once the note exists, from an older server, and for a wait whose counts are all full.
    static func shortNightWait(_ o: EvadOverview) -> WaitProgress? {
        guard !o.insights.contains(where: { $0.key == "short_night_intake" }), let w = o.shortNightWait, w.isShort else { return nil }
        return w
    }

    /// Under the weight pace while it waits: the rule's own number, and words that fit a cut, a bulk and a hold.
    static func paceWaitSentence(_ wait: WaitProgress) -> String {
        "\(waitNumberWord(wait.counts.first?.need ?? 4)) mérés után megmondom, a terv szerint haladsz-e."
    }

    /// For the „új" mark: true = the place shows its tile (a count, or „nem látok összefüggést"), false = its note is
    /// there, nil = neither (nothing to remember).
    static func shortNightState(_ o: EvadOverview) -> Bool? {
        if o.insights.contains(where: { $0.key == "short_night_intake" }) { return false }
        return shortNightWait(o) != nil ? true : nil
    }
}

/// The Rutin's four parts: each a tile on the page and a page of its own (owner, 2026-12-21: „tudjak nézni infot ha
/// akarok részletesen beágyazott oldalon a részegységekről"). Each wears its own area's colour on its mark only.
enum PRutinPart: String, CaseIterable, Identifiable, Hashable {
    case edzes, etel, alvas, suly
    var id: String { rawValue }
    var title: String {
        switch self { case .edzes: "Edzés"; case .etel: "Étel"; case .alvas: "Alvás"; case .suly: "Súly" }
    }
    var symbol: String {
        switch self { case .edzes: "dumbbell.fill"; case .etel: "fork.knife"; case .alvas: "moon.fill"; case .suly: "scalemass.fill" }
    }
    var hue: PCHue {
        switch self { case .edzes: .load; case .etel: .food; case .alvas: .lavender; case .suly: .recovery }
    }
    /// The server's insight keys (`SeasonInsights`) by the part they speak about; an unknown key stays on the page.
    static func of(insight key: String) -> PRutinPart? {
        switch key {
        case "guard": .edzes
        case "learned_expenditure": .etel
        case "short_night_intake": .alvas
        default: nil
        }
    }
}

/// One day of a part's week: kept, slipped, a kímélő day, still open (today or later, or nothing logged), or nothing
/// planned (a rest day for training).
enum PRutinMark: Equatable { case kept, slipped, excused, open, rest }

/// This week's counts of one part: `done` of `of`, nil when nothing is judged yet.
struct PRutinCount: Equatable {
    let done: Int
    let of: Int
    var fraction: Double { Double(done) / Double(max(of, 1)) }
    var text: String { "\(done) / \(of)" }
    /// Read aloud without a case ending that would have to agree with the number: „edzés megvolt: 3, összesen 4".
    func spoken(_ word: String) -> String { "\(word): \(done), összesen \(of)" }
}

extension PRutinLines {
    /// The part's count this week from the server's adherence; training counts its gym sessions when the server
    /// splits them, else every session. nil when the part has nothing judged.
    static func count(_ part: PRutinPart, _ a: EvadAdherence?) -> PRutinCount? {
        guard let a else { return nil }
        let c: PRutinCount
        switch part {
        case .edzes:
            if let d = a.trainingDone, let p = a.trainingPlanned { c = PRutinCount(done: d, of: p) }
            else { c = PRutinCount(done: a.sessionsDone, of: a.sessionsPlanned) }
        case .etel: c = PRutinCount(done: a.foodInBand, of: a.foodJudged)
        case .alvas: c = PRutinCount(done: a.nightsOk, of: a.nightsJudged)
        case .suly: return nil
        }
        return c.of > 0 ? c : nil
    }

    /// What the count counts: „edzés megvolt" · „nap a kereten belül" · „éjszaka elég".
    static func countWord(_ part: PRutinPart) -> String {
        switch part {
        case .edzes: "edzés megvolt"
        case .etel: "nap a kereten belül"
        case .alvas: "éjszaka elég"
        case .suly: ""
        }
    }

    /// The seven days the server's count covers: the week ending yesterday, oldest first.
    static func lastSeven(today: String) -> [String] { (1...7).reversed().map { evadAddDays(today, -$0) } }

    /// 0 = hétfő … 6 = vasárnap for a `yyyy-MM-dd` date (the server's Gregorian dates).
    static func weekday(_ ymd: String) -> Int {
        var g = Calendar(identifier: .gregorian); g.timeZone = TimeZone(identifier: "UTC")!
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = g.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) else { return 0 }
        return (g.component(.weekday, from: d) + 5) % 7
    }

    /// A `yyyy-MM-dd` date at the phone's local midnight; nil when it does not parse.
    static func date(_ ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    /// One mark per date for one part, from the server's judged days; a day the server did not send reads as open.
    static func marks(_ part: PRutinPart, dates: [String], days: [EvadAdherenceDay]) -> [PRutinMark] {
        dates.map { date in
            guard let d = days.first(where: { $0.date == date }) else { return .open }
            if part == .edzes {
                if d.excused { return d.sessionPlanned ? .excused : .rest }
                // gym and run only, as the server's training count (`trainingDone/Planned`); a sport day is not one
                let training = d.sessions.filter { $0.kind != "sport" }
                if !d.sessions.isEmpty {
                    guard !training.isEmpty else { return .rest }
                    let open = training.filter { !$0.excused }
                    if open.isEmpty { return .excused }               // a reasoned skip excuses its own session
                    if open.contains(where: { $0.done == false }) { return .slipped }
                    return open.allSatisfy { $0.done == true } ? .kept : .open
                }
                // an older server sends no sessions: the day's one flag
                guard d.sessionPlanned else { return .rest }
                return d.sessionDone == true ? .kept : (d.sessionDone == false ? .slipped : .open)
            }
            if d.excused { return .excused }
            let ok: Bool? = part == .etel ? (d.judged ? d.foodInBand : nil) : d.sleepOk
            return ok.map { $0 ? .kept : .slipped } ?? .open
        }
    }

    /// The marks read aloud: „hétfő megvolt, kedd kicsúszott, …".
    static func spoken(_ marks: [PRutinMark], dates: [String]) -> String {
        zip(dates, marks).map { date, m in
            let w: String = switch m {
            case .kept: "megvolt"; case .slipped: "kicsúszott"; case .excused: "kímélő nap"; case .open: "még nyitott"
            case .rest: "pihenő"
            }
            return "\(evadDayNames[weekday(date)]) \(w)"
        }.joined(separator: ", ")
    }

    /// „−0,4 kg / hét" with the sign the course goes.
    static func perWeek(_ kg: Double) -> String {
        let r = (kg * 10).rounded() / 10
        return (r < 0 ? "−" : (r > 0 ? "+" : "")) + "\(evadKg(abs(r))) kg / hét"
    }

    /// „7 ó 30" — a sleep length.
    static func hm(_ minutes: Int) -> String { "\(minutes / 60) ó \(String(format: "%02d", minutes % 60))" }

    /// The sport's own mark; an unknown sport gets the court.
    static func sportSymbol(_ sport: String) -> String {
        switch sport {
        case "volleyball": "figure.volleyball"
        case "running": "figure.run"
        case "walking": "figure.walk"
        default: "sportscourt.fill"
        }
    }

    /// „kedd 19:00 · röplabda, 90 perc".
    static func slot(_ s: EvadSportSlot) -> String {
        let day = (0..<7).contains(s.dayOfWeek) ? evadDayNames[s.dayOfWeek] : ""
        return "\(day) \(s.time) · \(evadSportName(s.sport)), \(s.durationMin) perc"
    }

    /// The sleep anchor: „ébredés 06:30" for a wake anchor, „lefekvés 22:30" for a bed one.
    static func anchor(_ anchor: String?, _ time: String?) -> String? {
        guard let time else { return nil }
        return (anchor == "BED" ? "lefekvés " : "ébredés ") + time
    }

    /// The upcoming rows as the old room said them: „A 10. hét könnyebb lesz" / „A 12. héten vége a Rutinnak".
    static func upcoming(_ u: EvadUpcoming) -> String {
        u.kind == "deload" ? "A \(u.week). hét könnyebb lesz" : "A \(u.week). héten vége a Rutinnak"
    }
}

/// The Rutin's pushed page: the round back and the area's name in one short row, then the content on Ma's ground.
struct PRutinBackPage<Content: View>: View {
    var title = "Rutin"
    let onClose: () -> Void
    @ViewBuilder var content: Content
    @Environment(PCChromeState.self) private var chrome: PCChromeState?

    var body: some View {
        PCPage(tab: PRutin.tab) {
            HStack(spacing: 10) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose)
                Text(title).font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .frame(height: 48)
        } content: {
            content
        }
        #if DEBUG
        // stills: `-pRutinBottom YES` opens the page scrolled to its foot
        .defaultScrollAnchor(UserDefaults.standard.bool(forKey: "pRutinBottom") ? .bottom : nil)
        #endif
        .navigationBarBackButtonHidden()
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
    }
}

/// The Rutin's weeks as a road, the Ma card's (`PMaRutinScene.weeks`): weeks behind filled, this week taller, the
/// rest an empty groove.
struct PRutinWeekRoad: View {
    let week: Int
    let weeks: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...max(weeks, 1), id: \.self) { i in
                Capsule().fill(i < week ? PC.recovery : (i == week ? PC.action : PC.ink3.opacity(0.22)))
                    .frame(height: i == week ? 12 : 8)
            }
        }
        .accessibilityHidden(true)
    }
}
