import BoopCore
import Foundation
import Observation

/// „Aznapi mozgás” (mezo-r36n9.326): one day's movement page. The last good answer shows at once (cached per day);
/// the fresh read replaces it. Without a connection the cached page stays, marked stale.
@MainActor @Observable
final class NapiMozgasStore {
    enum State: Equatable {
        case loading
        case loaded(DayMovement, stale: Bool)
        case offline
        case failed
    }

    static let endpoint = "train-movement"

    let date: String
    private let train: TrainClient?
    private let cache: ServerCache?
    private(set) var state: State = .loading

    init(date: String, train: TrainClient?, cache: ServerCache?) {
        self.date = date; self.train = train; self.cache = cache
    }

    func load() async {
        if let hit = await cache?.get(DayMovement.self, endpoint: Self.endpoint, date: date, maxAge: .infinity) {
            state = .loaded(hit.value, stale: true)
        }
        guard let train else {
            if case .loading = state { state = .failed }
            return
        }
        do {
            let fresh = try await train.dayMovement(date: date)
            try? await cache?.put(fresh, endpoint: Self.endpoint, date: date)
            state = .loaded(fresh, stale: false)
        } catch TrainFetchError.offline {
            if case .loaded = state { return }
            state = .offline
        } catch {
            if case .loaded = state { return }
            state = .failed
        }
    }
}
