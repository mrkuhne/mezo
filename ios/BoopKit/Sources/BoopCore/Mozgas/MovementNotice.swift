import Foundation

/// What only the open app knows and a background check needs: his age and resting pulse, and whether he is in kímélő mód.
/// Ma saves it every time it looks for a movement; the check never asks the server for the day (that could write it anew).
public struct MovementBasis: Codable, Equatable, Sendable {
    /// Older than this it no longer says how he is now.
    static let keep: TimeInterval = 14 * 86_400
    public var age: Int?
    public var restingHr: Int?
    public var resting: Bool
    public var savedAt: Date
    public init(body: MovementDetector.Body, resting: Bool, savedAt: Date) {
        age = body.age; restingHr = body.restingHr; self.resting = resting; self.savedAt = savedAt
    }

    /// nil = do not look at all.
    public func body(now: Date) -> MovementDetector.Body? {
        resting || now.timeIntervalSince(savedAt) > Self.keep ? nil : .init(age: age, restingHr: restingHr)
    }

    private static func key(_ user: UUID) -> String { "mozgas.alap.\(user.uuidString.lowercased())" }
    public static func read(_ user: UUID, from store: UserDefaults = .standard) -> MovementBasis? {
        store.data(forKey: key(user)).flatMap { try? JSONDecoder().decode(MovementBasis.self, from: $0) }
    }
    /// An unknown age (the profile could not be read) leaves the known one.
    public func save(_ user: UUID, in store: UserDefaults = .standard) {
        var new = self
        new.age = age ?? Self.read(user, from: store)?.age
        store.set(try? JSONEncoder().encode(new), forKey: Self.key(user))
    }
}

/// The phone's word about newly noticed movements (`mezo-r36n9.587`): one per movement, by day only. Pure.
public struct MovementNotice: Equatable, Sendable {
    public static let title = "Mozgást észleltem"
    public let body: String

    /// Quiet before eight and from nine in the evening, like the app's other notifications.
    public static func mayRing(at now: Date, calendar: Calendar = .current) -> Bool {
        (8..<21).contains(calendar.component(.hour, from: now))
    }

    /// nil when every waiting movement was already told, or seen on Ma.
    public static func make(waiting: [DetectedMovement], told: [DateInterval], now: Date, calendar: Calendar = .current) -> MovementNotice? {
        guard mayRing(at: now, calendar: calendar), let latest = waiting.last,
              waiting.contains(where: { m in !told.contains { MovementDetector.explains($0, m.interval) } }) else { return nil }
        let when = latest.shownWhen(now: now, calendar: calendar)
        return MovementNotice(body: waiting.count == 1 ? "\(when.prefix(1).uppercased() + when.dropFirst()) között. Mi volt ez?"
                              : "\(waiting.count) mozgásod vár rád, a legutóbbi \(when) között. Mik voltak ezek?")
    }
}
