import Foundation
import Observation
import BoopCore
import BoopDesign

/// One check-in from open to payoff (spec §5.2, §6, §7.2; mezo-r36n9.340 §5.7): the slot's items from the server's plan,
/// answered on a dial (`QuestionFlow`); *Tovább* keeps the shown value, *Kihagyom* leaves it out, the back arrow steps
/// back to the answer given, "Most csak ennyi" (from the second item) saves what is answered with `quickExit`. Saving writes the phone first,
/// then the outbox delivers; Boop's line follows online, a calm line offline.
@MainActor @Observable
final class CheckinFlow {
    enum PainStage: Equatable { case gate, details }

    /// Boop's sentence on the payoff screen.
    enum Line: Equatable {
        case waiting
        case line(String)
        /// Saved on the phone; Boop looks once there is net.
        case offline(String)
        /// No sentence (the model is resting, or the server refused the check-in).
        case none
    }

    struct Saved: Equatable {
        var checkIn: LedgerCheckIn
        var payload: CheckInPayload
        let date: String
    }

    /// The day and the moment shown at open; saving re-decides both from the capture time (spec §7.2), so a check-in
    /// opened at 14:29 and saved at 14:31 is délután, and one saved after midnight belongs to the new day.
    private(set) var date: String
    private(set) var moment: CheckInMoment
    let openedAt: Date
    /// "A délit már kitöltötted 12:40-kor — felülírod?" when this moment's slot is already done today.
    let overwriteNotice: String?
    /// The run through the questions (shared with the evening close).
    private(set) var run: QuestionFlow
    var questions: [CheckInQuestion] { run.questions }
    var index: Int { run.index }
    private(set) var saving = false
    /// The phone could not keep the check-in (disk) — shown under the buttons, nothing is lost silently.
    private(set) var saveProblem: String?
    private(set) var saved: Saved?
    /// After saving: the check-in is waiting for the net.
    private(set) var offline = false
    private(set) var line: Line = .waiting

    @ObservationIgnored private let env: RitmusEnvironment
    @ObservationIgnored private var startValues: [String: Int] = [:]
    /// Items the day already has an answer to (the dial starts there).
    @ObservationIgnored private var answeredToday: Set<String> = []

    /// A missed moment of a day, caught up from the Napló (`mezo-r36n9.159`, spec §3.5): the day and the moment are
    /// fixed, the check-in is stamped at the moment's own time.
    struct CatchUp: Equatable {
        let date: String
        let moment: CheckInMoment
    }

    @ObservationIgnored private let catchUp: CatchUp?
    var isCatchUp: Bool { catchUp != nil }

    init(env: RitmusEnvironment, catchUp: CatchUp? = nil) {
        self.env = env
        self.catchUp = catchUp
        let now = env.clock()
        openedAt = now
        let dayKey = catchUp?.date ?? env.day(of: now)
        date = dayKey
        let moment = catchUp?.moment ?? CheckInMoment.moment(at: now, calendar: env.calendar)
        self.moment = moment
        let day = env.ledger.ledger(for: dayKey)
        let questions = Self.questions(env: env, date: dayKey, slot: moment.slotId)
        run = QuestionFlow(questions: questions, startValues: [:])
        if let done = day.checkIns.first(where: { $0.slot == moment.slotId }) {
            overwriteNotice = "A \(Self.doneWord(moment)) már kitöltötted \(Self.clock(done.capturedAt, env.calendar))-kor — felülírod?"
        } else {
            overwriteNotice = nil
        }
        for q in questions { remember(q.key, from: day.checkIns) }
        run = QuestionFlow(questions: questions, startValues: startValues)
    }

    // MARK: - What the screen shows

    var current: CheckInQuestion { run.current ?? questions[questions.count - 1] }
    var isLast: Bool { run.isLast }
    /// "Most csak ennyi" from the second item on.
    var canQuickExit: Bool { run.canQuickExit && saved == nil }
    var canGoBack: Bool { run.canGoBack && saved == nil && !saving }
    /// The dial's value: what was given here, else the last answer of the day (else the item's start).
    var value: Int { run.value }
    var painStage: PainStage { run.showsPainGate ? .gate : .details }
    /// The chips chosen on the shown item (craving kinds or pain regions).
    var picked: [String] { run.picked }
    /// The day's last answer to the shown item, for "legutóbb N volt" (nil when there is none yet).
    var previous: Int? { answeredToday.contains(current.key) ? startValues[current.key] : nil }
    /// "Délután · 16:02".
    var momentLabel: String {
        if let catchUp { return catchUpLabel(date: catchUp.date, moment: catchUp.moment, today: env.today, calendar: env.calendar) }
        return "\(Self.momentName(moment)) · \(Self.clock(openedAt, env.calendar))"
    }
    /// "MENTVE · 16:02" — the capture time.
    var savedTimeLabel: String? { saved.map { "MENTVE · \(Self.clock($0.checkIn.capturedAt, env.calendar))" } }
    func isSelected(_ option: String) -> Bool { run.picked.contains(option) }

    // MARK: - Answering

    func setValue(_ v: Int) {
        guard saved == nil else { return }
        run.setValue(v)
    }

    /// *Tovább* / *Kész*: keeps the shown value and moves on (the last one saves). In the pain gate it waits for Nem/Igen.
    func next() async {
        guard saved == nil, !saving, !run.showsPainGate else { return }
        if run.next() { await save(quickExit: false) }
    }

    /// *Kihagyom*: the item was shown but is not sent.
    func skip() async {
        guard saved == nil, !saving else { return }
        if run.skip() { await save(quickExit: false) }
    }

    /// The pain gate: *Nem* moves on, *Igen* opens the regions and the intensity.
    func answerPain(_ yes: Bool) async {
        guard saved == nil, current.kind == .pain, run.showsPainGate else { return }
        if yes { run.painYesTapped() } else if run.painNo() { await save(quickExit: false) }
    }

    /// A pain region or a craving kind chip.
    func toggleOption(_ id: String) {
        guard saved == nil else { return }
        run.togglePick(id)
    }

    /// The back arrow / a swipe from the left edge: the previous item with the answer given there.
    func back() {
        guard canGoBack else { return }
        run.back()
    }

    /// "Most csak ennyi": saves what is answered so far.
    func quickExit() async {
        guard canQuickExit, !saving else { return }
        await save(quickExit: true)
    }

    /// The server's set for the slot (mezo-r36n9.340 spec §5.2): today's cached plan → the last cached one for the slot
    /// → the built-in copy.
    static func questions(env: RitmusEnvironment, date: String, slot: String) -> [CheckInQuestion] {
        CheckInQuestions.questions(slot: slot, today: env.ledger.ledger(for: date).plans[slot],
                                   lastForSlot: env.ledger.lastCachedPlan(slot: slot, before: date))
    }

    /// The plan arrived after opening: its set replaces the fallback one while nothing is answered yet.
    func refreshQuestions() {
        guard saved == nil, run.answers.isEmpty, run.index == 0 else { return }
        let fresh = Self.questions(env: env, date: date, slot: moment.slotId)
        guard fresh.map(\.key) != questions.map(\.key) else { return }
        let checkIns = env.ledger.ledger(for: date).checkIns
        for q in fresh { remember(q.key, from: checkIns) }
        run = QuestionFlow(questions: fresh, startValues: startValues)
    }

    private func remember(_ key: String, from checkIns: [LedgerCheckIn]) {
        startValues[key] = CheckInQuestions.startValue(for: key, checkIns: checkIns)
        if checkIns.contains(where: { key == "pain" ? $0.painIntensity != nil : $0.values[key] != nil }) { answeredToday.insert(key) }
    }

    // MARK: - Saving

    private func save(quickExit: Bool) async {
        guard saved == nil, !saving else { return }
        saving = true
        saveProblem = nil
        let capturedAt: Date
        if let catchUp {
            // A catch-up keeps its day and moment and is stamped at the moment's own time (spec §3.5), so the energy
            // dot and the Health snapshot belong to that day.
            capturedAt = catchUp.moment.time(on: catchUp.date, calendar: env.calendar) ?? env.clock()
        } else {
            capturedAt = env.clock()
            // The slot and the day are the capture's (the phone's clock at saving), not the opening's.
            moment = CheckInMoment.moment(at: capturedAt, calendar: env.calendar)
            date = env.day(of: capturedAt)
        }
        let asked = quickExit ? run.shownItems : run.askedItems
        let values = run.values
        let snapshot = await env.snapshot(at: capturedAt)
        let payload = CheckInPayload(
            slot: moment.slotId, values: values, pain: run.pain,
            painRegions: run.painRegions, painIntensity: run.painIntensity, cravingKinds: run.cravingKinds,
            askedItems: asked, adaptiveItem: nil, quickExit: quickExit,
            snapshot: snapshot.isEmpty ? nil : snapshot)
        let checkIn = LedgerCheckIn(
            id: UUID(), slot: payload.slot, capturedAt: capturedAt, values: values, pain: payload.pain,
            painRegions: payload.painRegions, painIntensity: payload.painIntensity, cravingKinds: payload.cravingKinds,
            askedItems: asked, quickExit: quickExit, snapshot: payload.snapshot)
        do {
            try await env.capture(checkIn, payload: payload, date: date)
        } catch {
            saveProblem = "Nem sikerült elmenteni a telefonra. Próbáld újra."
            saving = false
            return
        }
        saved = Saved(checkIn: checkIn, payload: payload, date: date)
        saving = false
        await settle(checkIn.id)
    }

    /// Delivers the check-in, then asks Boop for his line (online) or says the calm line (offline).
    private func settle(_ id: UUID) async {
        if await env.deliver(id) {
            offline = false
            do {
                line = .line(try await env.checkInLine(date: date, slot: moment.slotId))
            } catch RitmusFetchError.offline {
                line = .offline(Self.calmLine(moment))
            } catch {
                line = .none
            }
        } else if await env.isWaiting(id) {
            offline = true
            line = .offline(Self.calmLine(moment))
        } else {
            line = .none
        }
    }

    /// The optional sentence after saving: the check-in's `note`, sent as a follow-up of the same slot carrying every
    /// value again (same client ref and moment, so the pending dot clears and does not move). False when the phone
    /// could not keep it (`saveProblem` says so) — the row must not show it as saved.
    @discardableResult
    func addNote(_ text: String) async -> Bool {
        let note = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty, var s = saved else { return false }
        saveProblem = nil
        s.checkIn.note = note
        s.payload.note = note
        do {
            try await env.capture(s.checkIn, payload: s.payload, kind: .checkInNote, date: s.date)
        } catch {
            saveProblem = "Nem sikerült elmenteni a mondatot. Próbáld újra."
            return false
        }
        saved = s
        let id = s.checkIn.id
        // The check-in itself may still be on its way: the note goes right after it, and the row must not wait for both.
        if await env.outbox.isFlushing { Task { await deliverNote(id) } } else { await deliverNote(id) }
        return true
    }

    private func deliverNote(_ id: UUID) async {
        if !(await env.deliver(id)), await env.isWaiting(id) { offline = true }
    }

    /// What became of a recorded sentence the phone could not write down itself.
    enum VoiceNoteOutcome: Equatable {
        /// The server wrote it down; it is the check-in's note now.
        case transcribed(String)
        /// No net: the recording waits in the outbox and becomes the note later.
        case waiting
        /// The phone could not keep it, or the server could not use it (`saveProblem` says so).
        case failed
    }

    /// A recording without an on-device transcript (B3 Task 10 ruling): queued as a `voice` item aimed at this check-in's
    /// note — after the transcript the sender upserts the same slot with every value plus the note. Its own id keeps the
    /// check-in in front of it in the queue; its date and moment are the check-in's.
    func addVoiceNote(fileName: String) async -> VoiceNoteOutcome {
        guard let s = saved else { return .failed }
        saveProblem = nil
        let item = OutboxItem(id: UUID(), kind: .voice, date: s.date, capturedAt: s.checkIn.capturedAt,
                              payload: RitmusPayload.encode(VoicePayload(fileName: fileName, target: .checkInNote(s.payload))))
        do {
            try await env.outbox.enqueue(item)
        } catch {
            // not kept: the item and its recording go (the row is back to idle for another try)
            await env.outbox.remove(item.id)
            env.recorder?.discard(.recording(fileName: fileName))
            saveProblem = "Nem sikerült elmenteni a felvételt. Próbáld újra."
            return .failed
        }
        if await env.deliver(item.id) {
            let note = env.ledger.ledger(for: s.date).checkIns.first { $0.slot == s.payload.slot }?.note ?? ""
            if !note.isEmpty { saved?.checkIn.note = note; saved?.payload.note = note }
            return .transcribed(note)
        }
        if await env.isWaiting(item.id) { offline = true; return .waiting }
        saveProblem = "Ebből a felvételből nem tudtam szöveget írni. Írd be inkább."
        return .failed
    }

    #if DEBUG
    /// Simulator review (`-previewOpen checkinDone`): every item answered, then saved.
    func previewSave() async {
        let preset = ["energy": 5, "mood": 6, "stress": 6, "body": 6, "mental": 4]
        for q in questions {
            if q.kind == .pain { if run.painNo() { break } else { continue } }
            run.setValue(preset[q.key] ?? 7)
            if run.next() { break }
        }
        await save(quickExit: false)
    }
    #endif

    // MARK: - Copy

    /// "Délutánra lejjebb mentél, mint jósoltam." — the new dot against Boop's prediction (nil without one).
    static func verdict(energy: Int, hour: Double, predicted: [Double], moment: CheckInMoment) -> String? {
        guard let p = EnergyCurveGeometry.predicted(predicted, at: hour) else { return nil }
        let diff = Double(energy) / 10 - p
        let when = ["Reggelre", "Délre", "Délutánra"][CheckInMoment.allCases.firstIndex(of: moment) ?? 2]
        if diff <= -0.1 { return "\(when) lejjebb mentél, mint jósoltam." }
        if diff >= 0.1 { return "\(when) feljebb jöttél, mint jósoltam." }
        return "Pont ott vagy, ahol jósoltam."
    }

    static func calmLine(_ moment: CheckInMoment) -> String {
        let what = ["reggeledet", "délelőttödet", "délutánodat"][CheckInMoment.allCases.firstIndex(of: moment) ?? 2]
        return "Megvan. Amint lesz net, megnézem a \(what), és szólok."
    }

    static func momentName(_ moment: CheckInMoment) -> String {
        ["Reggel", "Délben", "Délután"][CheckInMoment.allCases.firstIndex(of: moment) ?? 2]
    }

    private static func doneWord(_ moment: CheckInMoment) -> String {
        ["reggelit", "délit", "délutánit"][CheckInMoment.allCases.firstIndex(of: moment) ?? 2]
    }

    static func clock(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}
