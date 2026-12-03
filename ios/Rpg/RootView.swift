import SwiftUI
import EventKit
import RpgCore
import RpgDesign

/// Switches on the session: splash, sign-in, offline, onboarding or the shell.
struct RootView: View {
    @Environment(Session.self) private var session
    @State private var link: HealthLink?
    /// The valley's weather and sun (spec §4.1): his city, on the phone only. Not per user: it is the phone's place.
    @State private var weather = WeatherStore()
    @State private var morning: MorningStore?
    @State private var ritmus: RitmusEnvironment?
    @State private var food: FoodClient?
    @State private var train: TrainClient?
    /// The last-known-good read cache (B5): per user, beside the ledger and the outbox.
    @State private var cache: ServerCache?
    /// Where a workout in progress is kept — with the outbox, because it is his own unsent work.
    @State private var workoutFolder: URL?
    /// The Évad page's data (B6, mezo-r36n9.16): the season overview, its cache and the season writes.
    @State private var evad: EvadStore?
    /// The Súly area's data (`mezo-r36n9.158`): the season's weight course, the trend, the weigh-ins, the body samples.
    @State private var suly: SulyStore?
    /// The Sport area's data (`mezo-r36n9.203`): the week of gym + sport, tonight's sport, the hints.
    @State private var sport: SportStore?
    /// The day capacity's writes (B7, mezo-r36n9.17): his label of how an event felt.
    @State private var kapacitas: KapacitasClient?
    /// The season's load-vs-recovery read for the Évad page (B7 K2).
    @State private var kapacitasStore: KapacitasStore?

    var body: some View {
        Group {
            #if DEBUG
            // Simulator review of the shared area-page kit: every block on one page, no sign-in needed.
            if UserDefaults.standard.bool(forKey: "previewEvesTerv") {
                // The Éves terv on fixtures (mezo-r36n9.113).
                EvesTervPreviewRoot()
            } else if UserDefaults.standard.bool(forKey: "previewKapacitas") {
                // The Átrendezés page and Minden hatása on fixtures (B7 K3): `-kapOpen atrendezes|hatas`.
                KapacitasPreviewRoot()
            } else if UserDefaults.standard.string(forKey: "previewMezo") != nil {
                // The Mezociklus tab, its pages and sheets on fixtures (mezo-r36n9.177).
                MezoPreviewRoot()
            } else if UserDefaults.standard.bool(forKey: "previewBlokk") || UserDefaults.standard.bool(forKey: "previewUjBlokk") {
                // The block builder and the weekly review on fixtures (mezo-r36n9.83).
                PlanPreviewRoot()
            } else {
                shell
            }
            #else
            shell
            #endif
        }
    }

    @ViewBuilder private var shell: some View {
        Group {
            switch session.state {
            case .loading: Splash()
            case .signedOut: AuthFlow()
            case .offline: OfflineView()
            case .needsOnboarding(let me): OnboardingFlow(me: me)
            case .ready(let me):
                let _ = ReminderHub.activate(for: me.id) // before the Ma tree: BedtimeReminder reads the store at creation
                ShellView(me: me)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.state)
        .environment(link)
        .environment(weather)
        .environment(morning)
        .environment(ritmus)
        .environment(\.foodClient, food)
        .environment(\.trainClient, train)
        .environment(\.planClient, session.planClient)
        .environment(\.serverCache, cache)
        .environment(\.workoutFolder, workoutFolder)
        .environment(evad)
        .environment(suly)
        .environment(sport)
        .environment(\.kapacitasClient, kapacitas)
        .environment(kapacitasStore)
        .onChange(of: session.state, initial: true) { _, state in updateLink(state) }
        .background { if let link, case .ready = session.state { SyncTriggers(link: link) } }
        .background {
            if case .ready(let me) = session.state, let store = ReminderHub.store, let scheduler = ReminderHub.scheduler {
                ReminderTriggers(store: store, scheduler: scheduler).id(me.id)
            }
        }
        .background { if let ritmus, case .ready = session.state { RitmusTriggers(env: ritmus, morning: morning) } }
        .background {
            if case .ready(let me) = session.state, let store = ReminderHub.store {
                WidgetTriggers(store: store, morning: morning).id(me.id)
            }
        }
        .background {
            if let ritmus, let kapacitasStore, case .ready = session.state { KapacitasTriggers(env: ritmus, store: kapacitasStore) }
        }
        // RPG app: no weekly-review reminder — its page is outside the six areas (spec §4.4, #182).
    }

    static func endsWorkoutCards(_ state: Session.State) -> Bool { state == .signedOut }

    /// One Health link and one morning brief store per signed-in user; refreshed on open once the shell shows.
    private func updateLink(_ state: Session.State) {
        let me: Me?
        switch state {
        case .needsOnboarding(let m), .ready(let m): me = m
        default: me = nil
        }
        // The wall's waiting notifications belong to the account that made them.
        if let old = ritmus?.userKey, link?.userId != me?.id { WallNotifier.signedOut(userKey: old) }
        // His own reminders belong to the account too: only a real sign-out cancels them (not .loading/.offline); another user gets his own store.
        ReminderHub.apply(state)
        // Signed out, or another user: the old daily loop stops sending at once (its queue stays on disk for that user;
        // the session's client already carries another token, or none).
        guard let me else {
            session.storePhotos(in: nil)
            // A workout card never outlives the account — but only a real sign-out ends it: every cold launch passes
            // through .loading, and .offline is not a sign-out (mezo-r36n9.252).
            if Self.endsWorkoutCards(state) { Task { await WorkoutLiveActions.activities.endAll() } }
            ritmus?.retire(); link = nil; morning = nil; ritmus = nil; food = nil; train = nil; cache = nil; workoutFolder = nil
            evad = nil; suly = nil; sport = nil; kapacitas = nil; kapacitasStore = nil
            BackgroundSyncHost.ritmus = nil; return
        }
        if link?.userId != me.id {
            if link != nil { Task { await WorkoutLiveActions.activities.endAll() } }   // another account: the old card goes
            ritmus?.retire()
            // The food pictures' own folder next to the saved answers (`ServerCache` only reads its own folder's top level).
            session.storePhotos(in: RitmusEnvironment.directories(for: me.id).cache.appendingPathComponent("photos", isDirectory: true))
            let signOut: @MainActor () -> Void = { [session] in session.signOut() }
            #if DEBUG
            if UserDefaults.standard.string(forKey: "preview") != nil {
                let preview = makeClient(tokens: MemoryTokenStore("preview"), transport: PreviewTransport(), photos: session.photos)
                let previewTrain = TrainClient(client: preview)
                link = HealthLink(client: preview, userId: me.id)
                morning = MorningStore(client: preview, onUnauthorized: signOut)
                // One training client for the room AND the outbox sender: it is what remembers the server's
                // workout id, and the player's online calls read that memory.
                ritmus = .preview(client: preview, train: previewTrain)
                food = FoodClient(client: preview, photos: session.photos)
                train = previewTrain
                let previewCache = RitmusEnvironment.directories(for: me.id).cache
                cache = ServerCache(directory: previewCache)
                evad = EvadStore(client: EvadPreviewFixtures.client, cache: cache)
                Task { await EvadPreviewFixtures.primeCache(previewCache) }
                suly = SulyPreview.store(cache: cache)
                Task { await SulyPreview.primeCache(previewCache) }
                sport = SportPreview.store(cache: cache)
                // B7 K3: the Átrendezés week answers from fixtures; the rest goes on to PreviewTransport
                kapacitas = KapacitasClient(raw: KapacitasPreview.raw)
                let previewKap = KapacitasStore(client: kapacitas, cache: cache, outbox: ritmus?.outbox)
                kapacitasStore = previewKap
                Task { await previewKap.load() }
                let previewFolder = RitmusEnvironment.directories(for: me.id).outbox
                // A review launch starts the day over. The workout in progress is written to the user's own
                // folder, not to the preview's scratch root, so without this a workout left running on one
                // run sent the next one straight into the player — and the briefing could not be seen again.
                // `-previewKeepWorkout YES` keeps it, for a cold launch back into a running workout.
                if !UserDefaults.standard.bool(forKey: "previewKeepWorkout") {
                    try? FileManager.default.removeItem(at: previewFolder.appendingPathComponent("workout.json"))
                }
                workoutFolder = previewFolder
                BackgroundSyncHost.ritmus = ritmus
                return
            }
            #endif
            let liveTrain = TrainClient(client: session.client)
            link = HealthLink(client: session.client, userId: me.id)
            morning = MorningStore(client: session.client, onUnauthorized: signOut)
            ritmus = .live(client: session.client, health: HealthKitReader(), userId: me.id, train: liveTrain, raw: session.raw)
            food = FoodClient(client: session.client, photos: session.photos)
            train = liveTrain
            cache = ServerCache(directory: RitmusEnvironment.directories(for: me.id).cache)
            // housekeeping the cache always promised (mezo-r36n9.266): dated copies older than a month go, off the main path
            if let c = cache { Task(priority: .background) { await c.purge(olderThan: 30 * 86_400) } }
            evad = EvadStore(client: EvadClient(raw: session.raw), cache: cache)
            suly = SulyStore(evad: EvadClient(raw: session.raw), client: SulyClient(raw: session.raw), health: HealthKitReader(), cache: cache)
            sport = SportStore(client: SportClient(raw: session.raw), cache: cache)
            kapacitas = KapacitasClient(raw: session.raw)
            let liveKap = KapacitasStore(client: kapacitas, cache: cache, outbox: ritmus?.outbox)
            kapacitasStore = liveKap
            Task { await liveKap.load() }
            workoutFolder = RitmusEnvironment.directories(for: me.id).outbox
            BackgroundSyncHost.ritmus = ritmus
            // A card left by a workout that is no longer on the phone (finished on another launch, file gone) is ended.
            if let folder = workoutFolder, !FileManager.default.fileExists(atPath: EdzesStore.sessionFile(in: folder).path) {
                Task { await WorkoutLiveActions.activities.endAll() }
            }
        }
        // RPG app: no Health upload (spec §5.6) — Boop stays the uploader; the pages read what Boop sent.
    }
}

/// Keeps the user's own reminders armed: on open, on return to the foreground and on every edit (an edit may ask for the
/// alarm permission). The HealthKit wake does the same through `ReminderHub.scheduler`.
private struct ReminderTriggers: View {
    let store: ReminderStore
    let scheduler: ReminderScheduler
    @Environment(\.scenePhase) private var scenePhase
    /// The main switch (#173): turning it on arms his reminders now (and may ask for the alarm permission), turning it
    /// off takes the armed alarms down — not only on the next return to the app.
    @AppStorage(NotificationSwitch.key) private var switchOn = false
    /// The reminders as of the last change: a tick or a built-in setting never raises a permission prompt.
    @State private var seen: [Reminder]?
    var body: some View {
        Color.clear
            .task { seen = store.file.reminders; await scheduler.refresh(askPermission: false); await InstallExpiry.reschedule(center: SystemReminderCenter()) }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task { await scheduler.refresh(askPermission: false); await InstallExpiry.reschedule(center: SystemReminderCenter()) }
                }
            }
            .onChange(of: store.changes) {
                // RPG: with the main switch off nothing rings, so iOS is not asked (turning the switch on asks)
                let ask = NotificationSwitch.isOn() && shouldAskPermission(previous: seen, now: store.file.reminders)
                seen = store.file.reminders
                Task { await scheduler.refresh(askPermission: ask) }
            }
            .onChange(of: switchOn) { _, on in
                Task { await scheduler.refresh(askPermission: on); await InstallExpiry.reschedule(center: SystemReminderCenter()) }
            }
    }
}

/// Keeps the widgets' snapshot true (`mezo-r36n9.172`): the day's plan arriving or changing (a meal logged, the session
/// moved), every reminder edit or tick, and a return to the foreground or the background (a new day).
private struct WidgetTriggers: View {
    let store: ReminderStore
    let morning: MorningStore?
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        Color.clear
            .task(id: morning?.brief) { write() }
            .onChange(of: store.changes) { write() }
            .onChange(of: scenePhase) { _, phase in if phase != .inactive { write() } }
    }

    private func write() {
        if let brief = morning?.brief { WidgetSnapshotWriter.write(brief: brief, store: store) }
        else { WidgetSnapshotWriter.refreshReminders(store: store) }
    }
}

/// Refresh on return to the foreground (10-minute debounce) and on calendar changes. Kept in its own
/// invisible view: reading the scene phase on the root view itself stopped sheets and dialogs presenting.
private struct SyncTriggers: View {
    let link: HealthLink
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        Color.clear
            .onChange(of: scenePhase) { _, phase in
                // The rest-end alarm sleeps while the app is open and wakes when it goes away (`.inactive` is a glance).
                if phase != .inactive { let fg = phase == .active; Task { await ReminderHub.restEnd?.foregroundChanged(fg) } }
            }
    }
}

/// What re-plans the daily loop's reminders: the day's ledger, the bedtime target, a return to the foreground — and Boop's
/// built-in reminder settings, so a switch or a time changed on the Emlékeztetők page re-arms at once.
struct RitmusRefreshKey: Hashable {
    let done: [String]; let closed: Bool; let target: String?; let saved: Bool; let day: String; let foregrounds: Int
    let builtIn: BoopReminderSettings
    /// The RPG app's main notification switch (#173): turning it on re-plans at once.
    var switchOn = false
}

/// The daily loop's app-wide upkeep, in an invisible view for the same reason as `SyncTriggers`: on return to the
/// foreground the outbox is flushed (backoff ignored) and the reminders are re-planned; every ledger change (a check-in
/// or close saved here, or merged from the server), a new bedtime target or a new day re-plans them too. The first
/// saved check-in or close of a day is when the notification permission is asked for — never at launch.
private struct RitmusTriggers: View {
    let env: RitmusEnvironment
    let morning: MorningStore?
    @Environment(\.scenePhase) private var scenePhase
    @State private var foregrounds = 0
    @AppStorage(NotificationSwitch.key) private var switchOn = false

    // saved = a check-in or the close is on the day: the moment the notification permission is first asked for
    private var plan: RitmusRefreshKey {
        let day = env.today
        let ledger = env.ledger.ledger(for: day)
        return RitmusRefreshKey(done: ledger.checkIns.map(\.slot).sorted(), closed: ledger.close != nil,
                                target: morning?.brief?.day.bedtimeTarget, saved: !ledger.checkIns.isEmpty || ledger.close != nil, day: day,
                                foregrounds: foregrounds, builtIn: ReminderHub.store?.file.builtIn ?? BoopReminderSettings(),
                                switchOn: switchOn)
    }

    var body: some View {
        let p = plan
        Color.clear
            .onAppear { env.flushOnTrigger() }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                env.flushOnTrigger()
                foregrounds += 1
            }
            .task(id: p) {
                // with the switch off nothing would ring, so iOS is not asked either (turning it on asks, in its row)
                await env.reminders.refresh(ledger: env.ledger, bedtimeTarget: p.target, askPermission: p.saved && p.switchOn)
            }
    }
}


/// The Átrendezés upkeep (B7 K3): a queued accept delivered, or refused on replay, re-reads the outbox and the weeks
/// on screen — whether or not the page is open.
private struct KapacitasTriggers: View {
    let env: RitmusEnvironment
    let store: KapacitasStore
    var body: some View {
        Color.clear
            .task { await store.syncOutbox() }
            .onChange(of: env.kapacitasTick) { Task { await store.outboxChanged() } }
            .onChange(of: env.refused.count) { Task { await store.syncOutbox() } }
    }
}


private struct Splash: View {
    var body: some View {
        ZStack {
            NKGround(hue: .forma)
            StillOrb(palette: Hue.forma.orb, size: 96, level: 0.8)
        }
        .preferredColorScheme(.dark)
    }
}

private struct OfflineView: View {
    @Environment(Session.self) private var session
    var body: some View {
        NKSkyScreen(hue: .alvas, onBack: nil) {
            VStack(spacing: 14) {
                Spacer(minLength: 220)
                StillOrb(palette: Hue.alvas.orb, size: 110, level: 0.3).saturation(0.3)
                Text("Nem érem el a szervert.").nkFont(32, design: .serif).foregroundStyle(.white).multilineTextAlignment(.center).padding(.top, 10)
                Text("A belépésed megvan, csak most nem jön válasz. Nézd meg a netet, és próbáld újra.")
                    .nkFont(15.5).foregroundStyle(.white.opacity(0.75)).multilineTextAlignment(.center)
                NKPill("Újra próbálom") { Task { await session.retry() } }.padding(.top, 14)
            }
        }
    }
}
