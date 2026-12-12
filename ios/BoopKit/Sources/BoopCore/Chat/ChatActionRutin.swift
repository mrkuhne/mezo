import Foundation

extension ChatAction {
    /// The running Rutin a Rutin card changes; nil = a new one.
    public var rutinSeasonId: String? { payload["seasonId"]?.text }

    /// The Rutin card's draft for the guided flow; nil when it cannot be read.
    public func rutinDraft(today: String) -> RutinDraft? {
        guard kind == .rutin, let raw = payload["draft"], let data = try? JSONEncoder().encode(raw),
              let draft = try? JSONDecoder().decode(EvadDraft.self, from: data) else { return nil }
        return RutinDraft(chat: draft, seasonId: rutinSeasonId, startKg: payload["startKg"]?.number, today: today)
    }
}
