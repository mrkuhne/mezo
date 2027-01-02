import Foundation
import Observation
import OSLog

/// The chat of "Az egy AI" slice 1 (mezo-r36n9.18): the day's conversation by default, separate threads he starts,
/// the answer streaming in word by word with what Boop looked up, remembered and knows about him, suggested next
/// questions and his reaction. Online a question streams; without the net it waits in the outbox (`chatQuestion`) and
/// the delivered answer is read back with the same disclosures. The last open conversation and the list are cached
/// on the phone and shown at once, refreshed behind.
@MainActor @Observable
public final class ChatStore2 {
    /// The open conversation; nil before the day's first question (or a new thread's), when it does not exist yet.
    public private(set) var thread: ChatThread?
    /// A new thread is open and waits for its first question (it is created with that question as its title).
    public private(set) var draftingThread = false
    public private(set) var messages: [ChatMessage] = []
    public private(set) var threads: [ChatThread] = []
    /// The look-ups of the answer arriving now, in order („Utánanéz: Alvás, Naptár…”).
    public private(set) var lookingUp: [String] = []
    /// An answer is on its way (from the question until `done`).
    public private(set) var answering = false
    public private(set) var readyQuestions: [String] = []
    public private(set) var preferences = ChatPreferences()
    /// What each answered question taught Boop, by answer id.
    public private(set) var turnMemory: [String: TurnMemory] = [:]
    /// Why his last tap on such a note did not go through, by answer id (mezo-r36n9.485.26): the note came back.
    public private(set) var turnMemoryProblems: [String: TurnMemoryProblem] = [:]
    /// The action cards a tap is on its way for, and what went wrong with the last one, by card id (mezo-r36n9.407).
    public private(set) var busyActions: Set<String> = []
    /// mezo-r36n9.458: a refused „Mélyebben” waiting for the unlock sheet; the page clears it when the sheet closes.
    public var creditDenial: CreditDenial?
    /// The answer whose „Mélyebben” is on its way (the button shows progress, a second tap does nothing).
    public private(set) var deepening: String?
    public private(set) var actionProblems: [String: ChatActionProblem] = [:]
    /// The cards of one answer that wrote or took back something, together: whoever shows those days re-reads once.
    @ObservationIgnored public var onActionsWritten: (([ChatAction]) -> Void)?
    /// An answer ended, whatever became of it.
    @ObservationIgnored public var onAnswered: (() -> Void)?
    public var mode: ChatMode = .adaptive
    /// A question waits on the phone for the net.
    public var hasQueued: Bool { messages.contains { $0.state == .queued } }

    @ObservationIgnored private let api: ChatAPI
    @ObservationIgnored private let stream: ChatStreamClient?
    @ObservationIgnored private let outbox: Outbox?
    @ObservationIgnored private let cacheFile: URL?
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let sleep: @Sendable (Double) async -> Void
    @ObservationIgnored private var busy = false
    /// The outbox delivered a question while an answer was arriving: re-read the conversation once it has.
    @ObservationIgnored private var reloadAfterAnswer = false
    @ObservationIgnored private let log = Logger(subsystem: "io.mrkuhne.boop", category: "chat")
    /// The bytes of chat photos (mezo-r36n9.313) — the bubbles read them from here.
    @ObservationIgnored public let photos: ChatPhotoCache
    /// Prepared photos of a question not uploaded yet, by question id (dropped once they are on the server).
    @ObservationIgnored private var pendingPhotos: [String: [Data]] = [:]
    /// The bytes of chat files (mezo-r36n9.314) — opened in the preview; kept like photos.
    @ObservationIgnored public let files: ChatPhotoCache
    /// A picked file of a question not uploaded yet, by question id.
    @ObservationIgnored private var pendingFiles: [String: ChatPickedFile] = [:]

    /// mezo-r36n9.347: the chat-files folder is trimmed to this at start (oldest first).
    static let filesCacheBytes = 100 << 20

    /// Draft thread (a new thread before its first delivery) each queued question was typed into, by outbox item id.
    @ObservationIgnored private var draftOf: [UUID: UUID] = [:]
    @ObservationIgnored private var currentDraft = UUID()

    public init(api: ChatAPI, stream: ChatStreamClient?, outbox: Outbox?, directory: URL?,
                clock: @escaping @Sendable () -> Date = { Date() }, calendar: Calendar = .current,
                sleep: @escaping @Sendable (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) }) {
        self.api = api; self.stream = stream; self.outbox = outbox; self.clock = clock; self.sleep = sleep
        let fetch = api.photo
        self.photos = ChatPhotoCache(directory: directory, fetch: { try await fetch($0) })
        let fetchFile = api.file
        self.files = ChatPhotoCache(directory: directory, folder: "chat-files", maxBytes: Self.filesCacheBytes, fetch: { try await fetchFile($0) })
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = calendar.timeZone
        self.calendar = greg
        cacheFile = directory?.appendingPathComponent("chat-cache.json")
        loadCache()
    }

    // MARK: - Opening

    /// Opens today's own conversation (or the empty start of it), then refreshes the list and the ready questions.
    public func openDaily() async {
        guard !busy else { return }   // never under an answer that is arriving
        await refreshThreads()   // keeps the cached list when the fetch fails, so today's daily is still found
        let today = Self.title(of: clock(), calendar)
        if let daily = threads.first(where: { $0.daily && $0.title == today }) {
            await open(daily.id)
        } else {
            thread = nil; draftingThread = false; messages = []
            await addWaiting(threadId: nil)
            saveCache()
        }
        await refreshAround()
    }

    /// Refreshes the open conversation (pull to refresh, returning to the tab).
    public func refresh() async {
        if let thread { await open(thread.id) } else { await openDaily() }
    }

    /// mezo-r36n9.315: the message a search hit opened the conversation at; the list scrolls to it and highlights it.
    public var focusMessageId: String?

    /// mezo-r36n9.315: words + meaning over every conversation.
    public nonisolated func search(_ query: String) async throws -> ChatSearchResult { try await api.search(query) }

    /// Opens a conversation at one message (a search hit). `focus == nil` opens it at the end.
    public func open(_ id: String, focus: String?) async {
        focusMessageId = nil
        pendingFocus = focus
        await open(id)
        pendingFocus = nil
        focusMessageId = focus.flatMap { f in messages.contains { $0.id == f } ? f : nil }
    }

    /// While a search hit's conversation loads: the list must not jump to its end first.
    public private(set) var pendingFocus: String?

    /// Whether the list may follow the conversation's end right now.
    public var followsEnd: Bool { pendingFocus == nil && focusMessageId == nil }

    public func open(_ id: String) async {
        guard !busy else { return }
        if thread?.id != id {
            thread = threads.first { $0.id == id } ?? ChatThread(id: id, title: "", daily: false, web: false, lastAt: clock())
            messages = []
        }
        draftingThread = false
        do {
            var loaded = try await api.messages(id)
            let answers = loaded.filter { !$0.mine }.map(\.id)
            if let reactions = try? await api.reactions(answers) {
                for i in loaded.indices { loaded[i].reaction = reactions[loaded[i].id] }
            }
            messages = loaded + messages.filter { $0.state == .queued || $0.state == .failed }
                .filter { m in !loaded.contains { $0.id == m.id } }
            await addWaiting(threadId: id)
            saveCache()
            // mezo-r36n9.371: an answer reopened while its check still runs keeps being asked for
            if let last = loaded.last(where: { !$0.mine }), last.attributionPending {
                let answerId = last.id
                Task { await self.pollFollowUps(threadId: id, answerId: answerId) }
            }
            // what the newest answer taught Boop, read once (a fresh answer polls in `append`)
            if let last = loaded.last(where: { !$0.mine }), let q = last.turnUserMessageId, turnMemory[last.id] == nil,
               let memory = try? await api.turnMemory(id, q), !memory.isEmpty {
                turnMemory[last.id] = memory
            }
        } catch {
            log.info("chat messages not fetched: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// A new, separate conversation: empty until its first question, which becomes its title.
    public func newThread() {
        guard !busy else { return }   // the arriving answer belongs to the open conversation
        thread = nil; draftingThread = true; messages = []; lookingUp = []
        currentDraft = UUID()
    }

    private func refreshThreads() async {
        if let list = try? await api.threads() {
            threads = Self.ordered(list)
            if let t = thread, let fresh = threads.first(where: { $0.id == t.id }) { thread = fresh }
        }
    }

    private func refreshAround() async {
        if let q = try? await api.readyQuestions() { readyQuestions = q }
        if let p = try? await api.preferences() { preferences = p }
    }

    /// The list: today's and earlier days' own conversations, then his threads, then the web era — newest first in each.
    static func ordered(_ list: [ChatThread]) -> [ChatThread] {
        func rank(_ t: ChatThread) -> Int { t.web ? 2 : (t.daily ? 0 : 1) }
        return list.sorted { rank($0) != rank($1) ? rank($0) < rank($1) : $0.lastAt > $1.lastAt }
    }

    // MARK: - Asking

    /// Asks Boop. False when not taken (empty, an answer is still arriving, or photos without the net — a photo
    /// question never waits in the outbox) — the composer keeps the text and the photos.
    /// `photos` are prepared JPEGs (`ChatPhotoPrep`), at most four; with photos the text may be empty.
    @discardableResult
    public func ask(_ raw: String, photos prepared: [Data] = [], file: ChatPickedFile? = nil, online: Bool) async -> Bool {
        let shots = Array(prepared.prefix(ChatPhotoPrep.maxPerQuestion))
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty, file != nil { text = Self.fileOnlyQuestion }
        if text.isEmpty, !shots.isEmpty { text = Self.photoOnlyQuestion }
        // a question with photos or a file never waits in the outbox
        guard !text.isEmpty, !busy, (shots.isEmpty && file == nil) || online else { return false }
        busy = true
        let id = "local-\(UUID().uuidString)"
        let keys = shots.map { data -> String in
            let key = "local-photo-\(UUID().uuidString)"
            photos.put(data, for: key)
            return key
        }
        if !shots.isEmpty { pendingPhotos[id] = shots }
        var ref: ChatFileRef?
        if let file {
            let key = "local-file-\(UUID().uuidString)"
            files.put(file.data, for: key)
            pendingFiles[id] = file
            ref = ChatFileRef(id: key, name: file.name, pages: nil)
        }
        let mine = ChatMessage(id: id, mine: true, text: text, state: online ? .shown : .queued, photoIds: keys, file: ref)
        messages.append(mine)
        await deliver(mine, online: online)
        await settle()
        return true
    }

    /// Ends an answer; a delivery that arrived meanwhile is read back now.
    private func settle() async {
        busy = false
        onAnswered?()
        if reloadAfterAnswer {
            reloadAfterAnswer = false
            await refreshThreads()
            if let thread { await open(thread.id) }
        }
    }

    /// *Újra* on a question that did not go out, or on an answer that broke off.
    public func retry(_ id: String, online: Bool) async {
        guard !busy, let i = messages.firstIndex(where: { $0.id == id && $0.state == .failed }) else { return }
        // a question that failed in the outbox is retried there — sending it here too would ask it twice
        if let outbox, id.hasPrefix("local-"), let uuid = UUID(uuidString: String(id.dropFirst("local-".count))),
           await outbox.isQueued(uuid) {
            messages[i].state = .queued
            await outbox.retry(uuid)
            return
        }
        busy = true
        await retryLocked(at: i, online: online)
        await settle()   // a delivery that arrived during the retried answer is read back (mezo-r36n9.316 d)
    }

    /// „Elvetem” on a question that did not go out: it leaves the conversation, the outbox and the phone, and what was
    /// already uploaded for it is deleted on the server (best effort — a failure changes nothing here).
    public func drop(_ id: String) async {
        guard let i = messages.firstIndex(where: { $0.id == id && $0.mine && $0.state == .failed }) else { return }
        let question = messages[i]
        messages.remove(at: i)
        pendingPhotos[id] = nil
        pendingFiles[id] = nil
        if id.hasPrefix("local-"), let uuid = UUID(uuidString: String(id.dropFirst("local-".count))) {
            draftOf[uuid] = nil
            if let outbox { await outbox.remove(uuid) }
        }
        for photo in question.photos {
            photos.remove(photo)
            if !photo.hasPrefix("local-") { try? await api.deleteUpload(photo, false) }
        }
        if let file = question.file {
            files.remove(file.id)
            if !file.id.hasPrefix("local-") { try? await api.deleteUpload(file.id, true) }
        }
        saveCache()
    }

    private func retryLocked(at i: Int, online: Bool) async {
        var question = messages[i]
        if !question.mine {
            // a broken answer: re-read the conversation first — the answer may have been stored after all
            messages.remove(at: i)
            guard let q = messages[..<i].last(where: \.mine) else { return }
            question = q
            if let t = thread, let stored = try? await api.messages(t.id), let last = stored.last, !last.mine,
               stored.contains(where: { $0.mine && $0.text == q.text }) {
                messages = stored
                saveCache()
                return
            }
        }
        if let j = messages.firstIndex(where: { $0.id == question.id }) { messages[j].state = online ? .shown : .queued }
        await deliver(question, online: online)
    }

    private func deliver(_ question: ChatMessage, online: Bool, reuploaded: Bool = false) async {
        let withPhotos = !question.photos.isEmpty || question.file != nil
        guard online else {
            if withPhotos { mark(question.id, .failed) } else { await enqueue(question) }
            return
        }
        answering = true
        lookingUp = []
        defer { answering = false; lookingUp = [] }
        guard let threadId = await ensureThread(firstQuestion: question.text) else {
            mark(question.id, .failed); return
        }
        guard let photoIds = await uploadPhotos(of: question.id, to: threadId) else {
            mark(question.id, .failed); saveCache(); return
        }
        guard let fileId = await uploadFile(of: question.id, to: threadId) else {
            mark(question.id, .failed); saveCache(); return
        }
        let sentFile = fileId.isEmpty ? nil : fileId
        guard let stream else {
            do {
                let answer = if let sendWith = api.sendWith, !photoIds.isEmpty || sentFile != nil {
                    try await sendWith(threadId, question.text, mode, photoIds, sentFile)
                } else {
                    try await api.send(threadId, question.text, mode)
                }
                append(answer: answer, for: question.id)
            } catch {
                if case PlanFetchError.rejected = error, withPhotos, !reuploaded,
                   await reupload(question.id, to: threadId) {
                    await deliver(question, online: online, reuploaded: true); return
                }
                if case PlanFetchError.offline = error { await enqueue(question) } else { mark(question.id, .failed) }
            }
            return
        }
        let answerId = "local-answer-\(UUID().uuidString)"
        var started = false
        var heard = false   // any frame arrived: the server has the question, so never queue it again
        do {
            for try await event in stream.stream(conversationId: threadId, text: question.text, mode: mode, photoIds: photoIds, fileId: sentFile) {
                heard = true
                switch event {
                case .phase: break
                case .tool(let name):
                    if !lookingUp.contains(name) { lookingUp.append(name) }
                case .delta(let piece):
                    if !started {
                        started = true
                        messages.append(ChatMessage(id: answerId, mine: false, text: "", state: .streaming))
                    }
                    if let i = messages.firstIndex(where: { $0.id == answerId }) { messages[i].text += piece }
                case .done(let message):
                    messages.removeAll { $0.id == answerId }
                    append(answer: message, for: question.id)
                    return
                case .failed(let code):
                    finishBroken(answerId: answerId, started: started, question: question.id)
                    if !started, let text = ChatFailure.note(status: nil, code: code) {
                        note(question.id, text)
                        saveCache()
                    }
                    return
                }
            }
        } catch ChatStreamError.offline where !started && !heard && !withPhotos {
            await enqueue(question)
            return
        } catch ChatStreamError.http(429) where !started {
            // mezo-r36n9.458: the AI cost fuse — said honestly, not as a generic failure
            mark(question.id, .failed)
            note(question.id, ChatFailure.note(status: 429, code: nil))
            saveCache()
            return
        } catch ChatStreamError.http(402) where !started {
            // mezo-r36n9.458: Free's question needs credit it does not have — the unlock sheet says so
            mark(question.id, .failed)
            // mezo-r36n9.476: the stream says only 402 — judge it on the refreshed overview, not a stale tier
            await CreditPay.refresh()
            if let denial = CreditPay.refusal() {
                note(question.id, "Ehhez a kérdéshez most kevés a kredited.")
                creditDenial = denial
            } else {
                note(question.id, "Frissült a kereted. Kérdezd újra.")
            }
            saveCache()
            return
        } catch ChatStreamError.http(400) where !started && !heard && withPhotos && !reuploaded {
            // the uploads belong to another conversation (the thread changed since): upload them into this one, once
            if await reupload(question.id, to: threadId) {
                await deliver(question, online: online, reuploaded: true)
                return
            }
        } catch {
            log.info("chat stream broke: \(String(describing: error), privacy: .public)")
        }
        finishBroken(answerId: answerId, started: started, question: question.id)
    }

    /// mezo-r36n9.458 „Mélyebben”: one credit re-answers a quick answer on the smart model, in the same place. A refusal
    /// (not enough credit) leaves the quick answer and raises the unlock sheet through `creditDenial`.
    public func deepen(messageId: String) async {
        guard deepening == nil, let thread, messages.contains(where: { $0.id == messageId }) else { return }
        deepening = messageId
        defer { deepening = nil }
        do {
            let deep = try await api.deepen(thread.id, messageId)
            if let i = messages.firstIndex(where: { $0.id == messageId }) { messages[i] = deep }
            saveCache()
        } catch let denial as CreditDenial {
            creditDenial = denial
        } catch {
            log.info("chat deepen failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// mezo-r36n9.458: the reason a failed question shows instead of the retry line.
    private func note(_ id: String, _ text: String?) {
        if let i = messages.firstIndex(where: { $0.id == id }) { messages[i].failureNote = text }
    }

    /// The arrived text stays and offers *Újra*; with nothing arrived the question itself offers it.
    private func finishBroken(answerId: String, started: Bool, question: String) {
        if started, let i = messages.firstIndex(where: { $0.id == answerId }) {
            messages[i].state = .failed
        } else {
            mark(question, .failed)
        }
        saveCache()
    }

    private func append(answer: ChatMessage, for questionId: String) {
        var answer = answer
        answer.state = .shown
        if let real = answer.turnUserMessageId, let i = messages.firstIndex(where: { $0.id == questionId }) {
            let q = messages[i]
            messages[i] = ChatMessage(id: real, mine: true, text: q.text, photoIds: q.photos, file: q.file)
        } else {
            mark(questionId, .shown)
        }
        messages.append(answer)
        if !answer.actions.isEmpty { Task { await self.refreshActions() } }   // a corrected card replaced an earlier one
        if let t = thread, let i = threads.firstIndex(where: { $0.id == t.id }) { threads[i].lastAt = clock() }
        saveCache()
        if let t = thread, let q = answer.turnUserMessageId {
            let answerId = answer.id
            Task { await self.pollTurnMemory(threadId: t.id, userMessageId: q, answerId: answerId) }
        }
        // the follow-ups (when asked for) and the experts' views (mezo-r36n9.321) are both written after the answer
        // mezo-r36n9.371: and so is the check of what the answer built on
        if let t = thread, mode != .fast, answer.followUps.isEmpty || answer.council.isEmpty || answer.attributionPending {
            let answerId = answer.id
            Task { await self.pollFollowUps(threadId: t.id, answerId: answerId) }
        }
    }

    /// The suggested next questions (mezo-r36n9.318) and the experts' views the answer used (mezo-r36n9.321) are
    /// written in the background after the answer: read the conversation back a few times and bring over whatever has
    /// arrived; stop early once both are there (either may legitimately never come). mezo-r36n9.371: the check of
    /// what the answer built on arrives the same way — keep asking while it is pending.
    func pollFollowUps(threadId: String, answerId: String) async {
        let wantsFollowUps = preferences.followUps
        for delay in [3.0, 4.0, 6.0, 8.0] {
            await sleep(delay)
            guard thread?.id == threadId, messages.contains(where: { $0.id == answerId }) else { return }
            guard let loaded = try? await api.messages(threadId),
                  let fresh = loaded.first(where: { $0.id == answerId }),
                  let i = messages.firstIndex(where: { $0.id == answerId }) else { continue }
            var changed = false
            if !fresh.followUps.isEmpty, messages[i].followUps != fresh.followUps {
                messages[i].followUps = fresh.followUps
                changed = true
            }
            if !fresh.council.isEmpty, messages[i].council != fresh.council {
                messages[i].councilLines = fresh.council
                changed = true
            }
            if fresh.attribution != messages[i].attribution, fresh.attribution != nil {
                // the used flags and the used facts land together with the status; „Nem ide illik” stays local
                let hidden = Set(messages[i].memories.filter(\.hidden).map(\.id))
                messages[i].memories = fresh.memories.map { m in var m = m; m.hidden = hidden.contains(m.id); return m }
                messages[i].facts = fresh.facts
                messages[i].factTopics = fresh.factTopics
                messages[i].attribution = fresh.attribution
                changed = true
            }
            if changed { saveCache() }
            let settled = !messages[i].attributionPending
            if settled && (!wantsFollowUps || !messages[i].followUps.isEmpty) && !messages[i].council.isEmpty { return }
        }
        // a check that never settled (the server lost it) reads as failed here too, so the offered memories show
        if thread?.id == threadId, let i = messages.firstIndex(where: { $0.id == answerId }), messages[i].attributionPending {
            messages[i].attribution = "failed"
            saveCache()
        }
    }

    /// The open conversation's id, creating the day's own one (or the new thread, titled by its first question).
    /// The question's photos on the server: uploads what is still on the phone (keeping the bytes in the cache under
    /// the new ids) and returns the ids; nil when an upload failed — *Újra* uploads them again.
    private func uploadPhotos(of questionId: String, to threadId: String) async -> [String]? {
        guard let i = messages.firstIndex(where: { $0.id == questionId }) else { return [] }
        let local = messages[i].photos.filter { $0.hasPrefix("local-") }
        // after a relaunch the prepared bytes are gone from memory: read them back from the photo cache, and never
        // send a photo question without its photos
        let pending: [Data]
        if let kept = pendingPhotos[questionId] {
            pending = kept
        } else if local.isEmpty {
            return messages[i].photos
        } else {
            let restored = local.compactMap { photos.cached($0) }
            guard restored.count == local.count else { return nil }
            pending = restored
        }
        var ids: [String] = []
        do {
            for data in pending {
                let id = try await api.uploadPhoto(threadId, data)
                photos.put(data, for: id)
                ids.append(id)
            }
        } catch {
            log.info("chat photo upload failed: \(String(describing: error), privacy: .public)")
            return nil
        }
        pendingPhotos[questionId] = nil
        local.forEach { photos.remove($0) }
        if let j = messages.firstIndex(where: { $0.id == questionId }) { messages[j].photoIds = ids }
        return ids
    }

    /// mezo-r36n9.347: a question whose uploads sit in another conversation (HTTP 400): uploads its photos and file again
    /// from the phone's cache into `threadId` and points the question at the new ids. False when a byte is missing or
    /// an upload failed. The old uploads are deleted best-effort.
    private func reupload(_ questionId: String, to threadId: String) async -> Bool {
        guard let i = messages.firstIndex(where: { $0.id == questionId }) else { return false }
        let old = messages[i]
        var newPhotos: [String] = []
        var newFile: ChatFileRef?
        do {
            for id in old.photos {
                guard let data = photos.cached(id) else { return false }
                let made = try await api.uploadPhoto(threadId, data)
                photos.put(data, for: made)
                newPhotos.append(made)
            }
            if let ref = old.file {
                guard let data = files.cached(ref.id), let picked = try? ChatPickedFile(name: ref.name, data: data) else { return false }
                let made = try await api.uploadFile(threadId, picked)
                files.put(data, for: made.id)
                newFile = made
            }
        } catch {
            log.info("chat re-upload failed: \(String(describing: error), privacy: .public)")
            return false
        }
        guard let j = messages.firstIndex(where: { $0.id == questionId }) else { return false }
        messages[j].photoIds = newPhotos
        if let newFile { messages[j].file = newFile }
        for id in old.photos where !id.hasPrefix("local-") { photos.remove(id); try? await api.deleteUpload(id, false) }
        if let ref = old.file, !ref.id.hasPrefix("local-") { files.remove(ref.id); try? await api.deleteUpload(ref.id, true) }
        saveCache()
        return true
    }

    /// What a photo sent without words asks.
    public static let photoOnlyQuestion = "Mit látsz a képen?"
    /// What a file sent without words asks.
    public static let fileOnlyQuestion = "Mit gondolsz erről a fájlról?"

    /// The question's file on the server: uploads it if it is still only on the phone. "" when the question has
    /// none, nil when the upload failed (*Újra* uploads it again; after a relaunch the bytes come from the cache).
    private func uploadFile(of questionId: String, to threadId: String) async -> String? {
        guard let i = messages.firstIndex(where: { $0.id == questionId }), let ref = messages[i].file else { return "" }
        guard ref.id.hasPrefix("local-") else { return ref.id }
        let picked: ChatPickedFile
        if let kept = pendingFiles[questionId] {
            picked = kept
        } else if let data = files.cached(ref.id), let restored = try? ChatPickedFile(name: ref.name, data: data) {
            picked = restored
        } else {
            return nil
        }
        do {
            let made = try await api.uploadFile(threadId, picked)
            files.put(picked.data, for: made.id)
            pendingFiles[questionId] = nil
            files.remove(ref.id)
            if let j = messages.firstIndex(where: { $0.id == questionId }) { messages[j].file = made }
            return made.id
        } catch {
            log.info("chat file upload failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private func ensureThread(firstQuestion: String) async -> String? {
        if let thread { return thread.id }
        do {
            let made = try await api.create(draftingThread ? ChatMapping.threadTitle(firstQuestion) : nil)
            thread = made
            draftingThread = false
            threads = Self.ordered([made] + threads.filter { $0.id != made.id })
            return made.id
        } catch {
            return nil
        }
    }

    private func enqueue(_ question: ChatMessage) async {
        mark(question.id, .queued)
        guard let outbox else { mark(question.id, .failed); return }
        let title = thread == nil && draftingThread ? ChatMapping.threadTitle(question.text) : nil
        let payload = ChatQuestionPayload(conversationId: thread.flatMap { UUID(uuidString: $0.id) }, text: question.text,
                                          title: title, mode: mode.rawValue)
        let id = UUID(uuidString: String(question.id.dropFirst("local-".count))) ?? UUID()
        let item = OutboxItem(id: id, kind: .chatQuestion, date: Self.dayString(clock(), calendar), capturedAt: clock(),
                              payload: RitmusPayload.encode(payload), attempts: 0)
        if thread == nil && draftingThread { draftOf[id] = currentDraft }
        do { try await outbox.enqueue(item) } catch { mark(question.id, .failed) }
        saveCache()
    }

    /// The outbox delivered a question: read its conversation back (the answer with its disclosures) when it is open,
    /// or when it was the start of the day's conversation / a new thread.
    public func delivered(_ item: OutboxItem, body: Data?) async {
        guard item.kind == .chatQuestion else { return }
        let reply = body.flatMap { RitmusPayload.decode(ChatReply.self, from: $0) }
        let target = reply?.conversationId.uuidString.lowercased()
        await adoptDraft(of: item, into: reply?.conversationId)
        guard !busy else { reloadAfterAnswer = true; return }
        await refreshThreads()
        if let target, thread == nil || thread?.id.lowercased() == target {
            messages.removeAll { $0.id == "local-\(item.id.uuidString)" }
            await open(target)
        }
    }

    /// mezo-r36n9.316: a new thread's first question created its conversation; the other questions typed into the same
    /// draft while offline still wait with no conversation and a title — they would each create a thread of their
    /// own. Rewrite them to join the one just made.
    private func adoptDraft(of item: OutboxItem, into conversation: UUID?) async {
        guard let draft = draftOf.removeValue(forKey: item.id), let conversation, let outbox else { return }
        let siblings = draftOf.filter { $0.value == draft }.map(\.key)
        for id in siblings {
            draftOf[id] = nil
            guard var queued = await outbox.queued(id), queued.kind == .chatQuestion,
                  var p = RitmusPayload.decode(ChatQuestionPayload.self, from: queued.payload), p.conversationId == nil else { continue }
            p.conversationId = conversation
            p.title = nil
            queued.payload = RitmusPayload.encode(p)
            try? await outbox.enqueue(queued)
        }
    }

    /// Questions still waiting in the outbox for this conversation (nil = the day's not yet created one).
    private func addWaiting(threadId: String?) async {
        guard let outbox else { return }
        let failed = Set(await outbox.failed.map(\.id))
        for item in (await outbox.pending + outbox.failed) where item.kind == .chatQuestion {
            guard let p = RitmusPayload.decode(ChatQuestionPayload.self, from: item.payload),
                  p.conversationId?.uuidString.lowercased() == threadId?.lowercased() else { continue }
            let id = "local-\(item.id.uuidString)"
            guard !messages.contains(where: { $0.id == id }) else { continue }
            messages.append(ChatMessage(id: id, mine: true, text: p.text, state: failed.contains(item.id) ? .failed : .queued))
        }
    }

    // MARK: - Reactions, memories, learning

    // MARK: Action cards (mezo-r36n9.407)

    /// The tap: writes the cards one after the other and shows them together once all are through, so a card of several
    /// things never falls apart half-way. `edited` holds only the cards he changed. A repeated tap is harmless: the
    /// server writes a card once.
    public func confirm(_ cards: [ChatAction], edited: [String: ChatActionPayload] = [:], online: Bool) async {
        let confirm = api.confirmAction
        await run(cards, online: online, writes: .done) { try await confirm($0.id, edited[$0.id]) }
    }

    /// *Visszavonom*. A refusal (changed elsewhere since, too late) keeps the card as it is and says why.
    public func undo(_ card: ChatAction, online: Bool) async {
        let undo = api.undoAction
        await run([card], online: online, writes: .undone) { try await undo($0.id) }
    }

    /// *Mégse*: put away at once; the server is told quietly (a card it missed only comes back as untapped).
    public func dismiss(_ cards: [ChatAction]) async {
        for c in cards {
            actionProblems[c.id] = nil
            var put = c
            put.rawStatus = ChatAction.Status.dismissed.rawValue
            replace(put)
        }
        saveCache()
        for c in cards { _ = try? await api.dismissAction(c.id) }
    }

    /// *Mégis* on a put-away card: it opens again (the server takes the tap on it as it is).
    public func reopen(_ card: ChatAction) {
        var open = card
        open.rawStatus = ChatAction.Status.pending.rawValue
        replace(open)
        saveCache()
    }

    private func run(_ cards: [ChatAction], online: Bool, writes: ChatAction.Status,
                     _ call: @Sendable (ChatAction) async throws -> ChatAction) async {
        let ids = cards.map(\.id)
        guard !cards.isEmpty, busyActions.isDisjoint(with: ids) else { return }
        guard online else { for id in ids { actionProblems[id] = .offline }; return }
        for id in ids { actionProblems[id] = nil }
        busyActions.formUnion(ids)
        var answers: [ChatAction] = []
        for card in cards {
            do {
                answers.append(try await call(card))
            } catch {
                actionProblems[card.id] = .of(error)
            }
        }
        for card in answers { replace(card) }
        busyActions.subtract(ids)
        saveCache()
        let written = answers.filter { $0.rawStatus == writes.rawValue }
        if !written.isEmpty { onActionsWritten?(written) }
    }

    /// A card's state as the store holds it now (after a tap: what the server answered).
    public func status(of id: String) -> ChatAction.Status? {
        for m in messages { if let c = m.actionCards?.first(where: { $0.id == id }) { return ChatAction.Status(rawValue: c.rawStatus) } }
        return nil
    }

    private func replace(_ card: ChatAction) {
        for i in messages.indices {
            if let k = messages[i].actionCards?.firstIndex(where: { $0.id == card.id }) { messages[i].actionCards?[k] = card }
        }
    }

    /// Brings over every card's state from the server (a card with a tap on its way stays).
    func refreshActions() async {
        guard let t = thread, let loaded = try? await api.messages(t.id), thread?.id == t.id else { return }
        for card in loaded.flatMap({ $0.actionCards ?? [] }) where !busyActions.contains(card.id) { replace(card) }
        saveCache()
    }

    /// Sets his reaction; the same again clears it. Shown at once, undone when the server refuses.
    public func react(_ reaction: ChatReaction, to messageId: String) async {
        guard let i = messages.firstIndex(where: { $0.id == messageId && !$0.mine }) else { return }
        let before = messages[i].reaction
        let after: ChatReaction? = before == reaction ? nil : reaction
        messages[i].reaction = after
        do { try await api.react(messageId, after) } catch {
            if let j = messages.firstIndex(where: { $0.id == messageId }) { messages[j].reaction = before }
        }
    }

    /// „Nem ide illik”: hidden at once and told to the memory engine; `undo` brings it back.
    public func hide(_ memory: ChatMemory, in messageId: String, undo: Bool = false) async {
        guard let i = messages.firstIndex(where: { $0.id == messageId }),
              let m = messages[i].memories.firstIndex(where: { $0.id == memory.id }) else { return }
        messages[i].memories[m].hidden = !undo
        guard let run = memory.runId, let result = memory.resultId else { return }
        do { try await api.memoryFeedback(run, result, !undo) } catch {
            if let j = messages.firstIndex(where: { $0.id == messageId }),
               let n = messages[j].memories.firstIndex(where: { $0.id == memory.id }) { messages[j].memories[n].hidden = undo }
        }
    }

    /// Asks what the question taught Boop at 2, 3 and 5 seconds (learning runs after the answer), then stops.
    func pollTurnMemory(threadId: String, userMessageId: String, answerId: String) async {
        for delay in [2.0, 3.0, 5.0] {
            await sleep(delay)
            if let memory = try? await api.turnMemory(threadId, userMessageId), !memory.isEmpty {
                turnMemory[answerId] = memory
                return
            }
        }
    }

    /// „Megjegyezném” → Igen / Ne / Mindkettő igaz. An accepted one moves to „Megjegyeztem” (and can be undone there).
    public func decide(_ candidate: TurnMemory.Item, _ decision: TurnMemory.Decision, answerId: String) async {
        let accept = decision != .reject
        guard var memory = turnMemory[answerId] else { return }
        let before = memory
        memory.proposed.removeAll { $0.id == candidate.id }
        if accept { memory.learned.append(candidate) }
        turnMemory[answerId] = memory
        turnMemoryProblems[answerId] = nil
        do {
            let fact = try await api.decideCandidate(candidate.id, decision)
            if accept, let fact, let i = turnMemory[answerId]?.learned.firstIndex(where: { $0.id == candidate.id }) {
                turnMemory[answerId]?.learned[i].factId = fact
            }
        } catch {
            turnMemory[answerId] = before
            turnMemoryProblems[answerId] = .of(error)
        }
    }

    /// *Visszavonom* on a „Megjegyeztem” chip: Boop forgets it.
    public func undo(_ learned: TurnMemory.Item, answerId: String) async {
        guard let before = turnMemory[answerId] else { return }
        turnMemory[answerId]?.learned.removeAll { $0.id == learned.id }
        turnMemory[answerId]?.forgotten.append(learned)
        turnMemoryProblems[answerId] = nil
        do { try await api.undoLearned(learned) } catch {
            turnMemory[answerId] = before
            turnMemoryProblems[answerId] = .of(error)
        }
    }

    /// „Megint igaz” on a „Már nem érvényes” note: the fact counts again, the newer one stays.
    public func restore(_ item: TurnMemory.Item, answerId: String) async {
        guard let at = turnMemory[answerId]?.letGo.firstIndex(where: { $0.id == item.id }) else { return }
        turnMemory[answerId]?.letGo.removeAll { $0.id == item.id }
        turnMemory[answerId]?.restored.append(item)
        turnMemoryProblems[answerId] = nil
        do { try await api.restoreLetGo(item) } catch {
            // only this note goes back: another one may have changed meanwhile
            if var memory = turnMemory[answerId] {
                memory.restored.removeAll { $0.id == item.id }
                memory.letGo.insert(item, at: min(at, memory.letGo.count))
                turnMemory[answerId] = memory
            }
            turnMemoryProblems[answerId] = .ofRestore(error)
        }
    }

    // MARK: - Threads

    public func rename(_ id: String, to title: String) async {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, let i = threads.firstIndex(where: { $0.id == id }) else { return }
        let before = threads[i].title
        threads[i].title = String(t.prefix(120))
        if thread?.id == id { thread?.title = threads[i].title }
        do { try await api.rename(id, threads[i].title) } catch {
            if let j = threads.firstIndex(where: { $0.id == id }) { threads[j].title = before }
            if thread?.id == id { thread?.title = before }
        }
        saveCache()
    }

    /// Deletes a thread (the day's own conversation cannot be). Deleting the open one returns to today's conversation.
    /// False when the server refused.
    @discardableResult
    public func delete(_ id: String, forgetLearned: Bool) async -> Bool {
        guard !busy, let t = threads.first(where: { $0.id == id }), !t.daily else { return false }
        do {
            if forgetLearned { try await api.forgetLearned(id) }
            try await api.delete(id)
        } catch {
            return false
        }
        threads.removeAll { $0.id == id }
        if thread?.id == id { await openDaily() }
        saveCache()
        return true
    }

    // MARK: - Settings

    public func save(_ new: ChatPreferences) async {
        let before = preferences
        preferences = new
        do { try await api.savePreferences(new) } catch { preferences = before }
    }

    // MARK: - Cache

    private struct Cache: Codable { let thread: ChatThread?; let messages: [ChatMessage]; let threads: [ChatThread]; let day: String }

    private func saveCache() {
        guard let cacheFile else { return }
        let keep = messages.filter { $0.state != .streaming }
        let cache = Cache(thread: thread, messages: keep, threads: threads, day: Self.dayString(clock(), calendar))
        do {
            try FileManager.default.createDirectory(at: cacheFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try RitmusFiles.write(try JSONEncoder().encode(cache), to: cacheFile)
        } catch {
            log.error("chat cache not kept: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func loadCache() {
        guard let cacheFile, let data = try? Data(contentsOf: cacheFile),
              let cache = try? JSONDecoder().decode(Cache.self, from: data) else { return }
        threads = cache.threads
        // yesterday's own conversation is not "today": only a thread (or today's) reopens from the cache
        if cache.day == Self.dayString(clock(), calendar) || cache.thread?.daily == false {
            thread = cache.thread
            messages = cache.messages.filter { $0.state != .queued }
        }
    }

    // MARK: - Helpers

    #if DEBUG
    func markFailedForTest(_ id: String) { mark(id, .failed) }
    #endif

    private func mark(_ id: String, _ state: ChatMessage.State) {
        if let i = messages.firstIndex(where: { $0.id == id }) {
            messages[i].state = state
            if state != .failed { messages[i].failureNote = nil }
        }
    }

    static func dayString(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// "2026. december 9." — the server's title of that day's own conversation.
    static func title(of date: Date, _ calendar: Calendar) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "hu")
        f.dateFormat = "y. MMMM d."
        return f.string(from: date)
    }
}
