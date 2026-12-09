import Foundation

/// The deterministic checks of the week layout (spec §5.6). Each says what is wrong and why; `mild` ones do not block.
public struct WeekWarning: Equatable, Identifiable, Sendable {
    public let key: String
    public let title: String
    public let line: String
    public let mild: Bool
    public var id: String { key }
}

public enum WeekWarnings {
    static let days = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]

    /// - Parameters:
    ///   - gymDays: weekday (0 = hétfő) → slot (0 reggel · 1 délután · 2 este).
    ///   - sportEndMinute / bedMinute: minutes after midnight.
    public static func check(gymDays: [Int: Int], gymWanted: Int, sportDays: [Int], sportWanted: Int, sportEndMinute: Int,
                             sportHard: Bool, bedMinute: Int, sportName: String = "Sport") -> [WeekWarning] {
        var w: [WeekWarning] = []
        if gymDays.count < gymWanted {
            w.append(.init(key: "few", title: "Még \(gymWanted - gymDays.count) edzésnapot jelölj ki",
                           line: "Heti \(gymWanted) edzést adtál meg.", mild: false))
        }
        if gymDays.count > gymWanted {
            w.append(.init(key: "many", title: "\(gymDays.count - gymWanted) nappal többet jelöltél",
                           line: "Heti \(gymWanted) edzést adtál meg. Vegyél le egy napot, vagy lépj vissza és emeld a számot.", mild: false))
        }
        if sportDays.count != sportWanted {
            w.append(.init(key: "sport", title: "\(sportName): \(sportDays.count) / \(sportWanted) nap kijelölve",
                           line: "Jelöld ki, mely napokon van.", mild: false))
        }
        for d in 0..<5 where gymDays[d] != nil && gymDays[d + 1] != nil && gymDays[d + 2] != nil {
            w.append(.init(key: "row\(d)", title: "\(days[d])–\(days[d + 2]): három edzésnap egymás után",
                           line: "A harmadik napra elfárad az idegrendszered. Egy pihenőnap közte jobb edzést ad.", mild: true))
        }
        for d in 0..<6 where gymDays[d] == 2 && gymDays[d + 1] == 0 {
            w.append(.init(key: "gap\(d)", title: "\(days[d]) este → \(days[d + 1]) reggel: kevés a pihenő",
                           line: "Kb. 11 óra a két edzés között. Tedd a másodikat délutánra.", mild: true))
        }
        for d in sportDays.sorted() where gymDays[d] != nil {
            w.append(.init(key: "double\(d)", title: "\(days[d]): edzés és \(sportName.lowercased()) egy napon",
                           line: "Dupla nap — erre a napra jut a legtöbb étel a héten.", mild: true))
        }
        let active = Set(gymDays.keys).union(sportDays)
        if !active.isEmpty {
            var longest = 0, run = 0
            for d in 0..<14 {          // twice round, so a gap over the weekend counts as one
                if active.contains(d % 7) { run = 0 } else { run += 1; longest = max(longest, run) }
            }
            if longest > 3 {
                w.append(.init(key: "idle", title: "\(min(longest, 6)) nap edzés nélkül egymás után",
                               line: "Három napnál hosszabb szünet után az izom kevesebb ingert kap. Oszd el egyenletesebben.", mild: true))
            }
        }
        let bed = bedMinute < 12 * 60 ? bedMinute + 1440 : bedMinute
        if sportHard, !sportDays.isEmpty, sportEndMinute > bed - 180 {
            w.append(.init(key: "late", title: "\(sportName) \(RutinDraft.clock(sportEndMinute))-ig",
                           line: "A lefekvésed \(RutinDraft.clock(bedMinute)). Kemény sport után 3 órán belül nehezebb elaludni.", mild: true))
        }
        return w
    }
}
