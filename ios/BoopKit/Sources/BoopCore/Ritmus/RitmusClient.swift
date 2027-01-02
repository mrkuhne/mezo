import CryptoKit
import Foundation
import HTTPTypes
import OpenAPIRuntime
import BoopAPI

/// Why a day / plan / line fetch did not come back.
public enum RitmusFetchError: Error, Equatable, Sendable {
    case offline, unauthorized
    /// 503: the model is not available — the caller shows its calm placeholder and asks again later.
    case unavailable
    case server
}

/// The server's version of one day, shaped as a ledger for `LedgerStore.merge(server:fetchedAt:)`.
public typealias ServerDay = DayLedger

/// Boop's Napi ritmus API client (Task 7, spec §7): the real `OutboxSender` — each `OutboxKind` goes to its generated
/// operation — plus the day, plan and line fetches. Every write is idempotent on the server (natural key or the item
/// id as `clientRef`), so a resend after a lost answer never duplicates.
///
/// Status mapping of a write: 2xx → `.sent`; no connection (not connected, connection lost, host not found or not
/// reachable, DNS, data / roaming off) → `.offline` (not counted as an attempt); 401, 409, 429, 5xx, a timeout and
/// anything else the transport throws → `.retryLater` (the item is fine, the moment
/// is not; a 401 is an expired session, not a bad item, so the item must survive until the owner signs in again); every
/// other 4xx → `.failed("HTTP <code>")` and the item waits for the
/// owner's "Újra". Exceptions: an `addFocus` 409 is the focus cap (`.failed("INTENTION_FOCUS_CAP")`, retrying never
/// helps), an `addFocus` 2xx whose body cannot be read is retried (the replay is idempotent and returns the focus id), and
/// a chat 5xx is `.failed` (a resend could ask Boop twice; see `sendChatQuestion`).
public struct RitmusClient: OutboxSender {
    private let client: Client
    private let audioDirectory: URL
    private let memo = Memo()
    /// The training writes are sent by `TrainClient`, built once here: it remembers which server workout each
    /// queued set belongs to, and a fresh one per send would forget that between two items of the same session.
    private let train: TrainClient
    /// Sends the Pénz cash expenses (L5) over the hand-written JSON caller; nil = this client has none (tests that
    /// never queue one) — such an item waits rather than being refused.
    private let penz: PenzOutboxSender?
    /// Sends the Átrendezés accepts queued offline (B7 K3); nil = such an item waits rather than being refused.
    private let kapacitas: KapacitasOutboxSender?
    /// Sends the answers to an expert's opinion queued offline (Szakértők, mezo-r36n9.362); nil = such an item waits.
    private let szakertok: SzakertokSender?
    private let habit: HabitSender?
    /// Where a delivered supplement tick writes the intake ids it got back (the room's undo reads them); nil = tests
    /// that do not look.
    private let supplementTaken: SupplementTakenStore?

    /// `audioDirectory`: where `VoicePayload.fileName` is resolved (the outbox directory by default).
    ///
    /// `train`: **the app's own training client, not a fresh one.** `TrainClient` remembers which server workout
    /// a queued set belongs to, and that memory is what the player's online calls (the swap) read: with two
    /// instances the queue learns the workout id and the player never sees it.
    public init(client: Client, audioDirectory: URL = Outbox.defaultDirectory(), train: TrainClient? = nil,
                penz: PenzOutboxSender? = nil, kapacitas: KapacitasOutboxSender? = nil,
                supplementTaken: SupplementTakenStore? = nil, szakertok: SzakertokSender? = nil, habit: HabitSender? = nil) {
        self.client = client; self.audioDirectory = audioDirectory
        self.supplementTaken = supplementTaken
        self.train = train ?? TrainClient(client: client)
        self.penz = penz
        self.kapacitas = kapacitas
        self.szakertok = szakertok
        self.habit = habit
    }

    /// Work a retry must not repeat while the app runs: a transcript already paid for, a conversation already created.
    private actor Memo {
        var transcripts: [UUID: String] = [:]
        var conversations: [UUID: UUID] = [:]
        func transcript(_ id: UUID) -> String? { transcripts[id] }
        func conversation(_ id: UUID) -> UUID? { conversations[id] }
        func keep(transcript: String, for id: UUID) { transcripts[id] = transcript }
        func keep(conversation: UUID, for id: UUID) { conversations[id] = conversation }
        func forget(_ id: UUID) { transcripts[id] = nil; conversations[id] = nil }
    }

    // MARK: - OutboxSender

    public func send(_ item: OutboxItem) async -> OutboxSendResult {
        do {
            switch item.kind {
            case .checkIn, .checkInNote: return try await sendCheckIn(item)
            case .goal: return try await sendGoal(item)
            case .goalRemove: return try await sendGoalRemove(item)
            case .journal: return try await sendJournal(item)
            case .voice: return try await sendVoice(item)
            case .dayClose: return try await sendDayClose(item)
            case .chatQuestion: return try await sendChatQuestion(item)
            case .mealDraft: return await MealDraftSender(drafter: FoodClient(client: client), directory: audioDirectory).send(item)
            case .workoutStart, .workoutSet, .workoutSetEdit, .workoutSkipExercise, .workoutFeedback,
                 .workoutNote, .workoutFinish, .sportSession, .workoutAsPlanned:
                return await train.send(item)
            case .penzExpense:
                return await penz?.send(item) ?? .retryLater
            case .weightLog: return try await sendWeight(item)
            case .sleepLog: return try await sendSleep(item)
            case .dayAdjustment:
                return await kapacitas?.send(item) ?? .retryLater
            case .supplementTick: return try await sendSupplementTick(item)
            case .dayMarker: return try await sendDayMarker(item)
            case .szakertokAnswer: return await szakertok?.send(item) ?? .retryLater
            case .habitTick, .habitUntick: return await habit?.send(item) ?? .retryLater
            }
        } catch {
            // An answer whose body would not decode still carries its status; otherwise (no network, a timeout) the
            // write is idempotent, so asking again is safe.
            if let status = (error as? ClientError)?.response?.status.code {
                if (200..<300).contains(status) { return .sent(nil) }
                return item.kind == .chatQuestion ? Self.chatMap(status) : Self.map(status)
            }
            // No connection (or it dropped mid-request): not an attempt — a travel day must not burn the cap. A timeout
            // or any other transport error is a real try: it holds only its own chain and counts toward the cap.
            return Self.isNoConnection(error) ? .offline : .retryLater
        }
    }

    /// The phone has no connection to speak of (the URLError codes of a missing or dropped network path).
    static func isNoConnection(_ error: Error) -> Bool {
        let url = (error as? URLError) ?? ((error as? ClientError)?.underlyingError as? URLError)
        guard let code = url?.code else { return false }
        return Self.noConnectionCodes.contains(code)
    }

    private static let noConnectionCodes: Set<URLError.Code> = [
        .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed,
        .dataNotAllowed, .internationalRoamingOff,
    ]

    /// 2xx is handled by each caller; this is every other status.
    static func map(_ status: Int) -> OutboxSendResult {
        switch status {
        case 401, 409, 429, 500...599: .retryLater
        default: .failed("HTTP \(status)")
        }
    }

    private func malformed(_ what: String) -> OutboxSendResult { .failed("unreadable \(what) payload") }

    // MARK: - Check-in

    private func sendCheckIn(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(CheckInPayload.self, from: item.payload) else { return malformed("check-in") }
        // Only the evening close writes the 20:00 slot (a merge write on the server); a Boop check-in never does.
        guard p.slot != "20:00" else { return .failed("the 20:00 slot is written by the day close only") }
        typealias Schemas = Components.Schemas
        let v = p.values
        let snapshot: Schemas.CheckInSnapshot? = p.snapshot.flatMap { s in
            s.isEmpty ? nil : Schemas.CheckInSnapshot(
                hrBpm: s.hrBpm, hrAt: s.hrAt, hrvMs: s.hrvMs, hrvAt: s.hrvAt, hrvUsualMs: s.hrvUsualMs, steps: s.steps,
                stepsIsDayTotal: false, sleepMinutes: s.sleepMinutes, source: s.source, computedBy: .phone)
        }
        let request = Schemas.SaveCheckInRequest(
            date: item.date, slotTime: p.slot, state: "done",
            energy: v["energy"], stress: v["stress"], body: v["body"], mental: v["mental"], mood: v["mood"],
            rested: v["rested"], soreness: v["soreness"], pain: p.pain,
            painRegions: p.painRegions.isEmpty ? nil : p.painRegions.compactMap(Schemas.PainRegion.init(rawValue:)),
            painIntensity: p.painIntensity, motivation: v["motivation"], hunger: v["hunger"], craving: v["craving"],
            cravingKinds: p.cravingKinds.isEmpty ? nil : p.cravingKinds.compactMap(Schemas.CravingKind.init(rawValue:)),
            digestion: v["digestion"], connection: v["connection"], dayRating: v["day"],
            askedItems: p.askedItems.compactMap(Schemas.CheckInItemId.init(rawValue:)),
            adaptiveItem: p.adaptiveItem.flatMap(Schemas.CheckInItemId.init(rawValue:)),
            quickExit: p.quickExit, note: p.note, capturedAt: item.capturedAt, snapshot: snapshot)
        switch try await client.saveCheckIn(body: .json(request)) {
        case .ok: return .sent(nil)
        case .badRequest: return Self.map(400)
        case .unauthorized: return Self.map(401)
        case .undocumented(let code, _): return Self.map(code)
        }
    }

    // MARK: - Goal

    private func sendGoal(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(GoalPayload.self, from: item.payload) else { return malformed("goal") }
        let focusCap = OutboxSendResult.failed("INTENTION_FOCUS_CAP")
        do {
            switch try await client.addFocus(body: .json(.init(date: item.date, text: p.text, clientRef: item.id.uuidString))) {
            case .ok(let ok): return .sent(RitmusPayload.encode(try ok.body.json))
            case .badRequest: return Self.map(400)
            case .unauthorized: return Self.map(401)
            case .conflict: return focusCap
            case .undocumented(409, _): return focusCap
            case .undocumented(let code, _): return Self.map(code)
            }
        } catch let error as ClientError {
            // The focus id lives in the body; a 2xx we cannot read is replayed rather than reported as sent without it.
            if let status = error.response?.status.code, (200..<300).contains(status) { return .retryLater }
            throw error
        }
    }

    private func sendGoalRemove(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(GoalRemovePayload.self, from: item.payload) else { return malformed("goal removal") }
        var focusId = p.focusId?.uuidString.lowercased()
        if focusId == nil {
            // A goal set on the phone: the add is idempotent on its client ref, so replaying it returns the live focus
            // (no cap check) — or adds it if it never arrived, to be removed right after.
            guard let ref = p.goalRef, let text = p.text else { return malformed("goal removal") }
            switch try await client.addFocus(body: .json(.init(date: item.date, text: text, clientRef: ref.uuidString))) {
            case .ok(let ok): focusId = try ok.body.json.id.lowercased()
            case .conflict, .undocumented(409, _): return .sent(nil)   // the cap: no live focus carries that ref
            case .badRequest: return Self.map(400)
            case .unauthorized: return Self.map(401)
            case .undocumented(let code, _): return Self.map(code)
            }
        }
        guard let focusId else { return .retryLater }
        switch try await client.removeFocus(path: .init(id: focusId)) {
        case .noContent, .notFound: return .sent(nil)   // already gone is as good as removed
        case .unauthorized: return Self.map(401)
        case .undocumented(let code, _): return Self.map(code)
        }
    }

    // MARK: - Journal and voice

    private func sendJournal(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(JournalPayload.self, from: item.payload) else { return malformed("journal") }
        return try await createJournal(item, text: p.text)
    }

    private func createJournal(_ item: OutboxItem, text: String) async throws -> OutboxSendResult {
        let request = Components.Schemas.CreateJournalEntryRequest(
            text: text, occurredOn: item.date, source: "boop", clientRef: item.id.uuidString)
        switch try await client.createJournalEntry(body: .json(request)) {
        case .created: return .sent(nil)
        case .badRequest: return Self.map(400)
        case .unauthorized: return Self.map(401)
        case .undocumented(let code, _): return Self.map(code)
        }
    }

    /// A weight off the scale (`mezo-r36n9.154`): the server's weight log, keyed by day (a second one the same day
    /// replaces the first server-side).
    private func sendWeight(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decodeWeightLog(item.payload) else { return malformed("weight log") }
        switch try await client.logWeight(body: .json(.init(date: p.date, weightKg: p.weightKg))) {
        case .created: return .sent(nil)
        case .badRequest: return Self.map(400)
        case .unauthorized: return Self.map(401)
        case .undocumented(let code, _): return Self.map(code)
        }
    }

    /// A supplement group taken: one intake per protocol item of the daypart, each keyed from `supplementRef`, so a
    /// resend after a lost answer never duplicates. The returned intake ids go to the taken store for the room's undo.
    private func sendSupplementTick(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(SupplementTickPayload.self, from: item.payload) else { return malformed("supplement tick") }
        do {
            let ids = try await FoodClient(client: client).tickGroupIntakes(
                daypart: p.daypart, clientRef: supplementRef(day: p.day, daypart: p.daypart), capturedAt: item.capturedAt)
            supplementTaken?.markTaken(day: p.day, daypart: p.daypart, ids: ids)
            return .sent(nil)
        } catch let e as FoodFetchError {
            switch e {
            case .offline: return .offline
            case .rejected, .needsCredit: return Self.map(400)
            case .notFound: return Self.map(404)
            case .unauthorized, .unavailable, .conflict, .server, .slow: return .retryLater
            }
        }
    }

    /// A Napló day marker (`mezo-r36n9.288.5`): the day's whole count of one kind (idempotent, last write wins).
    private func sendDayMarker(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(DayMarkerPayload.self, from: item.payload) else { return malformed("day marker") }
        switch try await client.setDayMarker(path: .init(date: p.day, kind: p.kind.rawValue), body: .json(.init(count: p.count))) {
        case .ok: return .sent(nil)
        case .badRequest: return Self.map(400)
        case .unauthorized: return Self.map(401)
        case .undocumented(let code, _): return (200..<300).contains(code) ? .sent(nil) : Self.map(code)
        }
    }

    /// The day markers of `from...to` (`yyyy-MM-dd`, both ends inclusive).
    public func fetchDayMarkers(from: String, to: String) async throws -> [DayMarkerPayload] {
        do {
            switch try await client.listDayMarkers(query: .init(from: from, to: to)) {
            case .ok(let ok):
                return try ok.body.json.items.compactMap { m in
                    DayMarkKind(rawValue: m.kind).map { DayMarkerPayload(day: m.date, kind: $0, count: m.count) }
                }
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .badRequest, .undocumented: throw RitmusFetchError.server
            }
        } catch let e as RitmusFetchError {
            throw e
        } catch {
            throw Self.isNoConnection(error) ? RitmusFetchError.offline : RitmusFetchError.server
        }
    }

    /// What of each day has which version at the server (`DayChanges` compares two answers).
    public func fetchDayVersions(from: String, to: String) async throws -> [String: [String: String]] {
        do {
            switch try await client.getDayVersions(query: .init(from: from, to: to)) {
            case .ok(let ok):
                return Dictionary(try ok.body.json.map { ($0.date, $0.kinds.additionalProperties) }, uniquingKeysWith: { _, last in last })
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .badRequest, .undocumented: throw RitmusFetchError.server
            }
        } catch let e as RitmusFetchError {
            throw e
        } catch {
            throw Self.isNoConnection(error) ? RitmusFetchError.offline : RitmusFetchError.server
        }
    }

    /// A night typed by hand (`mezo-r36n9.154`): the server's sleep log for the morning it ended on.
    private func sendSleep(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decodeSleepLog(item.payload) else { return malformed("sleep log") }
        let body = Components.Schemas.LogSleepRequest(date: p.date, bedtime: p.bedtime, wakeup: p.wakeup,
                                                      durationH: p.durationH, quality: p.quality)
        switch try await client.logSleep(body: .json(body)) {
        case .created: return .sent(nil)
        case .badRequest: return Self.map(400)
        case .unauthorized: return Self.map(401)
        case .undocumented(let code, _): return Self.map(code)
        }
    }

    /// Transcript first (once per run), then the target's write — the journal line with the item's client ref, or the
    /// check-in's same-slot upsert carrying the transcript as its note; the recording is deleted only after it is stored.
    private func sendVoice(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(VoicePayload.self, from: item.payload) else { return malformed("voice") }
        let file = audioDirectory.appendingPathComponent(p.fileName)
        var text = await memo.transcript(item.id)
        if text == nil {
            guard let audio = try? Data(contentsOf: file) else { return .failed("audio file missing") }
            switch try await client.transcribeVoiceNote(body: Self.voiceBody(audio, name: file.lastPathComponent)) {
            case .ok(let ok): text = try ok.body.json.text.trimmingCharacters(in: .whitespacesAndNewlines)
            case .badRequest: return Self.map(400)
            case .unauthorized: return Self.map(401)
            case .notFound: return Self.map(404)
            case .badGateway: return Self.map(502)
            case .undocumented(let code, _): return Self.map(code)
            }
            await memo.keep(transcript: text ?? "", for: item.id)
        }
        guard let transcript = text, !transcript.isEmpty else { return .failed("no speech in the recording") }
        let result: OutboxSendResult
        switch p.target {
        case .journal:
            result = try await createJournal(item, text: transcript)
        case .checkInNote(var checkIn):
            checkIn.note = transcript
            var followUp = item
            followUp.kind = .checkInNote
            followUp.payload = RitmusPayload.encode(checkIn)
            result = try await sendCheckIn(followUp)
        }
        guard case .sent = result else { return result }
        try? FileManager.default.removeItem(at: file)
        await memo.forget(item.id)
        return .sent(RitmusPayload.encode(VoiceTranscript(text: transcript)))
    }

    private static func voiceBody(_ audio: Data, name: String) -> Operations.transcribeVoiceNote.Input.Body {
        let part = Operations.transcribeVoiceNote.Input.Body.multipartFormPayload.audio(
            .init(payload: .init(body: HTTPBody(audio)), filename: name))
        return .multipartForm(MultipartBody([part]))
    }

    /// The server's transcript of a recording, asked for directly (the goal field: nothing is queued, the text only fills
    /// the field). Throws `RitmusFetchError` (`.offline` without net).
    public func transcribe(_ file: URL) async throws -> String {
        guard let audio = try? Data(contentsOf: file) else { throw RitmusFetchError.server }
        do {
            switch try await client.transcribeVoiceNote(body: Self.voiceBody(audio, name: file.lastPathComponent)) {
            case .ok(let ok): return try ok.body.json.text.trimmingCharacters(in: .whitespacesAndNewlines)
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .badRequest, .notFound, .badGateway, .undocumented: throw RitmusFetchError.server
            }
        } catch { throw Self.fetchError(error) }
    }

    // MARK: - Day close

    private func sendDayClose(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(DayClosePayload.self, from: item.payload) else { return malformed("day close") }
        typealias Schemas = Components.Schemas
        let evening: Schemas.DayCloseEveningCheckIn? = p.eveningCheckIn.map { e in
            let v = e.values
            return Schemas.DayCloseEveningCheckIn(
                mood: v["mood"], stress: v["stress"], body: v["body"], mental: v["mental"], motivation: v["motivation"],
                hunger: v["hunger"], craving: v["craving"],
                cravingKinds: e.cravingKinds.isEmpty ? nil : e.cravingKinds.compactMap(Schemas.CravingKind.init(rawValue:)),
                digestion: v["digestion"], connection: v["connection"], soreness: v["soreness"], rested: v["rested"],
                pain: e.pain,
                painRegions: e.painRegions.isEmpty ? nil : e.painRegions.compactMap(Schemas.PainRegion.init(rawValue:)),
                painIntensity: e.painIntensity, askedItems: e.askedItems.compactMap(Schemas.CheckInItemId.init(rawValue:)),
                quickExit: e.quickExit)
        }
        let request = Components.Schemas.DayCloseRequest(
            capturedAt: item.capturedAt, clientRef: (p.clientRef ?? item.id).uuidString, eveningEnergy: p.eveningEnergy,
            dayRating: p.dayBalance == nil ? p.dayRating : nil, dayBalance: p.dayBalance,
            eveningCheckIn: evening.map { .init(value1: $0) }, goalText: p.goalText,
            goalOutcome: p.goalOutcome.flatMap(Components.Schemas.DayCloseRequest.goalOutcomePayload.init(rawValue:)),
            planGoals: p.planGoals.map { .init(id: $0.id, title: $0.title, result: $0.result, met: $0.met) },
            journalClientRef: p.journalClientRef?.uuidString)
        switch try await client.putDayClose(path: .init(date: item.date), body: .json(request)) {
        case .ok: return .sent(nil)
        case .badRequest: return Self.map(400)
        case .unauthorized: return Self.map(401)
        case .undocumented(let code, _): return Self.map(code)
        }
    }

    // MARK: - Chat

    /// A conversation is created on the first question (channel `boop`); once created it is remembered for the retries of
    /// this run, so a failed send does not leave a conversation behind per attempt.
    ///
    /// `sendMessage` carries no client ref, so a resend (`attempts > 0`) into a known conversation first reads its turns:
    /// when the last owner turn is this very question, the earlier send did arrive and the question counts as sent (the
    /// answer after it is handed back). A 5xx on chat is `.failed` — the bubble offers *Újra* instead of a silent retry
    /// that could ask twice; no network stays `.offline` (asked again when the net is back).
    private func sendChatQuestion(_ item: OutboxItem) async throws -> OutboxSendResult {
        guard let p = RitmusPayload.decode(ChatQuestionPayload.self, from: item.payload) else { return malformed("chat") }
        var conversation = p.conversationId
        if conversation == nil { conversation = await memo.conversation(item.id) }
        if item.attempts > 0, let id = conversation, let answer = try await alreadyAsked(p.text, in: id) {
            await memo.forget(item.id)
            return .sent(RitmusPayload.encode(ChatReply(conversationId: id, content: answer)))
        }
        if conversation == nil {
            switch try await client.createConversation(body: .json(.init(channel: .boop, title: p.title))) {
            case .created(let ok):
                guard let made = UUID(uuidString: try ok.body.json.id) else { return .failed("conversation id is not a UUID") }
                conversation = made
                await memo.keep(conversation: made, for: item.id)
            case .unauthorized: return Self.chatMap(401)
            case .undocumented(let code, _): return Self.chatMap(code)
            }
        }
        guard let id = conversation else { return .retryLater }
        switch try await client.sendMessage(path: .init(conversationId: id.uuidString.lowercased()),
                                            body: .json(.init(content: p.text,
                                                              mode: p.mode.flatMap(Components.Schemas.SendMessageRequest.modePayload.init(rawValue:))))) {
        case .ok(let ok):
            await memo.forget(item.id)
            return .sent(RitmusPayload.encode(ChatReply(conversationId: id, content: try ok.body.json.content)))
        case .badRequest: return Self.chatMap(400)
        case .unauthorized: return Self.chatMap(401)
        case .notFound: return Self.chatMap(404)
        case .undocumented(let code, _): return Self.chatMap(code)
        }
    }

    /// Chat statuses: like every write, except that a 5xx is not retried silently (the question may have been stored).
    static func chatMap(_ status: Int) -> OutboxSendResult {
        (500...599).contains(status) ? .failed("HTTP \(status)") : map(status)
    }

    /// The answer after `text` when the conversation's last owner turn is `text` (an earlier send arrived); nil = not asked.
    private func alreadyAsked(_ text: String, in id: UUID) async throws -> String? {
        guard case .ok(let ok) = try await client.listMessages(path: .init(conversationId: id.uuidString.lowercased())) else {
            return nil
        }
        let turns = try ok.body.json
        guard let last = turns.lastIndex(where: { $0.role == "user" }), turns[last].content == text else { return nil }
        return turns[(last + 1)...].first { $0.role != "user" }?.content ?? ""
    }

    // MARK: - Fetches

    /// The day as the server has it: done check-ins, the day's focus, the close (404 = not closed).
    /// The day's journal lines on the server, newest first (`mezo-r36n9.159`): the Napló day sheet's A NAP SORAI,
    /// so a line written for a past day is visible where it was put.
    public func journalLines(on date: String) async throws -> [JournalLineLite] {
        switch try await client.listJournalEntries(query: .init(from: date, to: date)) {
        case .ok(let ok):
            return try ok.body.json.compactMap { e in
                guard let id = UUID(uuidString: e.id) else { return nil }
                return JournalLineLite(id: id, text: e.text, occurredOn: e.occurredOn, createdAt: e.createdAt)
            }
        case .unauthorized: throw RitmusFetchError.unauthorized
        case .undocumented: throw RitmusFetchError.server
        }
    }

    public func fetchDay(_ date: String) async throws -> ServerDay {
        var day = ServerDay(date: date)
        do {
            switch try await client.listCheckInsForDay(query: .init(date: date)) {
            case .ok(let ok): day.checkIns = try ok.body.json.filter { $0.state == "done" }.map(Self.ledgerCheckIn)
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .undocumented: throw RitmusFetchError.server
            }
            switch try await client.getIntentionDay(path: .init(date: date)) {
            case .ok(let ok):
                day.goal = try ok.body.json.foci.first.map {
                    LedgerGoal(id: UUID(uuidString: $0.id) ?? Self.stableId("focus-\($0.id)"), text: $0.text, setAt: .distantPast,
                               focusId: UUID(uuidString: $0.id))
                }
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .undocumented: throw RitmusFetchError.server
            }
            switch try await client.getDayClose(path: .init(date: date)) {
            case .ok(let ok):
                day.close = Self.ledgerClose(try ok.body.json, date: date)
            case .notFound: break
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .undocumented: throw RitmusFetchError.server
            }
        } catch { throw Self.fetchError(error) }
        return day
    }

    /// The days `from…to` as the server has them, for the Napló list: the closes in one call, each day's done check-ins
    /// in parallel (a day with neither comes back empty). Throws `RitmusFetchError`.
    public func fetchNaplo(from: String, to: String) async throws -> [ServerDay] {
        let dates = NaploDays.days(from: from, to: to)
        do {
            var closes: [String: LedgerClose] = [:]
            switch try await client.listDayCloses(query: .init(from: from, to: to)) {
            case .ok(let ok): for c in try ok.body.json { closes[c.date] = Self.ledgerClose(c, date: c.date) }
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .badRequest, .undocumented: throw RitmusFetchError.server
            }
            let client = client
            let checkIns = try await withThrowingTaskGroup(of: (String, [LedgerCheckIn]).self) { group in
                for date in dates {
                    group.addTask {
                        switch try await client.listCheckInsForDay(query: .init(date: date)) {
                        case .ok(let ok): return (date, try ok.body.json.filter { $0.state == "done" }.map(Self.ledgerCheckIn))
                        case .unauthorized: throw RitmusFetchError.unauthorized
                        case .undocumented: throw RitmusFetchError.server
                        }
                    }
                }
                var out: [String: [LedgerCheckIn]] = [:]
                for try await (date, list) in group { out[date] = list }
                return out
            }
            return dates.map { ServerDay(date: $0, checkIns: checkIns[$0] ?? [], close: closes[$0]) }
        } catch { throw Self.fetchError(error) }
    }

    /// Every focus text of the given days (date → texts in order), for the "N napja nem volt" goal chips.
    public func fetchGoals(_ dates: [String]) async throws -> [String: [String]] {
        var out: [String: [String]] = [:]
        do {
            for date in dates {
                switch try await client.getIntentionDay(path: .init(date: date)) {
                case .ok(let ok): out[date] = try ok.body.json.foci.map(\.text)
                case .unauthorized: throw RitmusFetchError.unauthorized
                case .undocumented: throw RitmusFetchError.server
                }
            }
        } catch { throw Self.fetchError(error) }
        return out
    }

    /// The item list of each of the four slots (the three moments and the evening close's `20:00`).
    public func fetchPlans(_ date: String) async throws -> [String: CheckInPlanLite] {
        var plans: [String: CheckInPlanLite] = [:]
        do {
            for slot in CheckInMoment.allCases.map(\.slotId) + ["20:00"] {
                switch try await client.getCheckInPlan(query: .init(date: date, slotTime: slot)) {
                case .ok(let ok):
                    let body = try ok.body.json
                    plans[slot] = CheckInPlanLite(slot: slot, adaptiveItem: body.adaptive?.id.rawValue,
                                                  adaptiveWhy: body.adaptive?.why, items: body.items.map(\.id.rawValue))
                case .unauthorized: throw RitmusFetchError.unauthorized
                case .badRequest, .undocumented: throw RitmusFetchError.server
                }
            }
        } catch { throw Self.fetchError(error) }
        return plans
    }

    /// Fetches the day's plans and keeps them in the ledger store, so an offline check-in still has its question.
    @MainActor
    public func refreshPlans(_ date: String, into store: LedgerStore) async throws {
        store.cachePlans(Array(try await fetchPlans(date).values), date: date)
    }

    /// Boop's one sentence for a closed day (cached on the server; 503 → `.unavailable`).
    public func line(_ date: String) async throws -> String {
        do {
            switch try await client.generateDayCloseLine(path: .init(date: date)) {
            case .ok(let ok): return try ok.body.json.line
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .serviceUnavailable: throw RitmusFetchError.unavailable
            case .notFound, .undocumented: throw RitmusFetchError.server
            }
        } catch { throw Self.fetchError(error) }
    }

    /// Boop's line after a check-in of that slot (503 → `.unavailable`).
    public func checkInLine(_ date: String, slot: String) async throws -> String {
        do {
            switch try await client.generateCheckInLine(path: .init(date: date), body: .json(.init(slot: slot))) {
            case .ok(let ok): return try ok.body.json.line
            case .unauthorized: throw RitmusFetchError.unauthorized
            case .serviceUnavailable: throw RitmusFetchError.unavailable
            case .badRequest, .undocumented: throw RitmusFetchError.server
            }
        } catch { throw Self.fetchError(error) }
    }

    private static func fetchError(_ error: Error) -> RitmusFetchError {
        if let e = error as? RitmusFetchError { return e }
        switch (error as? ClientError)?.response?.status.code {
        case 401?: return .unauthorized
        case 503?: return .unavailable
        case .some: return .server
        case nil: break
        }
        return isNetworkFailure(error) ? .offline : .server
    }

    private static func ledgerClose(_ c: Components.Schemas.DayCloseResponse, date: String) -> LedgerClose {
        LedgerClose(id: stableId("close-\(date)"), capturedAt: c.closedAt, eveningEnergy: c.eveningEnergy,
                    dayRating: c.dayRating, goalText: c.goalText, goalOutcome: c.goalOutcome?.rawValue,
                    planGoals: c.planGoals.map { PlanGoalPayload(id: $0.id, title: $0.title, result: $0.result, met: $0.met) },
                    journalText: c.journalText, boopLine: c.boopLine, web: c.source == .web)
    }

    private static func ledgerCheckIn(_ c: Components.Schemas.CheckInResponse) -> LedgerCheckIn {
        let numbers: [(String, Int?)] = [
            ("energy", c.energy), ("mood", c.mood), ("stress", c.stress), ("body", c.body), ("mental", c.mental),
            ("rested", c.rested), ("soreness", c.soreness), ("motivation", c.motivation), ("hunger", c.hunger),
            ("craving", c.craving), ("digestion", c.digestion), ("connection", c.connection), ("day", c.dayRating),
        ]
        var values: [String: Int] = [:]
        for (key, value) in numbers { if let value { values[key] = value } }
        return LedgerCheckIn(
            id: UUID(uuidString: c.id) ?? stableId("checkin-\(c.id)"), slot: c.slotTime, capturedAt: c.savedAt, values: values,
            pain: c.pain, painRegions: (c.painRegions ?? []).map(\.rawValue), painIntensity: c.painIntensity,
            cravingKinds: (c.cravingKinds ?? []).map(\.rawValue), askedItems: (c.askedItems ?? []).map(\.rawValue),
            quickExit: c.quickExit ?? false, note: c.note,
            snapshot: c.snapshot.flatMap { s in
                let v = CheckInSnapshotValue(hrBpm: s.hrBpm, hrAt: s.hrAt, hrvMs: s.hrvMs, hrvAt: s.hrvAt, hrvUsualMs: s.hrvUsualMs,
                                             steps: s.steps, sleepMinutes: s.sleepMinutes, source: s.source)
                return v.isEmpty ? nil : v
            })
    }

    /// A UUID derived from a string, for server rows that carry no id of their own (the close of a day).
    static func stableId(_ key: String) -> UUID {
        let bytes = Array(SHA256.hash(data: Data(key.utf8)).prefix(16))
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7], bytes[8], bytes[9],
                           bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}

/// One journal line of a day as the server keeps it: the day it is about and the moment it was written.
public struct JournalLineLite: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let occurredOn: String
    public let createdAt: Date

    public init(id: UUID, text: String, occurredOn: String, createdAt: Date) {
        self.id = id; self.text = text; self.occurredOn = occurredOn; self.createdAt = createdAt
    }
}
