import Foundation
import OSLog
import SwiftUI
import BoopCore

/// The Reggeli/Esti lánc reminders on the phone (spec §4.7): a family of one-time requests on a seven-day horizon,
/// rebuilt after every tick, on app open and in the background. They stand on their own (not in the hidden
/// Emlékeztetők family), like the daily loop's check-in nudges. A tap opens the room with that chain.
@MainActor
enum SzokasReminders {
    nonisolated static let idPrefix = "boop.szokas."
    nonisolated static let routePrefix = "boop://szokasok/"
    private static let log = Logger(subsystem: "io.mrkuhne.boop", category: "szokas-reminders")
    private static var inFlight: Task<Void, Never>?

    /// The chain a notification's route opens.
    nonisolated static func chainKey(route: String) -> String? {
        route.hasPrefix(routePrefix) ? String(route.dropFirst(routePrefix.count)) : nil
    }

    static func refresh(_ store: HabitStore, askPermission: Bool = false, center: ReminderCenter = SystemReminderCenter(),
                        now: Date = Date(), calendar: Calendar = .current) async {
        let chains = store.chains
        let settings = store.reminders
        let times = HabitReminders.times(wake: store.wake, bed: store.bed)
        let previous = inFlight
        let task = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            switch await center.status() {
            case .allowed: break
            case .denied: await clear(center); return
            case .notDetermined:
                guard askPermission, await center.request() else { return }
            }
            await clear(center)
            for p in HabitReminders.plan(chains: chains, settings: settings, times: times, now: now, calendar: calendar) {
                guard !Task.isCancelled else { return }
                let parts = p.day.split(separator: "-").compactMap { Int($0) }
                guard parts.count == 3 else { continue }
                do {
                    try await center.scheduleOnce(id: p.id, on: DateComponents(year: parts[0], month: parts[1], day: parts[2]),
                                                  hour: p.hour, minute: p.minute, title: p.title, body: p.body,
                                                  route: routePrefix + p.chainKey)
                } catch {
                    log.error("chain reminder not scheduled: \(String(describing: error), privacy: .public)")
                }
            }
            // a chain finished today no longer needs its delivered nudge in the notification centre
            let today = HabitStore.dayString(now)
            let done = chains.filter { c in !c.habits.contains { $0.isPending && $0.timing == .now } }
                .map { idPrefix + $0.key + "." + today }
            if !done.isEmpty { center.removeDelivered(ids: done) }
        }
        inFlight = task
        await task.value
    }

    static func clear(_ center: ReminderCenter = SystemReminderCenter()) async {
        for id in await center.pendingIds(withPrefix: idPrefix) { center.cancel(id: id) }
    }
}

/// Keeps the chain reminders in step app-wide: the chains' pending state, his settings, the Rutin times, the day and every
/// return to the app. Reads the wake/bed times from the Évad (Rutin) overview and the morning brief.
struct SzokasReminderTriggers: View {
    let store: HabitStore
    let morning: MorningStore?
    let evad: EvadStore?
    @Environment(\.scenePhase) private var scenePhase
    @State private var foregrounds = 0

    private struct Key: Hashable {
        let pending: [String]
        let settings: SzReminderSettings
        let wake: SzClock?
        let bed: SzClock?
        let day: String
        let foregrounds: Int
    }

    private var key: Key {
        Key(pending: store.chains.flatMap { c in c.habits.filter { $0.isPending && $0.timing == .now }.map { c.key + $0.key } }
                + store.chains.map { "\($0.key)\($0.isActive)\($0.habits.count)" },
            settings: store.reminders, wake: store.wake, bed: store.bed, day: store.todayKey, foregrounds: foregrounds)
    }

    var body: some View {
        Color.clear
            .onChange(of: scenePhase) { _, p in if p == .active { foregrounds += 1 } }
            .task(id: routine) { store.wake = routine.wake; store.bed = routine.bed }
            .task(id: key) {
                guard !store.chains.isEmpty else { return }
                await SzokasReminders.refresh(store)
            }
    }

    private struct Routine: Hashable { let wake: SzClock?; let bed: SzClock? }

    /// The Rutin's wake time (its sleep anchor, or bedtime + need) and bedtime (the Rutin, else the brief's target).
    private var routine: Routine {
        let sleep = evad?.overview?.pillars.sleep
        let bed = SzClock(hhmm: sleep?.bedtime) ?? SzClock(hhmm: morning?.brief?.day.bedtimeTarget)
        var wake: SzClock?
        if sleep?.anchor == "WAKE" { wake = SzClock(hhmm: sleep?.anchorTime) }
        else if let bed, let need = sleep?.needMin { wake = bed.adding(need) }
        return Routine(wake: wake, bed: bed)
    }
}
