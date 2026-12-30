import Foundation
import Observation

/// Health's daily rows (90 days: the vitals judge the last 30, VO₂max looks further back) and the last 31 nights
/// (`mezo-r36n9.288.3`, `.288.7`). One read, kept for ten minutes; the last readings stay on screen when a read fails. Never runs at launch on its own: the Ma page asks.
@MainActor @Observable
public final class VitalsStore {
    public private(set) var readings: [VitalKind: VitalReading] = [:]
    /// VO₂max estimates of the last 90 days.
    public private(set) var vo2: [BodyMeasurement] = []
    /// Health's nights of the last month (asleep minutes by wake day); empty when sleep could not be read.
    public private(set) var nights: [NightMinutes] = []
    /// Wake day → the night's average pulse, read only when a day of the month has no resting pulse (a ring's nights).
    private var nightPulses: [String: Int] = [:]
    /// The local day the readings were made for.
    public private(set) var today: String = ""
    /// Health's daily rows as read (the last 90 days), so a past day can be judged too (`.288.15`).
    public private(set) var days: [DayTotals] = []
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

    public func load(force: Bool = false) async {
        guard let reader else { unavailable = readings.isEmpty; loaded = true; return }
        let now = clock()
        if !force, let lastRead, now.timeIntervalSince(lastRead) < 600 { return }
        guard !inFlight else { return }
        inFlight = true
        defer { inFlight = false }
        let start = calendar.date(byAdding: .day, value: -SparseKind.windowDays, to: calendar.startOfDay(for: now)) ?? now
        let sleepStart = calendar.date(byAdding: .day, value: -31, to: calendar.startOfDay(for: now)) ?? now
        let cal = calendar
        do {
            let days = try await reader.dayTotals(from: start, to: now, calendar: calendar)
            // sleep is a nicety on top: a failed sleep read keeps the vitals
            let samples = try? await reader.sleepSamples(from: sleepStart.addingTimeInterval(-12 * 3600), to: now)
            // a failed sleep read keeps the nights read before
            if let samples {
                let drafts = buildNightDrafts(samples, calendar: cal)
                nights = drafts.map { NightMinutes(date: $0.night.date, minutes: Int(($0.night.durationH * 60).rounded())) }
                let resting = Set(days.filter { $0.restingHr != nil }.map(\.date))
                if drafts.contains(where: { !resting.contains($0.night.date) }) { nightPulses = await Self.pulses(of: drafts, reader) }
            }
            today = Self.day(now, calendar)
            readings = vitalReadings(days, nightPulses: nightPulses, today: today)
            self.days = days
            vo2 = vo2Measurements(days)
            lastRead = now
            unavailable = false
        } catch {
            if readings.isEmpty { unavailable = true }
            lastRead = now   // a failed read waits like a good one; no retry on every appear
        }
        loaded = true
    }

    /// The readings as they stood on `day`: today's are the stored ones, a past day is judged against the 30 days before
    /// it from the rows already read (no new Health read).
    public func readings(on day: String) -> [VitalKind: VitalReading] {
        day == today || day.isEmpty ? readings : vitalReadings(days, nightPulses: nightPulses, today: day)
    }

    /// The same average over the asleep parts that `HealthSync` sends, so every page shows one number.
    private static func pulses(of drafts: [NightDraft], _ reader: HealthReader) async -> [String: Int] {
        await withTaskGroup(of: (String, Int?).self) { group in
            for d in drafts where !d.asleep.isEmpty {
                group.addTask { (d.night.date, (try? await reader.heartRate(during: d.asleep))?.avg.map { Int($0.rounded()) }) }
            }
            var out: [String: Int] = [:]
            for await (day, pulse) in group { if let pulse, pulse > 0 { out[day] = pulse } }
            return out
        }
    }

    static func day(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
