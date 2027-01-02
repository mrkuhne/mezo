import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — one shared week of gym and sport (`mezo-r36n9.640`, spec 2027-01-02): plain values the week card,
// the session page, the editor and the history draw from. Views only draw; the callers hand them closures.

/// One session of the week, gym or sport alike.
struct HetAlkalom: Equatable, Identifiable {
    enum State: Equatable { case planned, done, missed, skipped, recorded }
    var id: String
    var date: String
    /// nil = gym.
    var sport: SportKind?
    var name: String
    var time: String?
    var minutes: Int?
    var state: State = .planned
    /// Logged or measured without being in the plan: it shows, but raises neither number of the count.
    var extra = false
    var match = false
    var place: String?
    /// What was logged.
    var rpe: Int?
    var load: Int?
    var kcal: Int?
    /// Worked out, not measured: it is said so.
    var kcalIsEstimate = false
    var pulse: Int?
    var sets: Int?
    var shoulder: Int?
    var note: String?
    var fromWatch = false
    /// „Fáradt voltam": the reason of a skip he made.
    var skipReason: String?
    /// This week's one free pass went on it.
    var skipFree = false
    /// Illness or injury: not a skip at all.
    var skipSerious = false
    /// He can take it back: his own skip, not Atlas's rearrangement (that one has no id to undo).
    var canUnskip = false
    /// Atlas's one sentence about this session, with its „miért?".
    var atlas: String?

    var gym: Bool { sport == nil }
    var hue: PCHue { gym ? PEdzes.gym : PEdzes.sport }
    var symbol: String {
        switch sport {
        case nil: "dumbbell.fill"
        case .volleyball: "volleyball.fill"
        case .running, .hike, .walking: "figure.run"
        default: "stopwatch.fill"
        }
    }

    /// „18:00 · 120 perc"
    var when: String {
        [time.map(hetClock), minutes.map(hetSpan)].compactMap { $0 }.joined(separator: " · ")
    }

    var stateWord: String {
        switch state {
        case .planned: "tervben"
        case .done: extra ? "megvolt, terven kívül" : "megvolt"
        case .missed: "kimaradt"
        case .skipped: "kihagyva"
        case .recorded: "az órád mérte, még kiegészítheted"
        }
    }
    var spoken: String { [name, time.map { "\(hetClock($0))-kor" }, minutes.map(hetSpan), stateWord].compactMap { $0 }.joined(separator: ", ") }
}

struct HetNap: Equatable, Identifiable {
    var date: String
    var items: [HetAlkalom]
    var isToday = false
    var isSelected = false
    var id: String { date }
    var index: Int { sportLegacyWeekday(date) ?? 0 }
    var name: String { sportDayNames[index] }

    /// The one mark of a layer on the closed card: a day is done when nothing of it is ahead any more.
    func mark(gym: Bool) -> HetAlkalom.State? {
        let s = items.filter { $0.gym == gym }.map(\.state)
        if s.contains(.planned) { return .planned }
        if s.contains(.recorded) || s.contains(.done) { return .done }
        if s.contains(.missed) { return .missed }
        return s.first
    }
    var spoken: String {
        "\(name)\(isToday ? ", ma" : ""): " + (items.isEmpty ? "pihenőnap" : items.map(\.spoken).joined(separator: "; "))
    }
}

/// Done of planned: gym, sport and one-off events together, without the skipped ones; an extra raises neither.
func hetCount(_ days: [HetNap]) -> (done: Int, planned: Int) {
    let all = days.flatMap(\.items).filter { !$0.extra && $0.state != .skipped }
    return (all.filter { $0.state == .done || $0.state == .recorded }.count, all.count)
}

/// „7:00" from „07:00".
func hetClock(_ t: String) -> String { t.hasPrefix("0") ? String(t.dropFirst()) : t }

/// „csütörtök, december 10."
func hetDayLine(_ date: String, today: String) -> String {
    let d = sportLegacyWeekday(date).map { sportDayNames[$0].lowercased() } ?? ""
    return date == today ? "Ma, \(d)" : "\(d.prefix(1).uppercased() + d.dropFirst()), \(hetMonthDay(date))"
}

/// „pénteki": the day as an adjective.
func hetDayAdjective(_ date: String) -> String {
    sportLegacyWeekday(date).map { ["hétfői", "keddi", "szerdai", "csütörtöki", "pénteki", "szombati", "vasárnapi"][$0] } ?? hetMonthDay(date)
}

func hetMonthDay(_ date: String) -> String {
    let months = ["január", "február", "március", "április", "május", "június", "július", "augusztus", "szeptember", "október", "november", "december"]
    let p = date.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3, (1...12).contains(p[1]) else { return date }
    return "\(months[p[1] - 1]) \(p[2])."
}

/// The gym's weekly start times: the days come from the mezociklus, only the time is his.
struct HetKondiNap: Equatable, Identifiable {
    var dayOfWeek: Int
    /// nil = the mezociklus has this day, but nobody said yet when.
    var time: String?
    var minutes: Int
    var id: Int { dayOfWeek }
    var plan: SportPlanGym? { time.map { SportPlanGym(dayOfWeek: dayOfWeek, time: $0, durationMin: minutes) } }
}

/// The seven days of a week as small letters, the chosen ones lit in the layer's colour.
struct HetDayDots: View {
    let days: Set<Int>
    let hue: PCHue
    @ScaledMetric(relativeTo: .subheadline) private var box: CGFloat = 30
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { d in
                let on = days.contains(d)
                Text(hetDayLetters[d]).font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(on ? hue.text : PC.ink3.opacity(0.7))
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, minHeight: box)
                    .background { if on { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(hue.strong.opacity(0.22)) } }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityHidden(true)
    }
}

/// „hétfőn, kedden és pénteken"
func hetDaysSpoken(_ days: Set<Int>) -> String {
    let n = days.sorted().map { sportDayNames[$0].lowercased() }
    return n.count < 2 ? n.joined() : n.dropLast().joined(separator: ", ") + " és " + n.last!
}

/// The days' short names: Wednesday and Saturday must not read the same.
let hetDayLetters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

/// „Kedden egymásra csúszik…": what stands in the way, in the sheets that set a time.
func hetClashLine(_ c: SportPlanClash) -> String {
    switch c {
    case .sameStart(let d, let t, let k): "\(sportDayOn[d]) \(hetClock(t))-kor már \(k.inSentence) kezdődik. Tedd át pár perccel, hogy külön tudjam kezelni a kettőt."
    case .overlap(let d, let w): "\(sportDayOn[d]) egymásra csúszik ezzel: \(w). Így is elmentheted."
    }
}

/// „9 óra 50 perc", written out: these pages have the room.
func hetLength(_ minutes: Int) -> String {
    let h = minutes / 60, m = minutes % 60
    return [h > 0 ? "\(h) óra" : nil, m > 0 || h == 0 ? "\(m) perc" : nil].compactMap { $0 }.joined(separator: " ")
}

/// Atlas's one sentence on a calm card, without its mark (`docs/IZLES.md`: no Atlas icon on a message card).
struct HetUzenet: View {
    let text: String
    var why: (() -> Void)?
    var body: some View {
        PCTile(padding: PCCalm.padding) {
            VStack(alignment: .leading, spacing: 16) {
                Text(text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let why { PCQuietButton(title: "Miért?", chevron: true, action: why) }
            }
        }
    }
}

/// A session's own length: minutes as everywhere on these pages, hours from three on (a tournament day).
func hetSpan(_ minutes: Int) -> String { minutes < 180 ? "\(minutes) perc" : hetLength(minutes) }
