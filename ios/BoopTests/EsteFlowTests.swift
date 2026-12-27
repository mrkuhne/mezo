import Foundation
import Testing
import BoopCore
@testable import Boop

/// Records every sent item; everything waits for the net while offline.
private actor CloseSender: OutboxSender {
    private(set) var sent: [OutboxItem] = []
    private var offline = false
    private var voiceFails = false
    func send(_ item: OutboxItem) async -> OutboxSendResult {
        if offline { return .retryLater }
        if item.kind == .voice {
            if voiceFails { return .failed("no speech in the recording") }
            sent.append(item)
            return .sent(RitmusPayload.encode(VoiceTranscript(text: "Jól ment a nap.")))
        }
        sent.append(item)
        return .sent(nil)
    }
    func set(offline: Bool) { self.offline = offline }
    func set(voiceFails: Bool) { self.voiceFails = voiceFails }
}

/// Remembers which kept recordings were thrown away.
@MainActor
private final class DiscardingRecorder: VoiceNoteRecorder {
    var transcribesOnDevice = false
    var speechDenied = false
    private(set) var discarded: [String] = []
    func start() async throws {}
    func stop() async -> VoiceCapture? { nil }
    func discard(_ capture: VoiceCapture) { if case .recording(let n) = capture { discarded.append(n) } }
}

/// The one-minute evening close (B3 Task 10, spec §5.4, §6, §7.4) at view-model level.
@MainActor
final class EsteFlowTests {
    private static let budapest: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()
    private static func at(_ h: Int, _ m: Int = 0) -> Date {
        budapest.date(from: DateComponents(year: 2026, month: 11, day: 12, hour: h, minute: m))!
    }
    private let date = "2026-11-12"
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("este-flow-\(UUID().uuidString)")
    private let sender = CloseSender()
    deinit { try? FileManager.default.removeItem(at: root) }

    private func environment(line: String? = "Jó nap volt: a prezentáció sikerült.", now: Date = at(21, 32)) -> RitmusEnvironment {
        RitmusEnvironment(
            ledgerDirectory: root.appendingPathComponent("ledger"), outboxDirectory: root.appendingPathComponent("outbox"),
            sender: sender, line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue() }, plans: nil,
            closeLine: { _ in guard let line else { throw RitmusFetchError.unavailable }; return line },
            clock: { now }, calendar: Self.budapest)
    }

    private func brief(session: String = "null", bedtime: String = #""22:45""#, protein: Int = 146) throws -> Brief {
        let hourly = Array(repeating: "0.6", count: 19).joined(separator: ",")
        let metrics = ["forma", "alvas", "mozgas", "fuel", "pulzus"].map {
            #"{"key":"\#($0)","score":70,"display":"70","headline":"h","sentence":"s"}"#
        }.joined(separator: ",")
        let slots = Array(repeating: "false", count: 72).joined(separator: ",")
        let json = #"""
        {"date":"2026-11-12","generatedAt":"2026-11-12T05:30:00Z","state":"okay","nightsKnown":12,
         "metrics":[\#(metrics)],"brief":[],"energy":{"hourly":[\#(hourly)],"dipHour":15},"tonightTip":"t","nextMealTip":null,"conflict":null,
         "day":{"sleep":null,"bedtimeTarget":\#(bedtime),"deepSleepWeek":[],"restingHrWeek":[],"steps":0,"stepsGoal":10000,"activeKcal":0,
           "session":\#(session),"meals":[],"kcalSoFar":0,"kcalTarget":2400,"proteinG":\#(protein),"proteinTarget":140,"carbsG":0,"fatG":0,
           "checkins":[{"slot":"evening","time":"21:30","done":false}],
           "intention":{"creed":null,"foci":[]},"observations":[],"calendar":{"count":0,"busySlots":[\#(slots)]},"recovery":null}}
        """#
        return try Brief(json: Data(json.utf8))
    }

    private static let doneSession = #"{"title":"Röpi","time":"19:00","plannedTime":"19:00","minutes":90,"exercises":[],"done":true,"doneMinutes":90,"avgHr":128}"#

    private func closes() async -> [DayClosePayload] {
        await sender.sent.filter { $0.kind == .dayClose }.compactMap { try? JSONDecoder.isoDates.decode(DayClosePayload.self, from: $0.payload) }
    }

    /// A flow whose day has a goal already set (as on Ma in the morning).
    private func flow(_ env: RitmusEnvironment, brief: Brief? = nil, goal: String? = "Ügyfélprezentáció 14:00") async throws -> EsteFlow {
        if let goal {
            try await env.setGoal(goal, date: date)
            // the goal's own send runs in the background; let it land so the close's delivery is its own round
            var tries = 0
            while await !env.outbox.pending.isEmpty, tries < 2_000 { tries += 1; try? await Task.sleep(for: .milliseconds(2)) }
        }
        return EsteFlow(env: env, brief: brief)
    }

    // MARK: - Steps and the close button

    /// A past day closed from the Napló (`mezo-r36n9.159`): dated that day, stamped at nine that evening, its
    /// journal line on that day too.
    @Test func aCatchUpCloseIsStampedAtNineOnThatDay() async throws {
        let env = environment()
        let f = EsteFlow(env: env, brief: nil, date: "2026-11-11")
        #expect(f.isCatchUp)
        #expect(f.date == "2026-11-11")
        f.answerEnergy(3)
        f.pickBalance(8)
        _ = f.typed("Elmaradt a zárás, most pótolom.")
        await f.closeDay()
        let nine = Self.budapest.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: 21, minute: 0))
        let close = try #require(await sender.sent.first { $0.kind == .dayClose })
        #expect(close.date == "2026-11-11")
        #expect(close.capturedAt == nine)
        let journal = try #require(await sender.sent.first { $0.kind == .journal })
        #expect(journal.date == "2026-11-11")
        #expect(env.ledger.ledger(for: "2026-11-11").close?.dayRating == 4)
    }

    @Test func closeDisabledUntilRating() async throws {
        let f = try await flow(environment())
        #expect(!f.canClose)
        f.answerEnergy(4)
        f.pickOutcome("done")
        #expect(!f.canClose)                      // energy and goal are optional; the rating closes the day
        await f.closeDay()
        #expect(await closes().isEmpty)
        f.pickBalance(8)
        #expect(f.canClose)
        #expect(f.stepsDone == [true, true, true, false])
    }

    @Test func fiveTapsCloseTheDay() async throws {
        let env = environment()
        let f = try await flow(env)               // tap 1: the door opens the close
        f.answerEnergy(4)                           // tap 2
        f.pickOutcome("done")                     // tap 3
        f.pickBalance(8)                           // tap 4
        await f.closeDay()                        // tap 5
        #expect(f.showsSummary)
        #expect(env.ledger.ledger(for: date).close?.dayRating == 4)
    }

    // MARK: - What is sent (spec §7.4 sync order)

    @Test func closeSendsDayCloseThenJournalRelink() async throws {
        let env = environment()
        let f = try await flow(env)
        f.answerEnergy(4); f.pickOutcome("done"); f.pickBalance(8)
        f.typed("Jól ment a prezentáció.")
        await f.closeDay()

        let sent = await sender.sent.filter { $0.kind != .goal }
        #expect(sent.map(\.kind) == [.dayClose, .journal, .dayClose])
        try #require(sent.count == 3)
        let first = try JSONDecoder.isoDates.decode(DayClosePayload.self, from: sent[0].payload)
        let relink = try JSONDecoder.isoDates.decode(DayClosePayload.self, from: sent[2].payload)
        #expect(first.journalClientRef == nil && first.clientRef == nil)
        #expect(first.eveningEnergy == 4 && first.dayBalance == 8 && first.dayRating == nil && first.goalOutcome == "done")
        #expect(first.goalText == "Ügyfélprezentáció 14:00")
        #expect(relink.clientRef == sent[0].id && relink.journalClientRef == sent[1].id)
        #expect(sent.allSatisfy { $0.date == date && $0.capturedAt == Self.at(21, 32) })

        let close = try #require(env.ledger.ledger(for: date).close)
        #expect(close.id == sent[0].id && !close.pending && close.journalId == sent[1].id)
        #expect(!f.offline)
        #expect(f.boopText == "Jó nap volt: a prezentáció sikerült.")
    }

    @Test func closeOfflineShowsSavedAndLaterLine() async throws {
        let env = environment()
        let f = try await flow(env, goal: nil)
        await sender.set(offline: true)
        f.pickBalance(6)
        await f.closeDay()
        #expect(f.showsSummary)
        #expect(f.offline)
        #expect(env.ledger.ledger(for: date).close?.pending == true)
        #expect(f.boopText == EsteFlow.offlineLine)

        // the net comes back: the close goes, then Boop's sentence arrives
        await sender.set(offline: false)
        await env.outbox.flush(ignoringBackoff: true)
        await env.refreshCloseLine(date)
        #expect(!f.offline)
        #expect(f.boopText == "Jó nap volt: a prezentáció sikerült.")
    }

    @Test func planGoalsCopiedWithMet() async throws {
        let f = try await flow(environment(), brief: try brief(session: Self.doneSession, protein: 146))
        f.pickBalance(10)
        await f.closeDay()
        let goals = try #require(await closes().first).planGoals
        #expect(goals == [
            PlanGoalPayload(id: "protein", title: "140 g fehérje", result: "146 g", met: true),
            PlanGoalPayload(id: "session", title: "Röpi · 19:00", result: "90 perc · pulzus átl. 128", met: true),
            PlanGoalPayload(id: "bedtime", title: "Lefekvés 22:45", result: "", met: nil),
        ])
        #expect(f.summaryRows.first { $0.label == "Boop céljai" }?.value == "2 / 3")
    }

    @Test func typedJournalSentWithoutTranscription() async throws {
        let env = environment()
        let f = try await flow(env)
        f.pickBalance(8)
        f.typed("  Este fáradt voltam.  ")
        #expect(f.stepsDone[3])
        await f.closeDay()
        let journal = try #require(await sender.sent.first { $0.kind == .journal })
        #expect(await !sender.sent.contains { $0.kind == .voice })
        #expect(try JSONDecoder().decode(JournalPayload.self, from: journal.payload).text == "Este fáradt voltam.")
        #expect(env.ledger.ledger(for: date).journal.first?.text == "Este fáradt voltam.")
        #expect(f.journalQuote == .text("Este fáradt voltam."))
    }

    @Test func heardOnThePhoneIsSentAsText() async throws {
        let f = try await flow(environment())
        f.pickBalance(8)
        f.recorded(.transcript("Jól ment a nap."))
        await f.closeDay()
        #expect(await sender.sent.filter { $0.kind != .goal }.map(\.kind) == [.dayClose, .journal, .dayClose])
    }

    @Test func recordingWaitsAsVoiceForTheJournal() async throws {
        let env = environment()
        let f = try await flow(env)
        await sender.set(offline: true)
        f.pickBalance(8)
        f.recorded(.recording(fileName: "voice-1.m4a"))
        await f.closeDay()
        let queued = await env.outbox.pending.filter { $0.kind != .goal }
        #expect(queued.map(\.kind) == [.dayClose, .voice, .dayClose])
        try #require(queued.count == 3)
        let voice = try JSONDecoder().decode(VoicePayload.self, from: queued[1].payload)
        #expect(voice == VoicePayload(fileName: "voice-1.m4a", target: .journal))
        #expect(env.ledger.ledger(for: date).journal.first?.text == nil)
        #expect(f.journalQuote == .waitingForTranscript)
    }

    // MARK: - A day already closed

    @Test func closedDayShowsSummaryAndModositomReopens() async throws {
        let env = environment()
        let closeId = UUID()
        try env.ledger.setClose(LedgerClose(id: closeId, capturedAt: Self.at(21, 33), eveningEnergy: 4, dayRating: 4,
                                            goalText: "Séta", goalOutcome: "partial"), date: date)
        let f = EsteFlow(env: env, brief: nil)
        #expect(f.showsSummary)
        #expect(f.closedLabel == "LEZÁRVA · 21:33")
        #expect(f.summaryRows.map(\.value).prefix(3) == ["Jó", "Részben", "4"])
        f.reopen()
        #expect(!f.showsSummary)
        #expect(f.energy == 4 && f.outcome == "partial" && f.balance == 8 && f.canClose)
        await f.closeDay()
        let item = try #require(await sender.sent.first { $0.kind == .dayClose })
        #expect(item.id == closeId)               // the same close, upserted
    }

    @Test func webDayWithoutRatingShowsNoRatingWord() async throws {
        let env = environment()
        try env.ledger.setClose(LedgerClose(id: UUID(), capturedAt: Self.at(21, 0), eveningEnergy: nil, dayRating: nil,
                                            journalText: "Fáradt vagyok.", web: true), date: date)
        let f = EsteFlow(env: env, brief: nil)
        #expect(f.showsSummary)
        #expect(f.summaryRows.first?.label == "A nap mérlege" && f.summaryRows.first?.value == "–")
        #expect(f.journalQuote == .text("Fáradt vagyok."))
    }

    // MARK: - Review round 1

    @Test func closeOpenedAfterMidnightBelongsToTheDayBefore() async throws {
        let late = Self.budapest.date(from: DateComponents(year: 2026, month: 11, day: 13, hour: 0, minute: 30))!
        let env = environment(now: late)
        let f = EsteFlow(env: env, brief: nil)
        #expect(f.date == "2026-11-12")
        f.pickBalance(6)
        await f.closeDay()
        #expect(env.ledger.ledger(for: "2026-11-12").close != nil)
        #expect(await sender.sent.first { $0.kind == .dayClose }?.date == "2026-11-12")
        let early = Self.budapest.date(from: DateComponents(year: 2026, month: 11, day: 13, hour: 4, minute: 0))!
        #expect(EsteFlow(env: environment(now: early), brief: nil).date == "2026-11-13")
    }

    @Test func failedSaveLeavesTheDayAsItWas() async throws {
        // the queue file cannot be written (a folder sits where it would go)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("outbox/queue.json"), withIntermediateDirectories: true)
        let env = environment()
        let f = EsteFlow(env: env, brief: nil)
        f.pickBalance(8)
        f.typed("Fáradt vagyok.")
        await f.closeDay()
        let day = env.ledger.ledger(for: date)
        #expect(day.close == nil && day.journal.isEmpty)
        #expect(f.saveProblem != nil)
        #expect(!f.showsSummary)
        #expect(await env.outbox.pending.isEmpty)
        #expect(f.journal == .typed("Fáradt vagyok.") && f.balance == 8)   // the answers stay for another try
    }

    @Test func reCloseForgetsTheOldSentenceEvenOffline() async throws {
        let env = environment()
        let f = try await flow(env, goal: nil)
        f.pickBalance(8)
        await f.closeDay()
        #expect(env.closeLines[date] != nil)
        f.reopen()
        await sender.set(offline: true)
        f.pickBalance(4)
        await f.closeDay()
        #expect(env.closeLines[date] == nil)
        #expect(f.boopText == EsteFlow.offlineLine)
    }

    @Test func waitingLineIsBoopsOwn() async throws {
        let f = try await flow(environment(line: nil), goal: nil)
        f.pickBalance(8)
        await f.closeDay()
        #expect(f.boopText == "Mindjárt írok egy mondatot a napodról.")
    }

    @Test func replacedOrAbandonedRecordingIsDiscarded() async throws {
        let env = environment()
        let recorder = DiscardingRecorder()
        env.recorder = recorder
        let f = EsteFlow(env: env, brief: nil)
        f.recorded(.recording(fileName: "a.m4a"))
        f.recorded(.recording(fileName: "b.m4a"))       // re-recorded
        f.typed("Inkább leírom.")                      // typed instead
        #expect(recorder.discarded == ["a.m4a", "b.m4a"])
        f.recorded(.recording(fileName: "c.m4a"))
        f.abandon()                                    // the cover closed without closing the day
        #expect(recorder.discarded == ["a.m4a", "b.m4a", "c.m4a"])
        f.recorded(.recording(fileName: "d.m4a"))
        f.pickBalance(8)
        await f.closeDay()
        f.abandon()                                    // now the queue owns it
        #expect(!recorder.discarded.contains("d.m4a"))
    }

    @Test func failedRecordingShowsRetry() async throws {
        let env = environment()
        let f = EsteFlow(env: env, brief: nil)
        await sender.set(voiceFails: true)
        f.pickBalance(8)
        f.recorded(.recording(fileName: "v.m4a"))
        await f.closeDay()
        #expect(f.journalQuote == .transcriptFailed)
        await sender.set(voiceFails: false)
        await f.retryVoice()
        #expect(f.journalQuote == .text("Jól ment a nap."))
    }

    @Test func emptyTypedTextIsNotSaved() async throws {
        let f = EsteFlow(env: environment(), brief: nil)
        #expect(!f.typed("   "))
        #expect(f.journal == nil && !f.stepsDone[3])
    }

    @Test func bedtimeLineFollowsTheTarget() async throws {
        #expect(EsteFlow(env: environment(), brief: try brief(bedtime: #""22:45""#)).bedtimeLine == "22:15-kor szólok a lefekvés miatt")
        #expect(EsteFlow(env: environment(), brief: try brief(bedtime: "null")).bedtimeLine == nil)
    }

    // MARK: - mezo-r36n9.340: the evening check-in and the 1–10 day balance

    @Test func eveningStartsWithCheckInEnergyFirst() async throws {
        let f = try await flow(environment())
        #expect(f.phase == .questions)
        #expect(f.run.current?.key == "energy")
        #expect(!f.run.questions.contains { $0.key == "day" })
        #expect(f.run.questions.map(\.key).suffix(2) == ["digestion", "connection"])
    }

    @Test func quickExitJumpsToGoalKeepingAnswers() async throws {
        let f = try await flow(environment())
        f.setValue(6); f.next()
        f.setValue(7); f.next()           // mood
        f.quickExit()
        #expect(f.phase == .page && f.energy == 6)
        #expect(f.eveningSet?.values == ["mood": 7] && f.eveningSet?.quickExit == true)
        #expect(f.eveningSet?.askedItems == ["energy", "mood", "stress"])
    }

    @Test func dayBalanceRequired() async throws {
        let f = try await flow(environment())
        f.answerEnergy(5)
        #expect(!f.canClose)
        await f.closeDay()
        #expect(await closes().isEmpty)
        f.pickBalance(7)
        #expect(f.canClose)
    }

    @Test func payloadCarriesDayBalanceNotRating() async throws {
        let env = environment()
        let f = try await flow(env)
        f.answerEnergy(5); f.pickBalance(7)
        await f.closeDay()
        let sent = try #require(await sender.sent.first { $0.kind == .dayClose })
        let p = try JSONDecoder.isoDates.decode(DayClosePayload.self, from: sent.payload)
        #expect(p.dayBalance == 7 && p.dayRating == nil && p.eveningEnergy == 5)
        let day = env.ledger.ledger(for: date)
        #expect(day.close?.dayRating == 4 && day.close?.dayBalance == 7)
        let evening = try #require(day.checkIns.first { $0.slot == "20:00" })
        #expect(evening.values["energy"] == 5 && evening.values["day"] == 7)
    }

    @Test func quickExitPayloadOnlyAnswered() async throws {
        let f = try await flow(environment())
        f.setValue(5); f.next(); f.skip(); f.quickExit()   // energy 5, mood skipped
        f.pickBalance(6)
        await f.closeDay()
        let sent = try #require(await sender.sent.first { $0.kind == .dayClose })
        let p = try JSONDecoder.isoDates.decode(DayClosePayload.self, from: sent.payload)
        #expect(p.eveningCheckIn?.values == [:] && p.eveningCheckIn?.askedItems == ["energy", "mood", "stress"])
        #expect(p.eveningCheckIn?.quickExit == true)
    }
}

private extension JSONDecoder {
    static var isoDates: JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }
}

extension EsteFlow {
    /// The evening energy through the check-in's first screen, then „Most csak ennyi".
    func answerEnergy(_ v: Int) { setValue(v); next(); quickExit() }
}
