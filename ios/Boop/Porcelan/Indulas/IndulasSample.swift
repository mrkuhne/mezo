import Foundation
import BoopCore
import BoopDesign

/// The flow on invented data: nothing is read from or written to an account, no system dialog opens. It is compiled
/// into every build, because the replay from Settings runs in the shipped app; the simulator stills and the tests
/// use it too. Every figure here is made up and belongs to nobody.
@MainActor final class IndulasSample: IndulasDriver {
    /// 0 = no waiting at all (stills and tests).
    private let pace: Double
    private var weighed = false
    private var weightKg = 75.0

    init(pace: Double = 1) { self.pace = pace }

    /// Stills only (`-indulasFail plan|importEmpty|importFailed|few|finish`): one state the invented data cannot reach.
    private var fail: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "indulasFail")
        #else
        nil
        #endif
    }
    private let down = IndulasProblem(text: "Nem érem el a szervert. Nézd meg a netet, és próbáld újra.")

    private func wait(_ seconds: Double) async {
        guard pace > 0 else { return }
        try? await Task.sleep(for: .seconds(seconds * pace))
    }

    func saveProfile(sex: String, birth: Date, heightCm: Int) async throws(IndulasProblem) { await wait(0.3) }
    func logWeight(_ kg: Double) async throws(IndulasProblem) { await wait(0.3); weighed = true; weightKg = kg }
    func saveLifestyle(_ activity: TDActivity) async throws(IndulasProblem) { await wait(0.2) }

    func offers(trajectory: TDTrajectory, targetKg: Double) async -> [IndulasTempoOffer] {
        await wait(0.4)
        guard trajectory != .maintain else { return [] }
        let cut = trajectory == .cut
        let rows: [(TDTempo, Double, Int, Int)] = cut
            ? [(.kimelet, 0.2, 2250, 25), (.kozepes, 0.4, 2050, 13), (.gyors, 0.6, 1850, 9)]
            : [(.kimelet, 0.1, 2650, 30), (.kozepes, 0.2, 2750, 15), (.gyors, 0.3, 2850, 10)]
        return rows.map { tempo, kg, kcal, weeks in
            let day = Calendar.current.date(byAdding: .weekOfYear, value: weeks, to: .now) ?? .now
            return IndulasTempoOffer(tempo: tempo, kgPerWeek: kg, kcal: kcal, arrives: tdDateText(day, year: false), ok: true)
        }
    }

    func plan(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, wake: Bool, anchor: Date) async throws(IndulasProblem) -> IndulasPlan? {
        await wait(0.5)
        if fail == "plan" { throw down }
        guard weighed else { return nil }
        let base: Int = switch trajectory { case .cut: 2050; case .maintain: 2450; case .bulk: 2750 }
        let pace: Int = switch tempo { case .kimelet: 200; case .kozepes: 0; case .gyors: -200 }
        let shift = trajectory == .maintain ? 0 : trajectory == .bulk ? -pace : pace
        let need = 465
        let other = Calendar.current.date(byAdding: .minute, value: wake ? -need : need, to: anchor) ?? anchor
        return IndulasPlan(trainDayKcal: base + shift, restDayKcal: base + shift - 250,
                           sleepNeedMin: need, bedtime: tdTime(wake ? other : anchor), wake: tdTime(wake ? anchor : other))
    }

    func applyPlan(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, wake: Bool, anchor: Date) async throws(IndulasProblem) { await wait(0.4) }

    func askHealth() async -> Bool { await wait(0.2); return true }

    func runImport(_ report: @escaping @MainActor (IndulasImport) -> Void) async {
        switch fail {
        case "importEmpty": report(IndulasImport(state: .empty, fraction: 1)); return
        case "importFailed": report(IndulasImport(state: .failed, fraction: 1)); return
        case "importRunning": report(IndulasImport(state: .running, fraction: 0.42, nights: 24, days: 25, workouts: 9)); return
        default: break
        }
        let steps = pace > 0 ? 24 : 1
        for i in 1...steps {
            await wait(0.11)
            let f = Double(i) / Double(steps)
            report(IndulasImport(state: i == steps ? .done : .running, fraction: f, nights: Int(58 * f), days: Int(60 * f), workouts: Int(23 * f)))
        }
    }

    func insights() async -> [IndulasInsight] {
        let few = fail == "few"
        return indulasFindings(nights: Array(IndulasSampleData.nights().prefix(few ? 9 : 99)), days: Array(IndulasSampleData.days().prefix(few ? 9 : 99)),
                               calendar: IndulasSampleData.calendar)
            .enumerated().map { indulasInsight($0.element, id: $0.offset + 1) }
    }

    func askCalendar() async { await wait(0.2) }
    func askNotifications() async { await wait(0.2) }
    func finish() async throws(IndulasProblem) {
        await wait(0.2)
        if fail == "finish" { throw down }
    }
}
