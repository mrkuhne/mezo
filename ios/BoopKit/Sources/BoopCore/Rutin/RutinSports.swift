import Foundation

// The sports of a Rutin (mezo-r36n9.640): every slot keeps its own day, hour, length, kind and place. The week's
// numbers the other steps read (days, count, length, name) come from the slots, nothing is stored beside them.

public extension RutinDraft {
    /// His sports, also while „Nem" is chosen, so that „Igen" brings them back.
    var sportSlots: [EvadSportSlot] {
        get { sportWeek ?? [] }
        set { sportWeek = newValue.sorted { ($0.dayOfWeek, $0.time) < ($1.dayOfWeek, $1.time) } }
    }

    /// The same as the weekly schedule's slots: what the sport cards and their sheet read.
    var sportSchedule: [SportSlot] {
        sportSlots.map {
            SportSlot(dayOfWeek: $0.dayOfWeek, time: $0.time, durationMin: $0.durationMin, kind: $0.kind ?? "training",
                      location: $0.location, intensityLabel: $0.intensityLabel, sport: $0.sport)
        }
    }
    var sportPlans: [SportPlan] { SportPlan.cards(sportSchedule) }

    /// A new Rutin before its sport step, with nothing said about sports yet.
    var asksSportsYet: Bool {
        seasonId == nil && sportWeek == nil && !sportOn && step <= (RutinStep.flow.firstIndex(of: .sport) ?? 0)
    }

    /// A new Rutin starts from the week he has today.
    mutating func takeSchedule(_ slots: [SportSlot]) {
        sportSlots = slots.map(EvadSportSlot.init)
        sportOn = !slots.isEmpty
    }

    /// One sport's whole week, edited on its sheet; every other sport's slots stay as they are. No day = the sport goes.
    mutating func replaceSport(_ plan: SportPlan) {
        sportSlots = sportSlots.filter { $0.sport.lowercased() != plan.sport.lowercased() } + plan.written(into: []).map(EvadSportSlot.init)
    }

    private var played: [EvadSportSlot] { sportOn ? sportSlots : [] }

    /// The weekdays with any sport, each once.
    var sportDays: [Int] { Set(played.map(\.dayOfWeek)).sorted() }
    var sportSessions: Int { played.count }
    /// The sessions that tire him: all of them when he says it is hard, else the matches.
    var sportHardSessions: Int { sportIntensity == "hard" ? played.count : played.filter { ($0.kind ?? sportKind) == "match" }.count }

    /// A typical sport session: the start and length that come up most often, the earliest of these in the week.
    private var typical: EvadSportSlot? {
        let count = Dictionary(grouping: played, by: { "\($0.time)|\($0.durationMin)" }).mapValues(\.count)
        let most = count.values.max()
        return played.first { count["\($0.time)|\($0.durationMin)"] == most }
    }
    /// Minutes after midnight.
    var sportStart: Int { Self.minutes(typical?.time) ?? 19 * 60 }
    var sportMinutes: Int { typical?.durationMin ?? 90 }
    /// The end of the latest one in the week.
    var sportEnd: Int { played.map { (Self.minutes($0.time) ?? 0) + $0.durationMin }.max() ?? sportStart + sportMinutes }

    /// „Röplabda" when he plays one sport, „Sport" when more or a sport without a name of its own.
    var sportName: String {
        let kinds = Set(played.map { SportKind(wire: $0.sport) })
        return kinds.count == 1 && kinds.first != .other ? kinds.first!.name : "Sport"
    }
}

extension EvadSportSlot {
    init(_ s: SportSlot) {
        self.init(dayOfWeek: s.dayOfWeek, time: s.time, durationMin: s.durationMin, sport: s.sport, kind: s.kind, location: s.location,
                  intensityLabel: s.intensityLabel)
    }
}
