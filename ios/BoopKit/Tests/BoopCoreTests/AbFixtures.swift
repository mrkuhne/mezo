import Foundation
@testable import BoopCore

// Fixtures of a block that alternates two weeks (mezo-r36n9.593). Invented content, the server's shape: five training
// days, four workouts — week A is A · Kar 1 · B · Kar 2 · A, week B is B · Kar 1 · A · Kar 2 · B.

enum AbFixtures {
    static let blockId = "ab000000-0000-4000-8000-000000000001"
    static let templateId = "ab000000-0000-4000-8000-000000000002"
    static let weekdays = ["Hét", "Kedd", "Sze", "Csü", "Pén"]
    static let weekA = ["A edzés", "Kar 1", "B edzés", "Kar 2", "A edzés"]
    static let weekB = ["B edzés", "Kar 1", "A edzés", "Kar 2", "B edzés"]
    static let titles = ["A edzés", "B edzés", "Kar 1", "Kar 2"]

    static func key(_ title: String) -> String { "ab100000-0000-4000-8000-00000000000\(titles.firstIndex(of: title)! + 1)" }
    static func dayId(_ i: Int) -> String { String(format: "ab200000-0000-4000-8000-%012d", i) }
    static func rowId(_ day: Int, _ row: Int) -> String { String(format: "ab300000-0000-4000-8000-%06d%06d", day, row) }

    static func exercises(_ title: String) -> [(name: String, muscle: String, sets: Int)] {
        switch title {
        case "A edzés": [("Húzódzkodás", "back", 3), ("Román felhúzás", "ham", 3)]
        case "B edzés": [("Vállnyomás", "shoulder", 3), ("Bolgár guggolás", "quad", 3)]
        case "Kar 1": [("Ferde nyomás", "chest", 3), ("Kalapács", "biceps", 3)]
        default: [("Fekvenyomás", "chest", 3), ("Koponyazúzó", "triceps", 3)]
        }
    }

    /// One day; `ids` false = a template's day (no ids on the wire).
    static func dayJSON(_ i: Int, _ weekday: String, _ title: String, week: String?, ids: Bool, extra: String = "") -> String {
        let rows = exercises(title).enumerated().map { r, e in
            (ids ? #"{"id":"\#(rowId(i, r))","# : "{")
                + #""name":"\#(e.name)","muscle":"\#(e.muscle)","warmupSets":0,"workingSets":\#(e.sets),"repMin":8,"repMax":12,"targetRIR":2,"type":"compound","countsTowardVolume":true\#(extra)}"#
        }
        let head = ids ? #""id":"\#(dayId(i))","# : ""
        let ab = week.map { #","weekVariant":"\#($0)","workoutKey":"\#(key(title))""# } ?? ""
        return #"{\#(head)"day":"\#(weekday)","type":"\#(title)","muscle":"back","muscleAccent":false\#(ab),"exercises":[\#(rows.joined(separator: ","))]}"#
    }

    static let curve7 = #"["MEV","MEV","MAV","MAV","MRV","MRV","Deload"]"#

    static func daysJSON(ids: Bool = true) -> String {
        let a = weekA.enumerated().map { i, t in dayJSON(i, weekdays[i], t, week: "A", ids: ids) }
        let b = weekB.enumerated().map { i, t in dayJSON(i + 5, weekdays[i], t, week: "B", ids: ids) }
        return "[" + (a + b).joined(separator: ",") + "]"
    }

    static func blocksJSON(status: String = "active", start: String = "2026-11-16", days: String? = nil,
                           weeks: Int = 7, curve: String = curve7) -> String {
        #"[{"id":"\#(blockId)","title":"Váltott","status":"\#(status)","weeks":\#(weeks),"currentWeek":2,"phaseCurve":\#(curve),"split":"x","style":"x","startDate":"\#(start)","hasReport":false,"days":\#(days ?? daysJSON())}]"#
    }

    static let curve8 = #"["MEV","MAV","MAV","MAV","MAV","MRV","MRV","Deload"]"#

    /// The same five days as a one-week plan of eight weeks (week A's), with values the phone does not edit.
    static func oneWeekDaysJSON(ids: Bool) -> String {
        "[" + weekA.enumerated().map { i, t in
            dayJSON(i, weekdays[i], t, week: nil, ids: ids, extra: #","overrides":["repRange"],"technique":"drop","techniqueSource":"planner","challenge":false,"later":{"x":1}"#)
        }.joined(separator: ",") + "]"
    }

    static func templatesJSON(alternating: Bool = false) -> String {
        #"[{"id":"\#(templateId)","title":"Ötnapos","weeks":\#(alternating ? 7 : 8),"phaseCurve":\#(alternating ? curve7 : curve8),"split":"x","runCount":0,"trainingStyle":"balanced","techniquesEnabled":true,"days":\#(alternating ? daysJSON(ids: false) : oneWeekDaysJSON(ids: false))}]"#
    }

    static func block(_ json: String = blocksJSON()) -> WireBlock { try! JSONDecoder().decode([WireBlock].self, from: Data(json.utf8))[0] }

    /// Half way through its second week on 2026-11-25.
    static func draft(today: String = "2026-11-25") -> BlockDraft { BlockDraft(block: block(), catalog: [], today: day(today)) }

    /// A five-day plan of `weeks` weeks, not started.
    static func oneWeek(weeks: Int = 8) -> BlockDraft {
        let curve = ["MEV"] + Array(repeating: "MAV", count: weeks - 3) + ["MRV", "Deload"]
        let json = "[" + curve.map { "\"\($0)\"" }.joined(separator: ",") + "]"
        return BlockDraft(block: block(blocksJSON(status: "planned", days: oneWeekDaysJSON(ids: true), weeks: weeks, curve: json)), catalog: [])
    }

    static func day(_ s: String) -> Date {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"; f.timeZone = TimeZone(identifier: "Europe/Budapest"); f.locale = Locale(identifier: "en_US_POSIX")
        return f.date(from: s + " 12:00")!
    }

    /// `out` = the muscles outside their band; `back` = the week's back sets, to tell two answers apart.
    static func evaluationJSON(back: Int, fit: String = "inside", proposal: String = "[]") -> String {
        #"{"deficit":false,"sportDays":[],"suggestedSportGroups":[],"muscles":[{"muscle":"back","tier":"grow","band":{"low":6,"high":12,"limit":20,"sportAdjusted":false},"weeklySets":\#(back),"fit":"\#(fit)","diff":0,"spread":[],"proposal":\#(proposal),"proposalBlocked":false}],"days":[],"path":[{"week":1,"phase":"MEV","total":\#(back),"muscles":{"back":\#(back)}},{"week":2,"phase":"MEV","total":30,"muscles":{"back":9}},{"week":3,"phase":"MAV","total":31,"muscles":{"back":10}}],"techniqueWarnings":[]}"#
    }

    static func edit(_ change: (inout BlockDraft) -> Void, on draft: BlockDraft) -> BlockDraft {
        var d = draft
        change(&d)
        d.follow(draft)
        return d
    }
}
