import Foundation
import OSLog

/// What a queued write is; Task 7's sender maps each kind to its API operation.
public enum OutboxKind: String, Codable, CaseIterable, Sendable {
    case checkIn, checkInNote, goal, goalRemove, journal, voice, dayClose, chatQuestion
    /// A meal captured without the net (B4): the sender computes the draft, it never saves anything.
    case mealDraft
    /// The training writes (B5). **Never rename one of these raw values** — they are persisted in `queue.json`,
    /// so a rename would make every pending write of an older build unreadable.
    case workoutStart, workoutSet, workoutSetEdit, workoutSkipExercise, workoutFeedback, workoutNote, workoutFinish
    case sportSession
    /// A cash expense typed on the phone (Pénz L5): `POST /api/penz/transactions`, idempotent on the item id as
    /// `clientRef`. **Never rename** — persisted like the others.
    case penzExpense
    /// The quick log's own writes (`mezo-r36n9.154`): a weight on the scale, a night typed by hand. **Never rename.**
    case weightLog, sleepLog
    /// A past template day booked as planned (`mezo-r36n9.161`): `POST /api/train/workouts/as-planned`, idempotent on the
    /// item id as `clientRef`. **Never rename.**
    case workoutAsPlanned
    /// An Átrendezés proposal accepted without the net (B7 K3): `POST /api/capacity/proposals/{id}/accept`, idempotent
    /// on the payload's `clientRef`. **Never rename** — persisted like the others.
    case dayAdjustment
    /// A supplement daypart group taken (the room, the quick sheet, the alarm): `FoodClient.tickGroupIntakes` with the
    /// derived `supplementRef` as the key. **Never rename.**
    case supplementTick
    /// A Napló day marker (`mezo-r36n9.288.5`): the day's whole count of one kind, `PUT /api/day-markers/{day}/{kind}`.
    /// **Never rename.**
    case dayMarker
    /// An answer to an expert's opinion on Ma / Boop szakértői (`mezo-r36n9.362`): payload `{action, ref, value, day?}`,
    /// `POST /api/character/claim/{id}/feedback` for `claim`. **Never rename.**
    case szakertokAnswer
    /// A Szokások tick / untick (`mezo-r36n9.380`): payload `{key, day}`, `POST|DELETE /api/habit/{key}/check`.
    /// **Never rename.**
    case habitTick, habitUntick

    /// What a delivery of this kind moves on the pages (`DayChanges`). Without a `default` on purpose: a new kind of log
    /// does not compile until it says what it touches.
    public var dayKinds: Set<DayKind> {
        switch self {
        case .checkIn, .checkInNote: [.checkIn]
        case .goal, .goalRemove: [.goal]
        case .journal, .voice, .dayMarker: [.journal]
        case .dayClose: [.dayClose]
        // the chat fetches its own answer, and a computed draft is not a log yet (`DayChanges.waits`)
        case .chatQuestion, .mealDraft: []
        case .workoutStart: [.movement]
        case .workoutSet, .workoutSetEdit, .workoutSkipExercise, .workoutFeedback, .workoutNote: [.sets]
        case .workoutFinish, .workoutAsPlanned, .sportSession: [.movement]
        case .penzExpense: [.money]
        case .weightLog: [.weight]
        case .sleepLog: [.sleep]
        case .dayAdjustment: [.capacity, .plan]
        case .supplementTick: [.supplement]
        case .szakertokAnswer: [.texts]
        case .habitTick, .habitUntick: [.habit]
        }
    }
}

/// One pending write. `id` is the client ref the server keys idempotency on, so a resend never duplicates.
public struct OutboxItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var kind: OutboxKind
    /// The local day (`yyyy-MM-dd`) the write belongs to.
    public var date: String
    /// The phone's instant of capture — the record's moment on the server, not the send time.
    public var capturedAt: Date
    /// The encoded request body (the sender knows its shape per kind).
    public var payload: Data
    public var attempts: Int
    /// Not sent before this instant (backoff); nil = as soon as possible.
    public var nextAttempt: Date?
    /// Set when the item will not be sent without the owner's "Újra"; its values stay.
    public var failure: String?
    /// The failure is the attempt cap (the server kept answering "later"), not a refusal: the net coming back gives
    /// it a fresh start (`Outbox.networkReturned`). Absent in queues written before (decodes as nil = a refusal).
    public var exhausted: Bool?
    /// What this write belongs to, when several writes must reach the server **in order within one thing** but are
    /// independent of everything else — a workout and its sets (B5). The first item of the group carries its own
    /// id here. Absent on every kind that is ordered by date instead (decodes as nil in older queues).
    public var groupRef: UUID?

    public init(id: UUID = UUID(), kind: OutboxKind, date: String, capturedAt: Date, payload: Data,
                attempts: Int = 0, nextAttempt: Date? = nil, failure: String? = nil, exhausted: Bool? = nil,
                groupRef: UUID? = nil) {
        self.id = id; self.kind = kind; self.date = date; self.capturedAt = capturedAt; self.payload = payload
        self.attempts = attempts; self.nextAttempt = nextAttempt; self.failure = failure; self.exhausted = exhausted
        self.groupRef = groupRef
    }
}

/// The sender's verdict: `sent` (with the response body, if any), `offline` (no network — not an attempt: the drain
/// stops and everything waits for the next trigger), `retryLater` (5xx, most 409s, 429, a 401 — the same item goes again
/// after a backoff, counted against the attempt cap) or `failed` (a 4xx the server will never accept, or the 409 of
/// the focus cap; kept, never dropped).
public enum OutboxSendResult: Equatable, Sendable {
    case sent(Data?)
    case offline
    case retryLater
    case failed(String)
}

public protocol OutboxSender: Sendable {
    func send(_ item: OutboxItem) async -> OutboxSendResult
}

/// The offline-first write queue (spec §7.1): persisted in order as JSON in its directory (file protection until first
/// unlock, so a background flush on a locked phone can still write), survives relaunch, flushed in order.
///
/// - A `retryLater` waits 30 s × 2ⁿ⁻¹ (capped at 30 min); after `maxAttempts` the item is marked failed with its
///   values (`exhausted`), so it gets an "Újra" row instead of retrying forever — and the net coming back
///   (`networkReturned`) starts it afresh. An `offline` answer is never an attempt: a day without network burns nothing.
/// - An item waiting on backoff holds back only the later items that depend on its order: for the same date, the
///   check-in → note / journal → voice → day-close chain, the goal set/remove pair, and chat questions among
///   themselves. Everything else (other dates, other check-in slots, unrelated kinds) keeps flowing.
/// - A failed item steps aside and waits for `retry`. An item dated more than 7 days before today (device zone) is
///   marked failed without sending — the server would refuse it — with its values kept.
/// - An unreadable queue file is moved aside (`queue.corrupt-<ts>.json`), and an undecodable element is kept aside
///   (`queue.unreadable-<ts>.json`) — never overwritten.
public actor Outbox {
    public static let maxAgeDays = 7
    public static let maxAttempts = 8

    private let directory: URL
    private let file: URL
    private let sender: OutboxSender
    private let clock: @Sendable () -> Date
    private let calendar: Calendar
    private let onSent: (@Sendable (OutboxItem, Data?) async -> Void)?
    private var items: [OutboxItem]
    private var flushing = false
    private var flushAgain = false
    /// Flushes that met the running one and wait for it to end.
    private var flushWaiters: [UUID: CheckedContinuation<Void, Never>] = [:]
    /// Items a waiting flush wants tried again without backoff: what was out on the wire when it asked.
    private var retryNow: Set<UUID> = []
    private var flushRound = 0
    /// Set while a flush runs and inherited by all it awaits: a flush asked for from in there must not wait for itself.
    @TaskLocal private static var runningFlush: FlushMark?
    private struct FlushMark: Equatable { let outbox: ObjectIdentifier; let round: Int }
    private var mark: FlushMark { FlushMark(outbox: ObjectIdentifier(self), round: flushRound) }
    private var failureObserver: (@Sendable ([OutboxItem]) async -> Void)?
    private var heardFailures: [UUID]?
    private static let log = Logger(subsystem: "io.mrkuhne.boop", category: "outbox")

    /// `onSent` hears every delivered item (e.g. to clear the ledger's pending flag).
    public init(directory: URL, sender: OutboxSender, clock: @escaping @Sendable () -> Date = { Date() },
                calendar: Calendar = .current, onSent: (@Sendable (OutboxItem, Data?) async -> Void)? = nil) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.directory = directory
        file = directory.appendingPathComponent("queue.json")
        // Item dates are Gregorian on the wire, judged in the device's zone.
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = calendar.timeZone
        self.sender = sender; self.clock = clock; self.calendar = greg; self.onSent = onSent
        items = Self.load(file, in: directory, stamp: clock())
    }

    /// Application Support/boop-outbox.
    public static func defaultDirectory() -> URL {
        URL.applicationSupportDirectory.appendingPathComponent("boop-outbox", isDirectory: true)
    }

    /// Items still to be sent, in order.
    public var pending: [OutboxItem] { items.filter { $0.failure == nil } }
    /// Items waiting for the owner's "Újra".
    public var failed: [OutboxItem] { items.filter { $0.failure != nil } }

    /// True while an item with this id is still in the queue (pending or failed). Asked from `onSent`, it tells a
    /// listener that a newer version of the delivered item was enqueued meanwhile and is still on its way.
    public func isQueued(_ id: UUID) -> Bool { items.contains { $0.id == id } }

    /// The item whose request is out right now (nil between sends): a capture must not move it mid-send.
    public private(set) var inFlight: UUID?

    /// A flush is running: a new one would wait for it. For a caller that must not be held up by what is already going out.
    public var isFlushing: Bool { flushing }

    /// Every queued item (pending and failed), in order.
    public var queue: [OutboxItem] { items }

    /// The queued item with this id (pending or failed).
    public func queued(_ id: UUID) -> OutboxItem? { items.first { $0.id == id } }

    /// Appends the item; an item with the same id is replaced in place (its newer values go out, in its old position).
    /// Throws when the queue cannot be written to disk — the item is still queued for this run, but would not survive
    /// a relaunch, so the capture flow can say so.
    /// `rollbackOnFailure`: a capture that could not be written down is taken back out of memory too, so the caller's
    /// "could not keep it" is true (a meal capture must not live on in RAM and surface later).
    public func enqueue(_ item: OutboxItem, rollbackOnFailure: Bool = false) async throws {
        let before = items
        if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = item } else { items.append(item) }
        do { try persist() } catch {
            if rollbackOnFailure { items = before }
            await publishFailures(); throw error
        }
        await publishFailures()
    }

    /// Takes an item back out of the queue (a capture the phone could not keep as a whole is undone).
    public func remove(_ id: UUID) async {
        items.removeAll { $0.id == id }
        save()
        await publishFailures()
    }

    /// "Újra": the failed item gets a fresh start and the queue is flushed.
    public func retry(_ id: UUID) async {
        guard let i = items.firstIndex(where: { $0.id == id && $0.failure != nil }) else { return }
        items[i].failure = nil; items[i].exhausted = nil; items[i].attempts = 0; items[i].nextAttempt = nil
        save()
        await publishFailures()
        await flush()
    }

    /// The network is back: what ran out of tries while it was flaky starts afresh (a refusal keeps waiting for the
    /// owner's "Újra"), and everything queued goes out now.
    public func networkReturned() async {
        for i in items.indices where items[i].exhausted == true {
            items[i].failure = nil; items[i].exhausted = nil; items[i].attempts = 0; items[i].nextAttempt = nil
        }
        save()
        await publishFailures()
        await flush(ignoringBackoff: true)
    }

    /// `handler` hears the failed items now and whenever that list changes (the UI's "nem sikerült elküldeni" rows).
    public func observeFailures(_ handler: @escaping @Sendable ([OutboxItem]) async -> Void) async {
        failureObserver = handler
        heardFailures = nil
        await publishFailures()
    }

    private func publishFailures() async {
        guard let failureObserver else { return }
        let now = failed
        guard now.map(\.id) != heardFailures else { return }
        heardFailures = now.map(\.id)
        await failureObserver(now)
    }

    /// Sends what is due. `ignoringBackoff` (reconnect, foreground) makes every pending item due now. A flush asked
    /// for while one runs makes the running one go round again, and returns when that has finished — so whatever was
    /// queued before the call has had its try by then. Two exceptions return at once: a call made from inside the
    /// running flush (a sender or a delivery listener), and a caller that is cancelled.
    public func flush(ignoringBackoff: Bool = false) async {
        if ignoringBackoff {
            for i in items.indices where items[i].failure == nil { items[i].nextAttempt = nil }
            save()
        }
        if flushing {
            flushAgain = true
            if Self.runningFlush == mark { return }
            // The item out right now may come back "later" and start a backoff this caller asked to ignore.
            if ignoringBackoff, let inFlight { retryNow.insert(inFlight) }
            await waitForRunningFlush()
            return
        }
        flushing = true
        flushRound += 1
        defer { endFlush() }
        await Self.$runningFlush.withValue(mark) {
            repeat {
                flushAgain = false
                if !retryNow.isEmpty {
                    for i in items.indices where retryNow.contains(items[i].id) { items[i].nextAttempt = nil }
                    retryNow = []
                    save()
                }
                await drain()
            } while flushAgain
        }
    }

    private func waitForRunningFlush() async {
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { waiter in
                if Task.isCancelled { waiter.resume() } else { flushWaiters[id] = waiter }
            }
        } onCancel: {
            Task { await self.stopWaiting(id) }
        }
    }

    /// A cancelled caller leaves alone; the flush and the other waiters carry on.
    private func stopWaiting(_ id: UUID) { flushWaiters.removeValue(forKey: id)?.resume() }

    private func endFlush() {
        flushing = false
        let waiters = flushWaiters.values
        flushWaiters = [:]
        for waiter in waiters { waiter.resume() }
    }

    /// 30 s × 2^(attempts − 1), at most 30 min.
    static func backoff(attempts: Int) -> TimeInterval {
        min(30 * pow(2, Double(min(max(attempts - 1, 0), 10))), 30 * 60)
    }

    /// The order group an item belongs to on its date; a waiting item holds later items of its group.
    /// A check-in starts the chain but does not wait on it (another slot's check-in is independent).
    static func group(of item: OutboxItem) -> (key: String, waits: Bool) {
        switch item.kind {
        case .checkIn: ("chain|\(item.date)", false)
        case .checkInNote, .journal, .voice, .dayClose: ("chain|\(item.date)", true)
        case .goal, .goalRemove: ("goal|\(item.date)", true)
        case .chatQuestion: ("chat|\(item.date)", true)
        // Every captured meal stands alone: one waiting never holds another back.
        case .mealDraft: ("meal|\(item.id.uuidString)", false)
        // One workout is one chain: its sets, skips, feedback, notes and finish all address the instance the start
        // created, so they wait behind it — and behind each other, because a set edit after a set must not overtake
        // it. The start itself waits on nothing, and a second workout (another day, or a second one today) is a
        // group of its own, so one stuck session never holds another back. This is the first group keyed by
        // something other than the date.
        case .workoutStart: ("workout|\(item.groupRef?.uuidString ?? item.id.uuidString)", false)
        case .workoutSet, .workoutSetEdit, .workoutSkipExercise, .workoutFeedback, .workoutNote, .workoutFinish:
            ("workout|\(item.groupRef?.uuidString ?? item.id.uuidString)", true)
        // A logged sport session is its own write, with nothing before or after it.
        case .sportSession: ("sport|\(item.id.uuidString)", false)
        // Every cash expense stands alone: one refused amount never holds the next one back.
        case .penzExpense: ("penz|\(item.id.uuidString)", false)
        // A weight or a night stands alone too: a refused one never holds the next one back.
        case .weightLog: ("weight|\(item.id.uuidString)", false)
        case .sleepLog: ("sleep|\(item.id.uuidString)", false)
        // A booked workout stands alone: one refused booking never holds another back.
        case .workoutAsPlanned: ("workout|\(item.id.uuidString)", false)
        // Every accepted proposal stands alone (the server checks each against the week as it is then).
        case .dayAdjustment: ("kapacitas|\(item.id.uuidString)", false)
        // One group of one day is one chain; a second tick of it would be the same write anyway.
        case .supplementTick:
            if let p = RitmusPayload.decode(SupplementTickPayload.self, from: item.payload) {
                ("supplement|\(item.date)|\(p.daypart)", false)
            } else {
                ("supplement|\(item.id.uuidString)", false)
            }
        // One opinion's answers are one chain, in tap order (a second tap is the same write or a correction).
        case .szakertokAnswer:
            if let p = RitmusPayload.decode(SzakertokAnswerPayload.self, from: item.payload) {
                ("szakertok|\(p.ref)", true)
            } else {
                ("szakertok|\(item.id.uuidString)", false)
            }
        // One day's count of one kind is one chain, in tap order: each write carries the whole count, the last wins.
        case .dayMarker:
            if let p = RitmusPayload.decode(DayMarkerPayload.self, from: item.payload) {
                ("daymark|\(p.day)|\(p.kind.rawValue)", true)
            } else {
                ("daymark|\(item.id.uuidString)", false)
            }
        // One habit of one day is one chain, in tap order: a tick then an untick must reach the server in that order.
        case .habitTick, .habitUntick:
            if let p = RitmusPayload.decode(HabitTickPayload.self, from: item.payload) {
                ("habit|\(p.day)|\(p.key)", true)
            } else {
                ("habit|\(item.id.uuidString)", false)
            }
        }
    }

    private func drain() async {
        var held = Set<String>()
        var index = 0
        while index < items.count {
            let item = items[index]
            if item.failure != nil { index += 1; continue }
            let group = Self.group(of: item)
            if group.waits, held.contains(group.key) { index += 1; continue }
            let now = clock()
            if isTooOld(item.date, now: now) {
                items[index].failure = "Több mint \(Self.maxAgeDays) napos, a szerver már nem fogadja el."
                save(); await publishFailures(); index += 1; continue
            }
            if let next = item.nextAttempt, next > now { held.insert(group.key); index += 1; continue }

            inFlight = item.id
            let result = await sender.send(item)
            inFlight = nil
            // The queue may have changed while the request was out (an enqueue, a replacement).
            guard let i = items.firstIndex(where: { $0.id == item.id }) else { continue }
            switch result {
            case .sent(let body):
                // A newer version enqueued meanwhile stays and goes next.
                if items[i] == item { items.remove(at: i) }
                save()
                await onSent?(item, body)
                index = items.firstIndex(where: { $0.id == item.id }) ?? i
            case .offline:
                // No network: not the item's fault and not an attempt. Nothing else can go either — stop here; the
                // next trigger (the net coming back, the foreground, a capture) sends it all.
                return
            case .retryLater:
                // A newer version enqueued while this one was out was never tried: it starts fresh, due now.
                guard items[i] == item else { index = i + 1; continue }
                items[i].attempts += 1
                if items[i].attempts >= Self.maxAttempts {
                    items[i].failure = "\(Self.maxAttempts) próbálkozás után sem sikerült elküldeni."
                    items[i].exhausted = true
                } else {
                    items[i].nextAttempt = clock().addingTimeInterval(Self.backoff(attempts: items[i].attempts))
                    held.insert(group.key)
                }
                save()
                await publishFailures()
                index = i + 1
            case .failed(let reason):
                // A newer version enqueued meanwhile was not the one refused: it gets its own try.
                guard items[i] == item else { index = i + 1; continue }
                items[i].failure = reason
                save()
                await publishFailures()
                index = i + 1
            }
        }
    }

    private func isTooOld(_ date: String, now: Date) -> Bool {
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let age = calendar.dateComponents([.day], from: calendar.startOfDay(for: day),
                                                to: calendar.startOfDay(for: now)).day
        else { return false }
        return age > Self.maxAgeDays
    }

    private func persist() throws {
        do {
            try RitmusFiles.write(try JSONEncoder().encode(items), to: file)
        } catch {
            Self.log.error("outbox write failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    /// Persist where nobody can react (flush, retry): the failure is logged and the queue stays in memory.
    private func save() { try? persist() }

    /// Reads the queue element by element: an undecodable element is set aside, an unreadable file moved aside.
    private static func load(_ file: URL, in directory: URL, stamp: Date) -> [OutboxItem] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        guard let elements = try? JSONSerialization.jsonObject(with: data) as? [Any] else {
            log.error("outbox queue unreadable, moved aside")
            RitmusFiles.moveAside(file, as: "queue.corrupt", stamp: stamp)
            return []
        }
        let decoder = JSONDecoder()
        var items: [OutboxItem] = []
        var unreadable: [Any] = []
        for element in elements {
            if let raw = try? JSONSerialization.data(withJSONObject: element),
               let item = try? decoder.decode(OutboxItem.self, from: raw) {
                items.append(item)
            } else {
                unreadable.append(element)
            }
        }
        if !unreadable.isEmpty, let raw = try? JSONSerialization.data(withJSONObject: unreadable) {
            log.error("outbox: \(unreadable.count) unreadable item(s) set aside")
            try? RitmusFiles.write(raw, to: directory.appendingPathComponent(RitmusFiles.asideName("queue.unreadable", stamp: stamp)))
        }
        return items
    }
}

/// File helpers shared by the outbox and the ledger store.
enum RitmusFiles {
    /// Atomic, readable after the first unlock (background flushes on a locked phone).
    static func write(_ data: Data, to url: URL) throws {
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }

    static func asideName(_ base: String, stamp: Date) -> String {
        "\(base)-\(Int(stamp.timeIntervalSince1970))-\(UUID().uuidString.prefix(8)).json"
    }

    /// Keeps an unreadable file's bytes under a new name instead of letting the next write overwrite them.
    static func moveAside(_ url: URL, as base: String, stamp: Date) {
        let target = url.deletingLastPathComponent().appendingPathComponent(asideName(base, stamp: stamp))
        try? FileManager.default.moveItem(at: url, to: target)
    }
}
