import Foundation
import Observation
import BoopCore

/// The exercise the Technika sheet is about, captured when it opens: it stays on this exercise even if the workout
/// moves on or the row is swapped away (spec 2026-11-30 §5.5).
struct TechniqueTarget: Equatable {
    let name: String
    let catalogId: UUID?
    /// The player's note; nil in the block.
    let note: String?
    /// The video the session or plan already knows, so it plays before the catalog answers.
    let videoCopy: String?
    /// Stills found by name, for an exercise the catalog id doesn't reach.
    let stillStart: String?
    let stillEnd: String?
}

extension TechniqueTarget {
    /// The player's exercise, captured when its sheet opens. The video belongs to the catalog id only; the stills may
    /// still be found by name when there is no id.
    static func from(exercise e: SessionExercise, catalog: [CatalogExercise]) -> TechniqueTarget {
        let byId = e.catalogId.flatMap { id in catalog.first { $0.id == id } }
        let byName = catalog.first { $0.name.caseInsensitiveCompare(e.name) == .orderedSame }
        let still = byId ?? byName
        return TechniqueTarget(name: e.name, catalogId: e.catalogId, note: e.note,
                               videoCopy: e.catalogId == nil ? nil : e.videoURL,
                               stillStart: still?.imageStartURL, stillEnd: still?.imageEndURL)
    }
}

/// Everything the sheet decides, apart from drawing it — so the rules are tested without a screen.
@MainActor @Observable
final class TechniqueSheetState {
    let target: TechniqueTarget
    let videos: TechniqueVideoModel

    private(set) var playback = TechniquePlayback()
    var editing = false
    var draft = ""
    private(set) var problem: String?
    /// The link a removal took away, while „Visszavonom" is offered (until the sheet closes).
    private(set) var removedLink: String?
    private(set) var undoProblem: String?
    private(set) var instaHeight: Double = 620

    static let shareSentence = "Ez megosztási link. Nyisd meg, és onnan másold ki a bejegyzés linkjét."

    init(target: TechniqueTarget, videos: TechniqueVideoModel) {
        self.target = target; self.videos = videos
    }

    var shown: TechniqueVideoModel.Shown { videos.shown(catalogId: target.catalogId, copy: target.videoCopy) }
    /// The saved link as text, whatever its form.
    var savedLink: String? { if case .link(let s) = shown { return s } else { return nil } }
    /// The saved link when it is one we can play; a saved form we can't read plays nothing.
    var playable: TechniqueVideoLink? {
        guard let s = savedLink, case .link(let l) = TechniqueVideoLink.parse(s) else { return nil }
        return l
    }
    /// Where „Megnyitás kint" goes: only an http(s) link.
    var outsideURL: URL? {
        guard let s = savedLink, let u = URL(string: s), ["http", "https"].contains(u.scheme?.lowercased() ?? "") else { return nil }
        return playable?.url ?? u
    }
    var canEdit: Bool { videos.canEdit(target.catalogId) }
    var saving: Bool { target.catalogId.map { videos.saving.contains($0) } ?? false }

    // MARK: Playback

    func play() { playback.play(online: true) }
    func stop() { playback.stop() }
    func slowTimer(attempt: Int) { playback.slowTimer(attempt: attempt) }
    func handle(_ event: TechniquePlayerEvent, attempt: Int) {
        if case .height(let h) = event, attempt == playback.attempt { instaHeight = min(max(h, 300), 1100) }
        playback.handle(event, attempt: attempt)
    }

    // MARK: Editing

    func startEditing() { draft = ""; problem = nil; editing = true }
    func cancelEditing() { editing = false; problem = nil }
    /// The paste button only fills the field: nothing is saved without „Mentés".
    func paste(_ text: String) { draft = text; problem = nil }
    func draftChanged() { if !saving { problem = nil } }

    func save() async {
        guard let id = target.catalogId, !saving else { return }
        switch TechniqueVideoLink.parse(draft) {
        case .share: problem = Self.shareSentence
        case .unsupported: problem = TechniqueVideoModel.badLinkSentence
        case .link(let link):
            switch await videos.set(link.url.absoluteString, for: id) {
            case .saved: stop(); editing = false; problem = nil; removedLink = nil; undoProblem = nil
            case .failed(let s): problem = s
            case .busy: break
            }
        }
    }

    func remove() async {
        guard let id = target.catalogId, let old = savedLink, !saving else { return }
        stop()
        switch await videos.set(nil, for: id) {
        case .saved: removedLink = old; undoProblem = nil; problem = nil
        case .failed(let s): problem = s
        case .busy: break
        }
    }

    /// Saves the removed link again. If it fails, the offer stays, with the error.
    func undo() async {
        guard let id = target.catalogId, let old = removedLink, !saving else { return }
        switch await videos.set(old, for: id) {
        case .saved: removedLink = nil; undoProblem = nil
        case .failed(let s): undoProblem = s
        case .busy: break
        }
    }

    func retryCatalog() async { await videos.loadCatalog(force: true) }

    /// The stills: the catalog row's by id, otherwise what the caller found by name.
    var stills: (start: String?, end: String?) {
        if let id = target.catalogId, let row = videos.catalog.first(where: { $0.id == id }),
           row.imageStartURL != nil || row.imageEndURL != nil {
            return (row.imageStartURL, row.imageEndURL)
        }
        return (target.stillStart, target.stillEnd)
    }
}
