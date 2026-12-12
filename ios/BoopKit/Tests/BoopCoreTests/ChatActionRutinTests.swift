import Foundation
import Testing
@testable import BoopCore

/// The chat's Rutin card handed to the guided flow (mezo-r36n9.414).
struct ChatActionRutinTests {
    private func card(season: String? = nil, start: String = "2026-12-14") throws -> ChatAction {
        let editing = season.map { #""editing":true,"seasonId":"\#($0)","# } ?? ""
        return try JSONDecoder().decode(ChatAction.self, from: Data("""
        {"id":"a","type":"rutin","rawStatus":"pending","payload":{\(editing)"goalKind":"cut","startKg":84,"targetWeightKg":80.6,"weeks":8,
         "draft":{"title":"Rutin","trajectory":"cut","targetWeightKg":80.6,"startDate":"\(start)","weeks":8,"gymDays":[0,2,4],
         "gymTime":"07:00","sport":[],"sleepAnchor":{"anchor":"WAKE","time":"06:15"},"allowedRecipeIds":[],
         "rutin":{"goalKind":"cut","sleepMinutes":460,"gymTimes":[{"dayOfWeek":0,"time":"07:00"},{"dayOfWeek":2,"time":"07:00"},
         {"dayOfWeek":4,"time":"19:30"}]}}}}
        """.utf8))
    }

    @Test func aNewOneOpensFilledOnTheSummary_withoutAProgramme() throws {
        let d = try #require(try card().rutinDraft(today: "2026-12-12"))
        #expect(d.seasonId == nil && d.fixedStart == nil && d.lancaid == nil && !d.startToday)
        #expect(d.goal == .cut && d.weeks == 8 && d.targetWeightKg == 80.6 && d.paceIndex == 1)
        #expect(d.gymDays == [0: 0, 2: 0, 4: 2] && d.sleepMinutes == 460 && d.wake == 375)
        #expect(RutinStep.flow[d.step] == .jovahagy && d.needsProgramme)
        let sent = d.serverDraft(today: Date(timeIntervalSince1970: 1_781_000_000))
        #expect(sent.targetWeightKg == 80.6 && sent.gymDays == [0, 2, 4] && sent.weeks == 8)
    }

    @Test func todaysStartStaysToday() throws {
        #expect(try #require(try card(start: "2026-12-12").rutinDraft(today: "2026-12-12")).startToday)
    }

    @Test func aRunningOneIsAChangeOfIt() throws {
        let d = try #require(try card(season: "s1").rutinDraft(today: "2026-12-12"))
        #expect(d.seasonId == "s1" && d.fixedStart == "2026-12-14" && d.lancaid == .skip && !d.needsProgramme)
    }

    @Test func aMenuDayIsNamedByItsDate_notItsPlace() throws {
        let a = try JSONDecoder().decode(ChatAction.self, from: Data("""
        {"id":"m","type":"menu","rawStatus":"pending","payload":{"days":[{"date":"2026-12-16","meals":[]},{"date":"2026-12-20","meals":[]}]}}
        """.utf8))
        let text = try #require(ChatActionText(a, now: Date(timeIntervalSince1970: 1_781_000_000)))
        #expect(text.menuDays.map(\.name) == ["Szerda", "Vasárnap"] && text.menuDays.map(\.short) == ["Sze", "V"])
    }

    @Test func anUnreadableDraftIsNoDraft() throws {
        var c = try card()
        c.payload["draft"] = .string("x")
        #expect(c.rutinDraft(today: "2026-12-12") == nil)
    }
}
