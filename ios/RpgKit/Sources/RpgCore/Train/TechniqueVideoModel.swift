import Foundation
import Observation

/// The one owner of the exercise catalog in the Edzés room, and of every technique video save (spec 2026-11-30 §5.3,
/// §5.7). The player's sheet and the block's exercise settings read the same instance, so a video saved in one place is
/// what the other shows. Videos are matched by catalog id only.
@MainActor @Observable
public final class TechniqueVideoModel {
    public enum CatalogPhase: Equatable, Sendable { case idle, loading, loaded, failed }
    /// What the sheet shows for one exercise.
    public enum Shown: Equatable, Sendable {
        /// The exercise has no catalog id: no video can belong to it.
        case unlinked
        case loading
        /// The catalog could not be read and no copy is known: never „nincs videó".
        case failed
        case none
        case link(String)
    }
    public enum Outcome: Equatable, Sendable {
        case saved
        /// The §5.7 sentence.
        case failed(String)
        /// A save for this exercise is already running; nothing was sent.
        case busy
    }
    public typealias Save = @Sendable (UUID, String?) async throws(TechniqueVideoError) -> TechniqueVideoItem
    public typealias LoadCatalog = @Sendable () async throws -> [CatalogExercise]

    nonisolated public static let offlineSentence = "A mentéshez internet kell."
    nonisolated public static let generalSentence = "Nem tudtam elmenteni. Próbáld újra."
    nonisolated public static let badLinkSentence = "Ez nem YouTube- vagy Instagram-videó linkje."
    nonisolated public static let forbiddenSentence = "Ennek a gyakorlatnak a videóját nem módosíthatod."
    nonisolated public static let notFoundSentence = "Ez a gyakorlat már nincs a közös listában."

    public private(set) var catalog: [CatalogExercise] = []
    public private(set) var phase: CatalogPhase = .idle
    public private(set) var saving: Set<UUID> = []
    /// Called on the main actor after every successful save (also one found by a reload), with the saved value.
    public var onSaved: ((UUID, String?) -> Void)?

    /// The last successful save per exercise (a removal is a stored nil). Beats any catalog row, so an older catalog
    /// load landing after a save cannot bring the old video back.
    private var savedLinks: [UUID: String?] = [:]
    private var savedEditable: [UUID: Bool] = [:]
    @ObservationIgnored private var lastLoadFailed = false
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private let save: Save?
    @ObservationIgnored private let load: LoadCatalog?

    public init(save: Save?, loadCatalog: LoadCatalog?) {
        self.save = save; self.load = loadCatalog
    }

    /// Loads the catalog once; a failed load can be retried, and two calls at once send one request.
    public func loadCatalog(force: Bool = false) async {
        if let running = loadTask {
            await running.value
            guard force else { return }
        }
        if phase == .loaded && !force { return }
        if !force, let running = loadTask { await running.value; return }  // another caller started one meanwhile
        guard let load else { return }
        phase = .loading
        let task = Task { @MainActor [weak self] in
            do {
                let rows = try await load()
                self?.catalog = rows; self?.phase = .loaded; self?.lastLoadFailed = false
            } catch {
                guard let self else { return }
                self.lastLoadFailed = true
                self.phase = self.catalog.isEmpty ? .failed : .loaded     // an older catalog stays usable
            }
        }
        loadTask = task
        await task.value
        if loadTask == task { loadTask = nil }
    }

    /// Every video saved through this model, by catalog id (nil = removed). A plan read that started before a save
    /// carries the old copy; the store lays these over it.
    public var savedVideos: [UUID: String?] { savedLinks }

    private func row(_ id: UUID) -> CatalogExercise? { catalog.first { $0.id == id } }

    public func shown(catalogId: UUID?, copy: String?) -> Shown {
        guard let id = catalogId else { return .unlinked }
        if let saved = savedLinks[id] { return saved.map(Shown.link) ?? .none }
        if let row = row(id) { return row.videoURL.map(Shown.link) ?? .none }
        if let copy { return .link(copy) }
        switch phase {
        case .idle, .loading: return .loading
        case .failed, .loaded: return .failed      // a loaded catalog with no row for this id is no proof of „no video"
        }
    }

    /// Only a catalog row or a save answer that says so; false while unknown.
    public func canEdit(_ catalogId: UUID?) -> Bool {
        guard let id = catalogId else { return false }
        return savedEditable[id] ?? row(id)?.mediaEditable ?? false
    }

    /// Saves (or with nil removes) one exercise's video. The request runs in the model's own task, so closing the
    /// sheet does not cancel it. A failure keeps the old link.
    public func set(_ link: String?, for catalogId: UUID) async -> Outcome {
        guard let save else { return .failed(Self.generalSentence) }
        guard !saving.contains(catalogId) else { return .busy }
        saving.insert(catalogId)
        let task = Task { @MainActor [weak self] () -> Outcome in
            let outcome: Outcome
            do throws(TechniqueVideoError) {
                let item = try await save(catalogId, link)
                self?.stored(item, for: catalogId)
                outcome = .saved
            } catch {
                outcome = await self?.failed(error, link: link, for: catalogId) ?? .failed(Self.generalSentence)
            }
            self?.saving.remove(catalogId)
            return outcome
        }
        return await task.value
    }

    private func stored(_ item: TechniqueVideoItem, for id: UUID) {
        savedLinks[id] = .some(item.videoURL)
        savedEditable[id] = item.mediaEditable
        if let i = catalog.firstIndex(where: { $0.id == id }) {
            catalog[i].videoURL = item.videoURL; catalog[i].mediaEditable = item.mediaEditable
        }
        onSaved?(id, item.videoURL)
    }

    private func failed(_ error: TechniqueVideoError, link: String?, for id: UUID) async -> Outcome {
        switch error {
        case .badLink: return .failed(Self.badLinkSentence)
        case .forbidden: return .failed(Self.forbiddenSentence)
        case .notFound: return .failed(Self.notFoundSentence)
        case .unauthorized: return .failed(Self.generalSentence)
        case .offline, .server:
            // It may have arrived: read the catalog again before saying anything.
            await loadCatalog(force: true)
            if !lastLoadFailed, let row = row(id), row.videoURL == link {
                savedLinks[id] = .some(link)
                onSaved?(id, link)
                return .saved
            }
            return .failed(error == .offline && lastLoadFailed ? Self.offlineSentence : Self.generalSentence)
        }
    }
}
