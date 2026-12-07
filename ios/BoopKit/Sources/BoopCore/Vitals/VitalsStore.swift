import Foundation
import Observation

/// The last 30 days of Health's daily rows, turned into vital readings (`mezo-r36n9.288.3`). One read, kept for
/// ten minutes; the last readings stay on screen when a read fails. Never runs at launch on its own: the Ma page asks.
@MainActor @Observable
public final class VitalsStore {
    public private(set) var readings: [VitalKind: VitalReading] = [:]
    /// The read failed and nothing was ever read (no Health permission, or Health unavailable).
    public private(set) var unavailable = false
    public private(set) var loaded = false

    @ObservationIgnored private let reader: HealthReader?
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private var lastRead: Date?
    @ObservationIgnored private var inFlight = false

    public init(reader: HealthReader?, calendar: Calendar = .current, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.reader = reader; self.calendar = calendar; self.clock = clock
    }

    public var watch: HealthWatch? { healthWatch(readings) }

    public func load(force: Bool = false) async {
        guard let reader else { unavailable = readings.isEmpty; loaded = true; return }
        let now = clock()
        if !force, let lastRead, now.timeIntervalSince(lastRead) < 600 { return }
        guard !inFlight else { return }
        inFlight = true
        defer { inFlight = false }
        let start = calendar.date(byAdding: .day, value: -30, to: calendar.startOfDay(for: now)) ?? now
        do {
            let days = try await reader.dayTotals(from: start, to: now, calendar: calendar)
            readings = vitalReadings(days, today: Self.day(now, calendar))
            lastRead = now
            unavailable = false
        } catch {
            if readings.isEmpty { unavailable = true }
            lastRead = now   // a failed read waits like a good one; no retry on every appear
        }
        loaded = true
    }

    static func day(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
