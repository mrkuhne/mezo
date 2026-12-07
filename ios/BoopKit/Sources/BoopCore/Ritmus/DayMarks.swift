import Foundation
import OSLog

/// Napi jelölők (`mezo-r36n9.288.5`): the Napló tab's per-day counters. The raw values are the server's kinds.
public enum DayMarkKind: String, Codable, CaseIterable, Sendable {
    case caffeine = "CAFFEINE"
    case alcohol = "ALCOHOL"
}

/// `dayMarker`: one day's whole count of one kind — `PUT /api/day-markers/{day}/{kind}`. The phone always sends the
/// whole count, so a resend, or two queued writes of the same day and kind, end in the last one (last write wins).
public struct DayMarkerPayload: Codable, Equatable, Sendable {
    public let day: String
    public let kind: DayMarkKind
    public let count: Int
    public init(day: String, kind: DayMarkKind, count: Int) { self.day = day; self.kind = kind; self.count = count }

    public static let maxCount = 30

    public func item(capturedAt: Date) -> OutboxItem {
        OutboxItem(kind: .dayMarker, date: day, capturedAt: capturedAt, payload: RitmusPayload.encode(self))
    }
}

/// The phone's copy of the day markers, per user (`<folder>/day-marks.json`): what a tap set shows at once and
/// offline. A server read replaces every day/kind the outbox no longer holds a write for; a day/kind never set is
/// absent (never zero). Days older than 45 are pruned on write.
public final class DayMarksStore: @unchecked Sendable {
    private let fileURL: URL
    private let lock = NSLock()
    private var days: [String: [String: Int]]
    private static let log = Logger(subsystem: "hu.mezo.boop", category: "DayMarksStore")
    static let keepDays = 45

    public init(fileURL: URL) {
        self.fileURL = fileURL
        days = (try? Data(contentsOf: fileURL)).flatMap { try? JSONDecoder().decode([String: [String: Int]].self, from: $0) } ?? [:]
    }

    /// The day's counts; a kind never set that day is absent.
    public func counts(day: String) -> [DayMarkKind: Int] {
        lock.withLock {
            var out: [DayMarkKind: Int] = [:]
            for (k, v) in days[day] ?? [:] { if let kind = DayMarkKind(rawValue: k) { out[kind] = v } }
            return out
        }
    }

    /// A tap: the day's whole count of `kind` (clamped to 0...30).
    public func set(day: String, kind: DayMarkKind, count: Int) {
        lock.withLock {
            var d = days[day] ?? [:]
            d[kind.rawValue] = min(max(count, 0), DayMarkerPayload.maxCount)
            days[day] = d
            write(around: day)
        }
    }

    /// Forgets the day's count of `kind` (a write that could not be kept, on a day/kind never set before).
    public func clear(day: String, kind: DayMarkKind) {
        lock.withLock {
            var d = days[day] ?? [:]
            d[kind.rawValue] = nil
            days[day] = d.isEmpty ? nil : d
            write(around: day)
        }
    }

    /// The server's markers for `dayList` merged in: every day/kind for which `pending` answers false takes the server's
    /// value (absent on the server = absent here); a pending one keeps the phone's.
    public func merge(server: [DayMarkerPayload], days dayList: [String], pending: Set<String>) {
        lock.withLock {
            var byDay: [String: [String: Int]] = [:]
            for m in server { byDay[m.day, default: [:]][m.kind.rawValue] = m.count }
            for day in dayList {
                var d = days[day] ?? [:]
                for kind in DayMarkKind.allCases where !pending.contains(Self.key(day, kind)) {
                    d[kind.rawValue] = byDay[day]?[kind.rawValue]
                }
                days[day] = d.isEmpty ? nil : d
            }
            if let last = dayList.max() { write(around: last) }
        }
    }

    /// The `pending` key of one day/kind.
    public static func key(_ day: String, _ kind: DayMarkKind) -> String { "\(day)|\(kind.rawValue)" }

    /// The keys of the day markers still waiting in an outbox queue.
    public static func pendingKeys(_ queue: [OutboxItem]) -> Set<String> {
        Set(queue.compactMap { item in
            guard item.kind == .dayMarker, let p = RitmusPayload.decode(DayMarkerPayload.self, from: item.payload) else { return nil }
            return key(p.day, p.kind)
        })
    }

    private func write(around day: String) {
        prune(around: day)
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let enc = JSONEncoder()
            enc.outputFormatting = [.sortedKeys]
            let data = try enc.encode(days)
            #if os(iOS)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try data.write(to: fileURL, options: [.atomic])
            #endif
        } catch {
            Self.log.error("could not write day-marks: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func prune(around day: String) {
        guard let cutoff = Self.shift(day, by: -Self.keepDays) else { return }
        days = days.filter { key, _ in key.count == 10 && key >= cutoff }
    }

    /// `yyyy-MM-dd` moved by `by` days (UTC calendar, so no daylight-saving edge).
    static func shift(_ day: String, by: Int) -> String? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])),
              let s = cal.date(byAdding: .day, value: by, to: d) else { return nil }
        let c = cal.dateComponents([.year, .month, .day], from: s)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
