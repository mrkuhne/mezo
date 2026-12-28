import Foundation

/// „Mai számok" of the Napló tab (spec §5.5, §8, `mezo-r36n9.288.5`), computed on the phone. Every value is nil when
/// the day has no data for it — the screen shows „–", never 0.
public struct NaploNumbers: Equatable, Sendable {
    /// How a value compares with his own normal: better, worse, or no significant change.
    public enum Tone: Equatable, Sendable { case better, worse, neutral }

    public struct Stress: Equatable, Sendable {
        /// The check-in STRESS answer, 1–10, higher = worse.
        public let value: Int
        public let tone: Tone
        /// His average over the days before (nil = not enough days to compare).
        public let baseline: Double?
    }

    /// The day's food score, 0–100 (the same number as Ma's Kaja card).
    public let kaja: Int?
    public let stress: Stress?
    /// Minutes of the finished gym workout.
    public let edzes: Int?
    /// Minutes of the finished sport sessions (running, volleyball, any sport).
    public let kardio: Int?
    public let steps: Int?
    public let stepsGoal: Int

    /// Days of history the stress colour needs before it compares at all.
    public static let minBaselineDays = 3
    /// The distance from his average that counts as a real change.
    public static let stressBand = 2.0

    public init(kaja: Int?, stressToday: Int?, stressHistory: [Int], gymMinutes: Int?, sportMinutes: [Int],
                steps: Int?, stepsGoal: Int) {
        self.kaja = kaja
        self.stress = stressToday.map { v in
            guard stressHistory.count >= Self.minBaselineDays else { return Stress(value: v, tone: .neutral, baseline: nil) }
            let avg = Double(stressHistory.reduce(0, +)) / Double(stressHistory.count)
            // higher = worse: above his band is worse, below it is better
            let tone: Tone = Double(v) >= avg + Self.stressBand ? .worse : (Double(v) <= avg - Self.stressBand ? .better : .neutral)
            return Stress(value: v, tone: tone, baseline: avg)
        }
        self.edzes = gymMinutes.flatMap { $0 > 0 ? $0 : nil }
        let sport = sportMinutes.filter { $0 > 0 }
        self.kardio = sport.isEmpty ? nil : sport.reduce(0, +)
        self.steps = steps
        self.stepsGoal = stepsGoal
    }

    /// The latest STRESS answer among a day's check-ins (nil = no check-in answered it that day).
    public static func latestStress(_ checkIns: [LedgerCheckIn]) -> Int? {
        checkIns.sorted { $0.capturedAt > $1.capturedAt }.lazy.compactMap { $0.values["stress"] }.first
    }

    /// The finished gym workout's minutes from the day brief (its own count when it has one, else the planned length).
    public static func gymMinutes(_ session: Brief.Session?) -> Int? {
        guard let s = session, s.done else { return nil }
        return s.doneMinutes ?? s.minutes
    }

    /// The finished sport sessions' minutes from the day brief.
    public static func sportMinutes(_ sport: [Brief.Sport]) -> [Int] {
        sport.filter(\.done).compactMap { $0.doneMinutes ?? $0.minutes }
    }

    /// The day's finished sports by name, once each and in the day's order, for the Sport row (`mezo-r36n9.581`); their
    /// minutes are the Kardió row's.
    public static func sportNames(_ sport: [Brief.Sport]) -> [String] {
        sport.filter(\.done).sorted { $0.time < $1.time }.map { SportKind(wire: $0.sport).name }
            .reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }
}
