import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Technika sheet's rules, on its state (spec 2026-11-30 §5.3–§5.7). A stub model; no web view, no network.
@MainActor
struct TechniqueSheetTests {
    nonisolated static let cat = UUID(uuidString: "d0d0d0d0-0001-4a2b-9c3d-111122223333")!
    nonisolated static let yt = "https://www.youtube.com/watch?v=AbCdEfGhIj1"
    nonisolated static let ig = "https://www.instagram.com/reel/PROBA0000/"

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
    final class Calls: @unchecked Sendable { private let lock = NSLock(); private var n = 0
        func bump() { lock.withLock { n += 1 } }; var count: Int { lock.withLock { n } } }

    nonisolated static func row(_ url: String?, editable: Bool = true) -> CatalogExercise {
        CatalogExercise(id: cat, slug: "fekvenyomas", name: "Fekvenyomás", muscle: "chest", type: .compound, stim: 0.5,
                        fatigue: 0.5, videoURL: url, imageStartURL: "/media/a.jpg", imageEndURL: nil, mediaEditable: editable)
    }

    func model(_ url: String?, editable: Bool = true,
               save: TechniqueVideoModel.Save? = { id, url in TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) }) async -> TechniqueVideoModel {
        let m = TechniqueVideoModel(save: save, loadCatalog: { [Self.row(url, editable: editable)] })
        await m.loadCatalog()
        return m
    }

    func target(id: UUID? = cat, copy: String? = nil, note: String? = "Lapocka hátra") -> TechniqueTarget {
        TechniqueTarget(name: "Fekvenyomás", catalogId: id, note: note, videoCopy: copy, stillStart: "/media/name.jpg", stillEnd: nil)
    }

    @Test func nothingPlaysBeforeATapAndOnePlayerAfter() async {
        let s = TechniqueSheetState(target: target(), videos: await model(Self.yt))
        #expect(!s.playback.mountsPlayer)
        s.play()
        #expect(s.playback.mountsPlayer)
        let first = s.playback.attempt
        s.play()
        #expect(s.playback.attempt == first + 1, "a retry replaces the player; there are never two")
        s.stop()
        #expect(!s.playback.mountsPlayer)
    }

    @Test func replaceAndRemoveReleaseThePlayer() async {
        let s = TechniqueSheetState(target: target(), videos: await model(Self.yt))
        s.play(); s.handle(.ready, attempt: s.playback.attempt)
        s.startEditing(); s.paste(Self.ig)
        await s.save()
        #expect(!s.playback.mountsPlayer)
        #expect(s.savedLink == Self.ig)
        s.play()
        await s.remove()
        #expect(!s.playback.mountsPlayer)
        #expect(s.shown == .none)
    }

    @Test func pasteAloneSavesNothing() async {
        let calls = Calls()
        let s = TechniqueSheetState(target: target(), videos: await model(Self.yt, save: { id, url in
            calls.bump(); return TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) }))
        s.startEditing()
        s.paste(Self.ig)
        #expect(s.draft == Self.ig)
        #expect(calls.count == 0)
        s.cancelEditing()
        #expect(s.savedLink == Self.yt, "cancelling keeps the old video")
        #expect(calls.count == 0)
    }

    @Test func shareAndBadLinksAreRefusedWithoutSending() async {
        let calls = Calls()
        let s = TechniqueSheetState(target: target(), videos: await model(nil, save: { id, url in
            calls.bump(); return TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) }))
        s.startEditing()
        s.paste("https://www.instagram.com/share/reel/PROBA0000")
        await s.save()
        #expect(s.problem == TechniqueSheetState.shareSentence)
        s.paste("https://www.tiktok.com/@edzo/video/1")
        await s.save()
        #expect(s.problem == TechniqueVideoModel.badLinkSentence)
        #expect(calls.count == 0)
        #expect(s.editing, "the typed link stays")
    }

    @Test(arguments: [(TechniqueVideoError.forbidden, TechniqueVideoModel.forbiddenSentence),
                      (.notFound, TechniqueVideoModel.notFoundSentence),
                      (.badLink, TechniqueVideoModel.badLinkSentence)])
    func saveErrorsKeepTheOldVideo(_ error: TechniqueVideoError, _ sentence: String) async {
        let s = TechniqueSheetState(target: target(), videos: await model(Self.yt, save: { _, _ throws(TechniqueVideoError) in throw error }))
        s.startEditing(); s.paste(Self.ig)
        await s.save()
        #expect(s.problem == sentence)
        #expect(s.savedLink == Self.yt)
        #expect(s.editing)
    }

    @Test func undoSavesTheOldLinkAgain() async {
        let s = TechniqueSheetState(target: target(), videos: await model(Self.yt))
        await s.remove()
        #expect(s.removedLink == Self.yt)
        await s.undo()
        #expect(s.removedLink == nil)
        #expect(s.savedLink == Self.yt)
    }

    @Test func aFailedUndoKeepsTheOfferWithItsError() async {
        final class Flip: @unchecked Sendable { var fail = false }
        let flip = Flip()
        let s = TechniqueSheetState(target: target(), videos: await model(Self.yt, save: { id, url throws(TechniqueVideoError) in
            if flip.fail { throw .forbidden }
            return TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) }))
        await s.remove()
        flip.fail = true
        await s.undo()
        #expect(s.removedLink == Self.yt)
        #expect(s.undoProblem == TechniqueVideoModel.forbiddenSentence)
        #expect(s.shown == .none)
    }

    @Test func aSaveThatEndsAfterTheSheetClosedShowsNothingOnAnotherTarget() async {
        let gate = Gate()
        let m = await model(Self.yt, save: { id, url in await gate.wait(); return TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true) })
        var first: TechniqueSheetState? = TechniqueSheetState(target: target(), videos: m)
        first?.startEditing(); first?.paste(Self.ig)
        let save = Task { [first] in await first?.save() }
        for _ in 0..<2000 where !m.saving.contains(Self.cat) { await Task.yield() }
        first = nil                                                       // the sheet closed
        let other = TechniqueSheetState(target: target(id: UUID(), copy: nil), videos: m)
        gate.open()
        await save.value
        #expect(other.problem == nil && other.removedLink == nil)
        #expect(m.shown(catalogId: Self.cat, copy: nil) == .link(Self.ig), "the save still landed in the store")
    }

    @Test func noIdIsUnlinkedAndReadOnly() async {
        let s = TechniqueSheetState(target: target(id: nil, copy: Self.yt), videos: await model(Self.yt))
        #expect(s.shown == .unlinked)
        #expect(!s.canEdit)
        #expect(s.playable == nil)
    }

    @Test func readOnlyRowPlaysButCannotChange() async {
        let s = TechniqueSheetState(target: target(), videos: await model(Self.yt, editable: false))
        #expect(s.playable != nil)
        #expect(!s.canEdit)
    }

    @Test func aSavedLinkWeCannotReadOpensOutsideButDoesNotPlay() async {
        let weird = TechniqueSheetState(target: target(), videos: await model("https://example.com/video"))
        #expect(weird.playable == nil)
        #expect(weird.outsideURL == URL(string: "https://example.com/video"))
        #expect(weird.canEdit)
    }

    @Test func theLoginProblemOffersNoRetry() async {
        let s = TechniqueSheetState(target: target(), videos: await model(Self.ig))
        s.play()
        s.handle(.loginBlocked, attempt: s.playback.attempt)
        #expect(s.playback.state == .problem(.login))
        #expect(s.savedLink == Self.ig, "a player problem never touches the link")
    }

    @Test func instagramHeightIsClamped() async {
        let s = TechniqueSheetState(target: target(), videos: await model(Self.ig))
        s.play()
        s.handle(.height(5000), attempt: s.playback.attempt)
        #expect(s.instaHeight == 1100)
        s.handle(.height(10), attempt: s.playback.attempt)
        #expect(s.instaHeight == 300)
    }

    @Test func stillsByCatalogIdOverTheNameLookup() async {
        let s = TechniqueSheetState(target: target(), videos: await model(nil))
        #expect(s.stills.start == "/media/a.jpg")
        let unlinked = TechniqueSheetState(target: target(id: nil), videos: await model(nil))
        #expect(unlinked.stills.start == "/media/name.jpg")
    }

    @Test func blockTargetHasNoNote() {
        let t = target(note: nil)
        #expect(t.note == nil)
    }

    // MARK: - From the player (Task 6)

    @Test func targetMatchesTheCatalogById() {
        let other = UUID()
        let catalog = [CatalogExercise(id: other, slug: "a", name: "Fekvenyomás", muscle: "chest", type: .compound, stim: 0.5,
                                       fatigue: 0.5, imageStartURL: "/wrong.jpg"),
                       CatalogExercise(id: Self.cat, slug: "b", name: "Fekvenyomás", muscle: "chest", type: .compound, stim: 0.5,
                                       fatigue: 0.5, imageStartURL: "/right.jpg")]
        let e = SessionExercise(id: UUID(), name: "Fekvenyomás", muscle: "chest", planned: [], note: "jegyzet",
                                catalogId: Self.cat, videoURL: Self.yt)
        let t = TechniqueTarget.from(exercise: e, catalog: catalog)
        #expect(t.catalogId == Self.cat)
        #expect(t.stillStart == "/right.jpg", "same name twice: the id picks the right row")
        #expect(t.videoCopy == Self.yt)
        #expect(t.note == "jegyzet")
    }

    @Test func noIdMeansStillsByNameAndNoVideo() {
        let catalog = [CatalogExercise(id: Self.cat, slug: "b", name: "Fekvenyomás", muscle: "chest", type: .compound, stim: 0.5,
                                       fatigue: 0.5, videoURL: Self.yt, imageStartURL: "/byname.jpg")]
        let e = SessionExercise(id: UUID(), name: "fekvenyomás", muscle: "chest", planned: [], videoURL: Self.yt)
        let t = TechniqueTarget.from(exercise: e, catalog: catalog)
        #expect(t.catalogId == nil)
        #expect(t.stillStart == "/byname.jpg")
        #expect(t.videoCopy == nil)
    }

    @Test func theVideoButtonOnlyForALink() async {
        let m = await model(nil)
        #expect(m.shown(catalogId: Self.cat, copy: nil) == .none)
        #expect(m.shown(catalogId: nil, copy: Self.yt) == .unlinked)
        let withVideo = await model(Self.yt)
        if case .link = withVideo.shown(catalogId: Self.cat, copy: nil) {} else { Issue.record("expected a link") }
    }
}
