import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing
@testable import BoopCore

/// The server's side of the hub: what it answers about the days, and how often it was asked.
@MainActor private final class FakeVersions {
    /// What of each day has which version, as the server names the kinds.
    var days: [String: [String: String]] = ["2026-11-17": ["MEAL": "a"], "2026-11-18": ["MEAL": "a", "WATER": "a", "SPORT": "a"],
                                            "2026-11-19": ["MEAL": "a"]]
    var down = false
    private(set) var asked: [ClosedRange<String>] = []

    func answer(_ from: String, _ to: String) throws -> [String: [String: String]] {
        asked.append(from...to)
        if down { throw URLError(.notConnectedToInternet) }
        return days
    }
}

@MainActor private final class HubBox { var hub: DayChanges? }

/// One place that says „this day changed” (`mezo-r36n9.585`), instead of a hand-wired tick per page and per kind.
@MainActor struct DayChangesTests {
    private let day = "2026-11-18"
    private let server = FakeVersions()

    /// A hub with its baseline read, settling in 20 ms.
    private func hub(baseline: Bool = true) async -> DayChanges {
        let server = server
        let hub = DayChanges(settle: .milliseconds(20), today: { "2026-11-18" }) { from, to in try await server.answer(from, to) }
        if baseline { await hub.start() }
        return hub
    }

    /// Waits until everything reported so far was told to the pages.
    private func settled(_ hub: DayChanges) async { await hub.settled() }

    // MARK: What the phone's own queue delivers

    @Test func everyLogOfAQueueSaysWhatItTouches() {
        // a question and an unconfirmed meal draft log nothing: everything else moves a page
        let silent: Set<OutboxKind> = [.chatQuestion, .mealDraft]
        for kind in OutboxKind.allCases { #expect(kind.dayKinds.isEmpty == silent.contains(kind), "\(kind)") }
        #expect(OutboxKind.workoutAsPlanned.dayKinds.contains(.movement))
        #expect(OutboxKind.sportSession.dayKinds.contains(.movement))
        #expect(OutboxKind.penzExpense.dayKinds == [.money])
    }

    @Test func aDeliveryMovesItsOwnDayOnly() async {
        let hub = await hub()
        let before = (hub.stamp(day), hub.stamp("2026-11-17"))
        hub.changed(day, [.weight])
        await settled(hub)
        #expect(hub.stamp(day) != before.0)
        #expect(hub.stamp("2026-11-17") == before.1)
    }

    @Test func burstOfTenSetsIsOneReload() async {
        let hub = await hub()
        let before = hub.rounds
        for _ in 0..<10 { hub.changed(day, [.sets]) }
        await settled(hub)
        #expect(hub.rounds == before + 1)
    }

    @Test func ignoredKindDoesNotReload() async {
        let hub = await hub()
        let before = (hub.stamp(day, ignoring: [.money]), hub.stamp(day))
        hub.changed(day, [.money])
        await settled(hub)
        #expect(hub.stamp(day, ignoring: [.money]) == before.0)
        #expect(hub.stamp(day) != before.1)
    }

    @Test func aStoreOfManyDaysFollowsItsKinds() async {
        let hub = await hub()
        let before = (hub.stamp(anyDay: [.weight]), hub.stamp(anyDay: [.sleep]))
        hub.changed("2026-09-01", [.weight])
        await settled(hub)
        #expect(hub.stamp(anyDay: [.weight]) != before.0)
        #expect(hub.stamp(anyDay: [.sleep]) == before.1)
    }

    // MARK: What was written anywhere else

    /// An edit, a delete, a chat card, a Health sync: the hub is only told that something was written, and the server
    /// says which days it touched.
    @Test func editedSportBumpsItsDay() async {
        let hub = await hub()
        let before = (hub.stamp(day), hub.stamp("2026-11-17"))
        server.days[day]?["SPORT"] = "b"
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(day) != before.0)
        #expect(hub.stamp("2026-11-17") == before.1)
    }

    @Test func moveBumpsBothDays() async {
        let hub = await hub()
        let before = (hub.stamp(day), hub.stamp("2026-11-17"), hub.stamp("2026-11-19"))
        server.days[day]?["SPORT"] = "b"
        server.days["2026-11-17"]?["SPORT"] = "b"
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(day) != before.0)
        #expect(hub.stamp("2026-11-17") != before.1)
        #expect(hub.stamp("2026-11-19") == before.2)
    }

    @Test func aDayEmptiedByADeleteMovesToo() async {
        let hub = await hub()
        let before = hub.stamp(day)
        server.days[day] = nil
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(day) != before)
    }

    @Test func aChangeFromElsewhereNeverReloadsMoney() async {
        let hub = await hub()
        let before = (hub.stamp(anyDay: [.money]), hub.stamp(anyDay: [.weight]))
        server.days[day]?["SOMETHING_NEW"] = "b"
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(anyDay: [.money]) == before.0)
        #expect(hub.stamp(anyDay: [.weight]) != before.1)
    }

    /// A glass of water does not read the sport week, the plans and the scale again.
    @Test func onlyWhatMovedIsTold() async {
        let hub = await hub()
        let others: Set<DayKind> = Set(DayKind.allCases).subtracting([.water])
        let before = (hub.stamp(anyDay: [.water]), hub.stamp(anyDay: others))
        server.days[day]?["WATER"] = "b"
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(anyDay: [.water]) != before.0)
        #expect(hub.stamp(anyDay: others) == before.1)
    }

    /// What the server's kinds are on the phone; a kind this app does not know yet can be anything.
    @Test func everyKindOfTheServerIsSomethingHere() {
        let known = ["MEAL", "INTAKE_MARK", "WATER", "SUPPLEMENT", "MEDICATION", "WEIGHT", "SLEEP", "DAYTIME_SLEEP", "CHECK_IN", "SPORT", "GYM", "RUN",
                     "WATCH_WORKOUT", "DAILY_METRIC", "CALENDAR_EVENT", "SPORT_EVENT", "PLANNED_SESSION", "SKIP", "RECOVERY", "JOURNAL",
                     "GRATITUDE", "DECISION", "INTENTION", "HABIT", "RITUAL", "DAY_CLOSE", "DAY_MARKER", "NEEDS", "MENTION",
                     "EXPERIMENT_DAY", "DAY_ADJUSTMENT", "TEXT", "standing.TARGETS", "standing.PROTOCOL"]
        let anything = Set(DayKind.allCases).subtracting([.money])
        for name in known { #expect(!DayKind.named(name).isEmpty && DayKind.named(name) != anything, "\(name)") }
        #expect(DayKind.named("SOMETHING_NEW") == anything)
        #expect(DayKind.named("standing.PROFILE") == anything)   // who he is is behind everything
    }

    /// The delivery told the pages already: the server's new version of the same kind is not a second reload.
    @Test func aDeliveryIsNotToldTwice() async {
        let hub = await hub()
        let before = hub.stamp(day)
        server.days[day]?["MEAL"] = "b"
        hub.changed(day, [.meal])
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(day) == before + 1)
        // and it is known by now: the next question finds nothing new
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(day) == before + 1)
    }

    /// What the server worked out from the delivered log, or wrote about it, is news: the meal's drink, the day's text.
    @Test func whatTheServerAddedToADeliveryIsTold() async {
        let hub = await hub()
        let texts = hub.stamp(anyDay: [.texts]), water = hub.stamp(day, only: [.water]), meal = hub.stamp(day, only: [.meal])
        server.days[day]?["MEAL"] = "b"
        server.days[day]?["WATER"] = "b"
        server.days[day]?["TEXT"] = "a"
        hub.changed(day, [.meal])
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(anyDay: [.texts]) != texts)
        #expect(hub.stamp(day, only: [.water]) != water)
        #expect(hub.stamp(day, only: [.meal]) == meal + 1)
    }

    /// The queue delivered a meal and a card wrote a sport on the same day: the pages of sport are told as well.
    @Test func aCardBesideADeliveryIsStillTold() async {
        let hub = await hub()
        let before = hub.stamp(anyDay: [.movement])
        server.days[day]?["MEAL"] = "b"
        server.days[day]?["SPORT"] = "b"
        hub.changed(day, [.meal])
        hub.wroteElsewhere()   // the delivery's own write
        hub.wroteElsewhere()   // the card's
        await settled(hub)
        #expect(hub.stamp(anyDay: [.movement]) != before)
    }

    /// „Mehet mind”: one answer's cards are written by one call, so a second write in the same moment still counts.
    @Test func theCardsOfOneAnswerAreOneWrite() async {
        let hub = await hub()
        let before = hub.stamp(anyDay: [.movement])
        server.days[day]?["SPORT"] = "b"
        hub.changed([day: [.meal, .journal], "2026-11-17": [.meal]])
        hub.wroteElsewhere()   // the cards' own write
        hub.wroteElsewhere()   // an edit elsewhere
        await settled(hub)
        #expect(hub.stamp(anyDay: [.movement]) != before)
    }

    /// Past midnight the asked days move on by one: what fell off the edge, or came in, is no news.
    @Test func midnightIsNotAChange() async {
        nonisolated(unsafe) var today = "2026-11-18"
        server.days = ["2026-10-05": ["MEAL": "a"], "2026-11-18": ["MEAL": "a"]]   // the first one is 44 days back
        let server = server
        let hub = DayChanges(settle: .milliseconds(20), today: { today }) { from, to in
            try await server.answer(from, to).filter { $0.key >= from && $0.key <= to }
        }
        await hub.start()
        server.days["2026-12-06"] = ["MEAL": "a"]   // 17 days ahead of the new day, only now within reach
        today = "2026-11-19"
        let before = hub.stamp(anyDay: [.meal])
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(anyDay: [.meal]) == before)
    }

    // MARK: When the server cannot be asked

    @Test func theFirstAnswerIsOnlyTheStartingPoint() async {
        let hub = await hub(baseline: false)
        let before = hub.stamp(day)
        await hub.start()
        #expect(hub.stamp(day) == before)
        #expect(server.asked.count == 1)
        #expect(server.asked[0].contains(day))
    }

    /// A delete while the very first answer is on its way: that answer may already hold it, so it is no starting point.
    @Test func aWriteDuringTheFirstQuestionIsNotLost() async {
        let server = server, box = HubBox()
        let hub = DayChanges(settle: .milliseconds(20), today: { "2026-11-18" }) { from, to in
            await box.hub?.wroteElsewhere()
            await MainActor.run { box.hub = nil }
            return try await server.answer(from, to)
        }
        box.hub = hub
        let before = hub.stamp(day)
        await hub.start()
        await settled(hub)
        #expect(hub.stamp(day) != before)
    }

    /// A log of the queue that arrives while the very first answer is on its way said itself what it touched: the pages
    /// that were just opened are not all read a second time.
    @Test func aDeliveryDuringTheFirstQuestionIsOnlyItself() async {
        let server = server, box = HubBox(), day = day
        let hub = DayChanges(settle: .milliseconds(20), today: { "2026-11-18" }) { from, to in
            await box.hub?.changed(day, [.meal])
            await box.hub?.wroteElsewhere()
            await MainActor.run { box.hub = nil }
            return try await server.answer(from, to)
        }
        box.hub = hub
        await hub.start()
        await settled(hub)
        #expect(hub.stamp(day, only: [.meal]) == 1)
        #expect(hub.stamp("2026-11-17") == 0)
        #expect(hub.stamp(day, only: [.movement]) == 0)
    }

    @Test func withoutAStartingPointEveryDayIsReadAgain() async {
        server.down = true
        let hub = await hub()
        let before = hub.stamp("2026-11-17")
        server.down = false
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp("2026-11-17") != before)
    }

    @Test func aQuestionThatFailedIsCaughtUpByTheNextOne() async {
        let hub = await hub()
        let before = hub.stamp(day)
        server.days[day]?["MEAL"] = "b"
        server.down = true
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(day) == before)
        server.down = false
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.stamp(day) != before)
    }

    // MARK: Back to the app

    /// A text rewritten in the night, a weigh-in from the watch: nothing was written here, the return to the app asks.
    @Test func comingBackFindsWhatChangedMeanwhile() async {
        let hub = await hub()
        let before = hub.stamp(day)
        server.days[day]?["TEXT"] = "b"
        hub.look()
        await settled(hub)
        #expect(hub.stamp(day) != before)
    }

    /// The launch itself brings the app to the front while the first answer is still on its way: that is no reload.
    @Test func openingTheAppIsNotAReload() async {
        let server = server, box = HubBox()
        let hub = DayChanges(settle: .milliseconds(20), today: { "2026-11-18" }) { from, to in
            await box.hub?.look()
            return try await server.answer(from, to)
        }
        box.hub = hub
        await hub.start()
        await settled(hub)
        #expect(hub.stamp(day) == 0)
        #expect(server.asked.count == 1)
    }

    @Test func comingBackAfterAFailedStartReadsEverythingAgain() async {
        server.down = true
        let hub = await hub()
        let before = hub.stamp(day)
        server.down = false
        hub.look()
        await settled(hub)
        #expect(hub.stamp(day) != before)
    }

    /// A page that read its day again right after its own write is not sent a second time for it.
    @Test func aPageThatAlreadyReadAfterTheWriteKnows() async {
        let hub = await hub()
        server.days[day]?["MEAL"] = "b"
        hub.wroteElsewhere()
        let read = hub.reports   // the page reads now
        await settled(hub)
        #expect(hub.told <= read)
        server.days[day]?["MEAL"] = "c"
        hub.wroteElsewhere()
        await settled(hub)
        #expect(hub.told > read)
    }

    // MARK: What still waits on the phone

    @Test func whatIsOnlyOnThePhoneIsToldAtOnceAndApart() async {
        let hub = await hub()
        let before = (hub.stamp(day), hub.waiting([.meal]))
        hub.waits([.meal])
        #expect(hub.waiting([.meal]) != before.1)
        #expect(hub.waiting([.money]) == 0)
        #expect(hub.stamp(day) == before.0)
    }

    // MARK: When a page reads again

    @Test func hiddenPageReloadsWhenItAppears() {
        var watch = DayWatch()
        let looks = [3, 3, 5, 5].map { watch.isNew(day: "2026-11-18", stamp: $0) }
        // the page's own first load, back on it with nothing happened, something happened meanwhile, back once more
        #expect(looks == [false, false, true, false])
    }

    @Test func anotherDayIsNotAChange() {
        var watch = DayWatch()
        let looks = [("2026-11-18", 3), ("2026-11-17", 9), ("2026-11-17", 10)].map { watch.isNew(day: $0.0, stamp: $0.1) }
        #expect(looks == [false, false, true])   // the page loads the day it turned to by itself
    }

    // MARK: Every write is seen

    private struct Answering: ClientTransport {
        let status: Int
        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            (HTTPResponse(status: .init(code: status)), nil)
        }
    }

    /// A Health sync, an edit, a chat card: whatever writes through the session tells the hub, without being wired to it.
    @Test(arguments: [(HTTPRequest.Method.post, 200, 1), (.put, 204, 1), (.delete, 204, 1), (.patch, 200, 1),
                      (.get, 200, 0), (.post, 500, 0), (.post, 409, 0)])
    func healthSyncBumps(method: HTTPRequest.Method, status: Int, told: Int) async throws {
        let writes = WriteWatch()
        nonisolated(unsafe) var count = 0
        writes.onWrite { count += 1 }
        let transport = SessionTransport(base: Answering(status: status), tokens: MemoryTokenStore("t"), expiry: LoginExpiry(), writes: writes)
        _ = try await transport.send(HTTPRequest(method: method, scheme: "https", authority: "x.test", path: "/api/x"), body: nil,
                                     baseURL: URL(string: "https://x.test")!, operationID: "x")
        #expect(count == told)
    }

    @Test func everyChatCardSaysWhatItTouches() {
        // these write nothing by themselves (a door, a question, the guided flow that refreshes its own)
        let silent: Set<ChatAction.Kind> = [.openScreen, .questions, .rutin]
        for kind in ChatAction.Kind.allCases { #expect(kind.dayKinds.isEmpty == silent.contains(kind), "\(kind)") }
        #expect(ChatAction.Kind.sport.dayKinds.contains(.movement))
        #expect(ChatAction.Kind.meal.dayKinds.contains(.meal))
        #expect(ChatAction.Kind.water.dayKinds.contains(.water))
    }
}
