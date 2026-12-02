import Foundation
import Testing
@testable import BoopCore

/// The one video model: what each exercise shows, who may edit, loading and saving (spec 2026-11-30 §5.3, §5.7).
@MainActor
struct TechniqueVideoModelTests {
    nonisolated static let a = UUID(uuidString: "00000000-0000-4000-8000-00000000000A")!
    nonisolated static let b = UUID(uuidString: "00000000-0000-4000-8000-00000000000B")!
    nonisolated static let linkA = "https://www.youtube.com/watch?v=AbCdEfGhIj1"
    nonisolated static let linkB = "https://www.instagram.com/reel/PROBA0000/"
    nonisolated static let copy = "https://www.youtube.com/watch?v=CopyCopy001"

    nonisolated static func row(_ id: UUID, _ url: String?, editable: Bool = true) -> CatalogExercise {
        CatalogExercise(id: id, slug: "x", name: "Gyakorlat", muscle: "chest", type: .compound, stim: 0.5, fatigue: 0.5,
                        videoURL: url, mediaEditable: editable)
    }

    /// Opens once; everyone waiting goes on.
    final class Gate: @unchecked Sendable {
        private let lock = NSLock()
        private var waiting: [CheckedContinuation<Void, Never>] = []
        private var opened = false
        func wait() async {
            await withCheckedContinuation { c in
                let now = lock.withLock { if opened { return true }; waiting.append(c); return false }
                if now { c.resume() }
            }
        }
        func open() { let w = lock.withLock { opened = true; defer { waiting = [] }; return waiting }; w.forEach { $0.resume() } }
    }
    final class Box<T>: @unchecked Sendable {
        private let lock = NSLock(); private var v: T
        init(_ v: T) { self.v = v }
        var value: T { get { lock.withLock { v } } set { lock.withLock { v = newValue } } }
    }

    static func until(_ cond: @MainActor () -> Bool) async {
        for _ in 0..<2000 where !cond() { await Task.yield() }
    }

    // MARK: shown / canEdit

    @Test func noIdIsUnlinked() {
        let m = TechniqueVideoModel(save: nil, loadCatalog: nil)
        #expect(m.shown(catalogId: nil, copy: Self.copy) == .unlinked)
        #expect(!m.canEdit(nil))
    }

    @Test func copyPlaysInEveryPhase() async {
        let fails = TechniqueVideoModel(save: nil, loadCatalog: { throw URLError(.notConnectedToInternet) })
        #expect(fails.shown(catalogId: Self.a, copy: Self.copy) == .link(Self.copy))
        #expect(fails.shown(catalogId: Self.a, copy: nil) == .loading)
        await fails.loadCatalog()
        #expect(fails.phase == .failed)
        #expect(fails.shown(catalogId: Self.a, copy: Self.copy) == .link(Self.copy))
        #expect(fails.shown(catalogId: Self.a, copy: nil) == .failed)
    }

    @Test func loadedRowBeatsTheCopyIncludingNull() async {
        let m = TechniqueVideoModel(save: nil, loadCatalog: { [Self.row(Self.a, nil), Self.row(Self.b, Self.linkB)] })
        await m.loadCatalog()
        #expect(m.shown(catalogId: Self.a, copy: Self.copy) == .none)
        #expect(m.shown(catalogId: Self.b, copy: Self.copy) == .link(Self.linkB))
        #expect(m.shown(catalogId: Self.a, copy: nil) == .none)
    }

    @Test func missingCatalogRowKeepsTheCopy() async {
        let m = TechniqueVideoModel(save: nil, loadCatalog: { [Self.row(Self.b, nil)] })
        await m.loadCatalog()
        #expect(m.shown(catalogId: Self.a, copy: Self.copy) == .link(Self.copy))
        #expect(!m.canEdit(Self.a))
        #expect(m.shown(catalogId: Self.a, copy: nil) == .failed)
    }

    @Test func canEditOnlyFromARowThatSaysSo() async {
        let m = TechniqueVideoModel(save: nil, loadCatalog: { [Self.row(Self.a, nil, editable: true), Self.row(Self.b, nil, editable: false)] })
        #expect(!m.canEdit(Self.a))
        await m.loadCatalog()
        #expect(m.canEdit(Self.a))
        #expect(!m.canEdit(Self.b))
    }

    // MARK: loading

    @Test func failedLoadCanBeRetried() async {
        let calls = Box(0)
        let m = TechniqueVideoModel(save: nil, loadCatalog: {
            calls.value += 1
            if calls.value == 1 { throw URLError(.timedOut) }
            return [Self.row(Self.a, Self.linkA)]
        })
        await m.loadCatalog()
        #expect(m.phase == .failed)
        await m.loadCatalog()
        #expect(m.phase == .loaded)
        #expect(calls.value == 2)
        await m.loadCatalog()
        #expect(calls.value == 2)
    }

    @Test func twoLoadsSendOneRequest() async {
        let calls = Box(0), gate = Gate()
        let m = TechniqueVideoModel(save: nil, loadCatalog: { calls.value += 1; await gate.wait(); return [Self.row(Self.a, nil)] })
        async let one: Void = m.loadCatalog()
        async let two: Void = m.loadCatalog()
        await Self.until { m.phase == .loading }
        gate.open()
        _ = await (one, two)
        #expect(calls.value == 1)
        #expect(m.phase == .loaded)
    }

    @Test func olderLoadDoesNotOverwriteASave() async {
        let gate = Gate()
        let m = TechniqueVideoModel(save: { id, url in TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) },
                                    loadCatalog: { await gate.wait(); return [Self.row(Self.a, nil)] })
        let load = Task { await m.loadCatalog() }
        await Self.until { m.phase == .loading }
        #expect(await m.set(Self.linkA, for: Self.a) == .saved)
        gate.open()
        await load.value
        #expect(m.shown(catalogId: Self.a, copy: nil) == .link(Self.linkA))
    }

    // MARK: saving

    @Test func successReplacesTheRowAndTellsTheStore() async {
        let m = TechniqueVideoModel(save: { id, url in TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) },
                                    loadCatalog: { [Self.row(Self.a, Self.linkA)] })
        await m.loadCatalog()
        var told: [(UUID, String?)] = []
        m.onSaved = { told.append(($0, $1)) }
        #expect(await m.set(Self.linkB, for: Self.a) == .saved)
        #expect(m.catalog.first?.videoURL == Self.linkB)
        #expect(m.shown(catalogId: Self.a, copy: nil) == .link(Self.linkB))
        #expect(await m.set(nil, for: Self.a) == .saved)
        #expect(m.shown(catalogId: Self.a, copy: Self.copy) == .none)
        #expect(told.count == 2 && told[0].0 == Self.a && told[0].1 == Self.linkB && told[1].1 == nil)
        #expect(m.saving.isEmpty)
    }

    @Test func secondTapWhileSavingSendsNothing() async {
        let calls = Box(0), gate = Gate()
        let m = TechniqueVideoModel(save: { id, url in
            calls.value += 1; await gate.wait(); return TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true)
        }, loadCatalog: nil)
        let first = Task { await m.set(Self.linkA, for: Self.a) }
        await Self.until { m.saving.contains(Self.a) }
        #expect(await m.set(Self.linkA, for: Self.a) == .busy)
        gate.open()
        #expect(await first.value == .saved)
        #expect(calls.value == 1)
    }

    @Test func twoExercisesSaveAtOnce() async {
        let gate = Gate()
        let m = TechniqueVideoModel(save: { id, url in await gate.wait(); return TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) },
                                    loadCatalog: nil)
        let one = Task { await m.set(Self.linkA, for: Self.a) }
        let two = Task { await m.set(Self.linkB, for: Self.b) }
        await Self.until { m.saving.count == 2 }
        gate.open()
        #expect(await one.value == .saved)
        #expect(await two.value == .saved)
    }

    @Test(arguments: [(TechniqueVideoError.badLink, TechniqueVideoModel.badLinkSentence),
                      (.forbidden, TechniqueVideoModel.forbiddenSentence),
                      (.notFound, TechniqueVideoModel.notFoundSentence),
                      (.unauthorized, TechniqueVideoModel.generalSentence)])
    func failureKeepsTheOldLink(_ error: TechniqueVideoError, _ sentence: String) async {
        let m = TechniqueVideoModel(save: { _, _ throws(TechniqueVideoError) in throw error },
                                    loadCatalog: { [Self.row(Self.a, Self.linkA)] })
        await m.loadCatalog()
        #expect(await m.set(Self.linkB, for: Self.a) == .failed(sentence))
        #expect(m.shown(catalogId: Self.a, copy: nil) == .link(Self.linkA))
        #expect(m.saving.isEmpty)
    }

    @Test func timeoutThatArrivedIsSuccess() async {
        let server = Box<String?>(Self.linkA)
        var told = 0
        let m = TechniqueVideoModel(save: { _, url throws(TechniqueVideoError) in server.value = url; throw .server },
                                    loadCatalog: { [Self.row(Self.a, server.value)] })
        await m.loadCatalog()
        m.onSaved = { _, _ in told += 1 }
        #expect(await m.set(Self.linkB, for: Self.a) == .saved)
        #expect(m.shown(catalogId: Self.a, copy: nil) == .link(Self.linkB))
        #expect(told == 1)
    }

    @Test func timeoutThatDidNotArriveFails() async {
        let m = TechniqueVideoModel(save: { _, _ throws(TechniqueVideoError) in throw .server },
                                    loadCatalog: { [Self.row(Self.a, Self.linkA)] })
        await m.loadCatalog()
        #expect(await m.set(Self.linkB, for: Self.a) == .failed(TechniqueVideoModel.generalSentence))
        #expect(m.shown(catalogId: Self.a, copy: nil) == .link(Self.linkA))
    }

    @Test func offlineWithAFailedReloadSaysInternet() async {
        let online = Box(true)
        let m = TechniqueVideoModel(save: { _, _ throws(TechniqueVideoError) in throw .offline },
                                    loadCatalog: { if !online.value { throw URLError(.notConnectedToInternet) }; return [Self.row(Self.a, Self.linkA)] })
        await m.loadCatalog()
        online.value = false
        #expect(await m.set(Self.linkB, for: Self.a) == .failed(TechniqueVideoModel.offlineSentence))
        #expect(m.shown(catalogId: Self.a, copy: nil) == .link(Self.linkA))
    }

    @Test func serverErrorWithAFailedReloadSaysTryAgain() async {
        let calls = Box(0)
        let m = TechniqueVideoModel(save: { _, _ throws(TechniqueVideoError) in throw .server },
                                    loadCatalog: { calls.value += 1; if calls.value > 1 { throw URLError(.timedOut) }; return [] })
        await m.loadCatalog()
        #expect(await m.set(Self.linkB, for: Self.a) == .failed(TechniqueVideoModel.generalSentence))
    }

    @Test func saveOutlivesItsCaller() async {
        let gate = Gate()
        let m = TechniqueVideoModel(save: { id, url in await gate.wait(); return TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) },
                                    loadCatalog: nil)
        var told = false
        m.onSaved = { _, _ in told = true }
        let caller = Task { await m.set(Self.linkA, for: Self.a) }
        await Self.until { m.saving.contains(Self.a) }
        caller.cancel()                                            // the sheet closed
        gate.open()
        await Self.until { !m.saving.contains(Self.a) }
        #expect(told)
        #expect(m.shown(catalogId: Self.a, copy: nil) == .link(Self.linkA))
    }

    @Test func aForcedReloadAfterAnOlderLoadSendsItsOwnRequest() async {
        let calls = Box(0), gate = Gate()
        let m = TechniqueVideoModel(save: nil, loadCatalog: {
            calls.value += 1
            if calls.value == 1 { await gate.wait() }
            return [Self.row(Self.a, Self.linkA)]
        })
        let first = Task { await m.loadCatalog() }
        await Self.until { m.phase == .loading }
        let forced = Task { await m.loadCatalog(force: true) }
        gate.open()
        await first.value; await forced.value
        #expect(calls.value == 2, "the forced read must not reuse a load that started before it")
    }
}
