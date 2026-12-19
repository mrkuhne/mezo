import Foundation
import BoopAPI
import BoopCore

/// The new first run for a real person: every write goes through a path the app already uses. The profile as today's
/// first run saves it, the weight as today's first weigh-in logs it (never twice), the lifestyle and the goal through
/// the short setup's store (so page 12 shows the short setup's numbers), Health and the calendar through the Health
/// link at two separate moments, the notifications through the reminders' own centre, and the server's „onboarded"
/// mark only at the end.
@MainActor final class IndulasLive: IndulasDriver {
    private let client: Client
    private let testadatok: TestadatokStore
    private let link: HealthLink
    private let reminders: any ReminderCenter
    private let calendar: Calendar
    private let onUnauthorized: @MainActor () -> Void
    /// A weigh-in exists on the server (read by the door) or was logged here.
    private(set) var hasWeight: Bool
    /// The last three previews, so the plan page does not ask again for what the tempo page already has.
    private var previews: (key: String, value: [TDTempo: Result<EvadPreview, PlanFetchError>])?
    /// The lifestyle saved in this run: the server's energy numbers depend on it, so it is part of the previews' key.
    private var activity: TDActivity?

    init(client: Client, testadatok: TestadatokStore, link: HealthLink, reminders: any ReminderCenter = SystemReminderCenter(),
         hasWeight: Bool, calendar: Calendar = .current, onUnauthorized: @escaping @MainActor () -> Void) {
        self.client = client; self.testadatok = testadatok; self.link = link; self.reminders = reminders
        self.hasWeight = hasWeight; self.calendar = calendar; self.onUnauthorized = onUnauthorized
    }

    // MARK: Rólad

    func saveProfile(sex: String, birth: Date, heightCm: Int) async throws(IndulasProblem) {
        do {
            try await OnboardingModel(client: client, onFinished: {}).saveProfile(sex: sex, heightCm: Double(heightCm), birthDate: birth, calendar: calendar)
        } catch {
            throw problem(error)
        }
    }

    func logWeight(_ kg: Double) async throws(IndulasProblem) {
        guard !hasWeight else { return }
        let rounded = (kg * 10).rounded() / 10
        do {
            switch try await client.logWeight(body: .json(.init(date: indulasDay(.now, calendar), weightKg: rounded))) {
            case .created: hasWeight = true; previews = nil
            case .unauthorized: throw OnboardingError.unauthorized
            case .badRequest(let r): throw OnboardingError.field((try? r.body.json.first?.message) ?? "Ellenőrizd a súlyt.")
            default: throw OnboardingError.server
            }
        } catch {
            throw problem(error)
        }
    }

    func saveLifestyle(_ activity: TDActivity) async throws(IndulasProblem) {
        do throws(PlanFetchError) {
            try await testadatok.saveProfile(TDProfileEdit(activityLevel: activity.rawValue))
            self.activity = activity
        } catch {
            throw planProblem(error)
        }
    }

    // MARK: A célod

    private func load(_ trajectory: TDTrajectory, _ targetKg: Double) async -> [TDTempo: Result<EvadPreview, PlanFetchError>] {
        let key = indulasPreviewKey(trajectory: trajectory, targetKg: targetKg, activity: activity)
        if let previews, previews.key == key { return previews.value }
        let got = await testadatok.tempoPreviews(trajectory: trajectory.rawValue, targetKg: trajectory == .maintain ? nil : targetKg)
        previews = (key, got)
        return got
    }

    func offers(trajectory: TDTrajectory, targetKg: Double) async -> [IndulasTempoOffer] {
        guard hasWeight, trajectory != .maintain else { return [] }
        return indulasOffers(await load(trajectory, targetKg))
    }

    func plan(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, wake: Bool, anchor: Date) async throws(IndulasProblem) -> IndulasPlan? {
        guard hasWeight else { return nil }
        switch await load(trajectory, targetKg)[trajectory == .maintain ? .kozepes : tempo] {
        case .success(let p)?: return indulasPlan(p, wake: wake, anchor: anchor, calendar: calendar)
        case .failure(let e)?:
            previews = nil
            throw planProblem(e)
        case nil:
            previews = nil
            throw IndulasProblem(text: onboardingText(.server))
        }
    }

    func applyPlan(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, wake: Bool, anchor: Date) async throws(IndulasProblem) {
        let maintain = trajectory == .maintain
        let sleep = EvadSleepAnchor(anchor: wake ? "WAKE" : "BED", time: tdClockString(anchor))
        let change: (EvadDraft) -> EvadDraft = {
            tdGoalDraft(base: $0, trajectory: trajectory.rawValue, targetKg: maintain ? nil : targetKg, tempo: maintain ? nil : tempo, anchor: sleep)
        }
        // A stale preview (the season moved meanwhile) is applied once more on the fresh one; a second refusal is shown.
        for attempt in 0..<2 {
            do throws(TDGoalError) {
                try await testadatok.applyGoal(change)
                previews = nil
                return
            } catch {
                switch error {
                case .stale where attempt == 0: continue
                case .stale: throw IndulasProblem(text: "Közben változott valami, újraszámoltam. Nézd át az új számokat.")
                case .failed(let e): throw planProblem(e)
                }
            }
        }
    }

    // MARK: Az adataid

    func askHealth() async -> Bool { await link.requestHealth() }

    func runImport(_ report: @escaping @MainActor (IndulasImport) -> Void) async {
        let link = self.link
        let poll = Task { @MainActor in
            while !Task.isCancelled {
                report(indulasImport(link.sync.phase, finished: false))
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
        await link.syncNow()
        poll.cancel()
        if link.sync.phase == .failed(.unauthorized) { onUnauthorized() }
        report(indulasImport(link.sync.phase, totals: link.sync.totals))
    }

    /// The import window read back from Health (the import keeps nothing): 60 days of nights, day rows and workouts.
    func insights() async -> [IndulasInsight] {
        let reader = link.reader
        let now = Date()
        guard let start = calendar.date(byAdding: .day, value: -60, to: calendar.startOfDay(for: now)) else { return [] }
        do {
            let samples = try await reader.sleepSamples(from: start.addingTimeInterval(-12 * 3600), to: now)
            let totals = try await reader.dayTotals(from: start, to: now, calendar: calendar)
            let workouts = try await reader.workoutChanges(anchor: nil, from: start).added
            let nights = indulasNights(buildNights(samples, calendar: calendar))
            let days = indulasDays(totals, workouts: workouts, calendar: calendar)
            return indulasFindings(nights: nights, days: days, calendar: calendar).enumerated().map { indulasInsight($0.element, id: $0.offset + 1) }
        } catch {
            return []
        }
    }

    func askCalendar() async { await link.requestCalendar() }

    // MARK: Atlas

    func askNotifications() async { _ = await reminders.request() }

    func finish() async throws(IndulasProblem) {
        do {
            switch try await client.completeOnboarding() {
            case .noContent: return
            case .unauthorized: throw OnboardingError.unauthorized
            default: throw OnboardingError.server
            }
        } catch {
            throw problem(error)
        }
    }

    // MARK: Words

    private func problem(_ error: Error) -> IndulasProblem {
        let e: OnboardingError = (error as? OnboardingError) ?? (error is URLError ? .offline : .server)
        if e == .unauthorized { onUnauthorized() }
        return IndulasProblem(text: onboardingText(e))
    }

    private func planProblem(_ e: PlanFetchError) -> IndulasProblem {
        if e == .unauthorized { onUnauthorized() }
        return IndulasProblem(text: tdErrorText(e))
    }
}

// MARK: - The pure parts (tested in IndulasLiveTests)

/// The previews' cache key: the answers the server's numbers depend on.
func indulasPreviewKey(trajectory: TDTrajectory, targetKg: Double, activity: TDActivity?) -> String {
    "\(trajectory.rawValue)-\(targetKg)-\(activity?.rawValue ?? "-")"
}

func indulasDay(_ d: Date, _ calendar: Calendar) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

/// The tempo page's three rows from the short setup's previews; a failed preview is no row.
func indulasOffers(_ previews: [TDTempo: Result<EvadPreview, PlanFetchError>]) -> [IndulasTempoOffer] {
    TDTempo.allCases.compactMap { t in
        guard case .success(let p)? = previews[t] else { return nil }
        let after = p.after
        return IndulasTempoOffer(tempo: t, kgPerWeek: after.kgPerWeek.map(abs), kcal: after.trainDayKcal,
                                 arrives: after.targetDate.map { tdDateText($0, year: false) }, ok: after.paceVerdict != "aggressive")
    }
}

/// Page 12 from the preview: the short setup's energy numbers; bedtime and waking from the person's own anchor and the
/// sleep need (the preview was computed before the anchor was chosen).
func indulasPlan(_ p: EvadPreview, wake: Bool, anchor: Date, calendar: Calendar) -> IndulasPlan {
    let need = p.after.sleepNeedMin
    let other = calendar.date(byAdding: .minute, value: wake ? -need : need, to: anchor) ?? anchor
    func clock(_ d: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: d)
        return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    return IndulasPlan(trainDayKcal: p.after.trainDayKcal, restDayKcal: p.after.restDayKcal, sleepNeedMin: need,
                       bedtime: clock(wake ? other : anchor), wake: clock(wake ? anchor : other))
}

/// The Health sync's phase as the import page shows it. `finished` false = the run is still going, so an older
/// result left in the phase is not taken for this one.
func indulasImport(_ phase: HealthSync.Phase, finished: Bool = true, totals: HealthSync.Summary? = nil) -> IndulasImport {
    switch phase {
    case .running(let p): return IndulasImport(state: .running, fraction: p)
    case .done(let last) where finished:
        // a sync after an earlier one reads only what changed: the page counts everything synced so far
        let s = totals ?? last
        let state: IndulasImport.State = s.nights == 0 && s.days == 0 && s.workouts == 0 ? .empty : .done
        return IndulasImport(state: state, fraction: 1, nights: s.nights, days: s.days, workouts: s.workouts)
    case .failed where finished: return IndulasImport(state: .failed, fraction: 1)
    default: return IndulasImport(state: .running, fraction: 0.02)
    }
}

/// Health's built nights for the findings: the wake day, the minutes asleep, the bedtime on the clock.
func indulasNights(_ nights: [Components.Schemas.SleepNightIn]) -> [IndulasNight] {
    nights.compactMap { n in
        let p = n.bedtime.split(separator: ":").compactMap { Int($0) }
        guard p.count >= 2 else { return nil }
        return IndulasNight(day: n.date, minutes: Int((n.durationH * 60).rounded()), bedMinute: (p[0] * 60 + p[1]) % 1440)
    }
}

/// Health's day rows for the findings, with the days a workout started on marked as training days.
func indulasDays(_ totals: [DayTotals], workouts: [WorkoutSample], calendar: Calendar) -> [IndulasDayRow] {
    let trained = Set(workouts.map { indulasDay($0.start, calendar) })
    return totals.map { IndulasDayRow(day: $0.date, steps: $0.steps, restingHr: $0.restingHr, trained: trained.contains($0.date)) }
}
