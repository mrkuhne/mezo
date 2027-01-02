import SwiftUI
import EventKit
import BoopCore
import BoopDesign

/// Switches on the session: splash, sign-in, offline, onboarding or the shell.
struct RootView: View {
    @Environment(Session.self) private var session
    @State private var link: HealthLink?
    @State private var morning: MorningStore?
    @State private var ritmus: RitmusEnvironment?
    @State private var food: FoodClient?
    @State private var train: TrainClient?
    /// The last-known-good read cache (B5): per user, beside the ledger and the outbox.
    @State private var cache: ServerCache?
    /// Where a workout in progress is kept — with the outbox, because it is his own unsent work.
    @State private var workoutFolder: URL?
    /// The Pénz area's data (L5): the area page and the cash capture read the same store.
    @State private var penz: PenzStore?
    /// mezo-r36n9.458: the credit counter, Keretem and the unlock sheet read this one store.
    @State private var credit: CreditStore?
    /// mezo-r36n9.458 Task 11: App Store purchases (shown only when the server says selling is live).
    @State private var purchaser: StorePurchaser?
    @State private var storeUpdates: Task<Void, Never>?
    /// The Levél area's data (mezo-r36n9.39): the morning post, the mailbox, the rules.
    @State private var level: LevelStore?
    /// The Évad page's data (B6, mezo-r36n9.16): the season overview, its cache and the season writes.
    @State private var evad: EvadStore?
    /// The Súly area's data (`mezo-r36n9.158`): the season's weight course, the trend, the weigh-ins, the body samples.
    @State private var suly: SulyStore?
    /// The Testadatok és célok page's data (`mezo-r36n9.288.29`): body data, the weight goal, the learned kcal base.
    @State private var testadatok: TestadatokStore?
    @State private var rutin: RutinHub?
    /// „Boop a napról” texts by day (`mezo-r36n9.327`).
    @State private var dayReviews: DayReviewStore?
    @State private var dayMessages: DayMessageStore?
    /// „Mit tud rólam Boop” (`mezo-r36n9.319`): facts, people, the portrait, use.
    @State private var tudas: TudasStore?
    @State private var aHeted: AHetedStore?
    /// The bell (`mezo-r36n9.460`): what waits on him, and its small per-account memory.
    @State private var csengo: CsengoModel?
    /// Boop szakértői (`mezo-r36n9.362`): the Ma row's cards and the page.
    @State private var szakertok: SzakertokStore?
    @State private var szokasok: HabitStore?
    @State private var learningPause: LearningPauseStore?
    /// The Sport area's data (`mezo-r36n9.203`): the week of gym + sport, tonight's sport, the hints.
    @State private var sport: SportStore?
    /// The vital readings of the new Ma page and score pages (`mezo-r36n9.288.3`).
    @State private var vitals: VitalsStore?
    /// The sleep page (`mezo-r36n9.595`): the nights, the evaluation, last night's pulse.
    @State private var night: NightStore?
    /// The day capacity's writes (B7, mezo-r36n9.17): his label of how an event felt.
    @State private var kapacitas: KapacitasClient?
    /// The season's load-vs-recovery read for the Évad page (B7 K2).
    @State private var kapacitasStore: KapacitasStore?
    @State private var mozgas: MovementStore?

    var body: some View {
        Group {
            #if DEBUG
            // Simulator review of the shared area-page kit: every block on one page, no sign-in needed.
            if let t = UserDefaults.standard.string(forKey: "previewTudas") {
                // „Mit tud rólam Boop” on fixtures (mezo-r36n9.319): `-previewTudas page|deck|review` (+ `-tudas empty|offline|error`).
                TudasPreviewRoot(state: t)
            } else if UserDefaults.standard.string(forKey: "previewRutin") != nil {
                RutinPreviewRoot()
            } else if let page = UserDefaults.standard.string(forKey: "previewWidgets") {
                // Every widget face and workout card state on one page (rebuild row 31): `home`, `states`, `live`, `lock`.
                PWidgetGallery(page: page)
            } else if let what = UserDefaults.standard.string(forKey: "previewLaunch") {
                // The launch and the no-server page in Porcelán (Zárás Z3): `-previewLaunch splash|offline`.
                Group { if what == "offline" { POffline() } else { PSplash() } }
                    .environment(\.pcFigureSex, UserDefaults.standard.string(forKey: "pcSex"))
            } else if UserDefaults.standard.bool(forKey: "previewWait") {
                // The shared waiting tile in every state (mezo-r36n9.526).
                PWaitGallery()
            } else if let what = UserDefaults.standard.string(forKey: "previewTobbi") {
                // The Aznapi mozgás page and Egyedi edzés list in every state (mezo-r36n9.421.75).
                PTobbiPreviewRoot(what: what)
            } else if let date = UserDefaults.standard.string(forKey: "previewNapiMozgas") {
                // The Aznapi mozgás page on fixtures (mezo-r36n9.326): `-previewNapiMozgas 2026-12-08`.
                NapiMozgasPreviewRoot(date: date)
            } else if UserDefaults.standard.bool(forKey: "previewKapacitas") {
                // The Átrendezés page and Minden hatása on fixtures (B7 K3): `-kapOpen atrendezes|hatas`.
                KapacitasPreviewRoot()
            } else if let kereso = UserDefaults.standard.string(forKey: "previewKereso") {
                // The shared exercise finder on fixtures (mezo-r36n9.372).
                FinderPreviewRoot(variant: kereso)
            } else if UserDefaults.standard.string(forKey: "previewMezo") != nil {
                // The Mezociklus tab, its pages and sheets on fixtures (mezo-r36n9.177).
                MezoPreviewRoot()
            } else if let egyedi = UserDefaults.standard.string(forKey: "previewEgyedi") {
                // The Egyedi edzés editor on fixtures (mezo-r36n9.352): `-previewEgyedi YES` a saved one, `uj` a new one.
                BlockBuilderPage(model: BlockBuilderModel(client: PlanPreview.client,
                                                          source: .custom(id: egyedi == "uj" ? nil : PlanPreviewTransport.customId)),
                                 initialMode: .napok, custom: .init(back: {}, onSaved: {}, onDeleted: {}), onClose: {})
            } else if UserDefaults.standard.bool(forKey: "previewBlokk") {
                // The block builder and the weekly review on fixtures (mezo-r36n9.83).
                PlanPreviewRoot()
            } else {
                shell
            }
            #else
            shell
            #endif
        }
        .environment(\.pcFigureSex, figureSex)
        .background { WidgetLookTriggers(sex: figureSex) }   // the widgets wear the same look (row 31)
    }

    /// The character is the user's mirror: the profile's sex field picks it, never a name or a photo. Set here, above the
    /// shell, so every sheet and cover sees it too.
    private var figureSex: String? {
        #if DEBUG
        if let s = UserDefaults.standard.string(forKey: "pcSex") { return s }
        #endif
        return testadatok?.profile?.sex
    }

    @ViewBuilder private var shell: some View {
        Group {
            switch session.state {
            case .loading: PSplash()
            case .signedOut: AuthFlow()
            case .offline: POffline()
            case .needsOnboarding(let me): OnboardingFlow(me: me)
            case .ready(let me):
                let _ = ReminderHub.activate(for: me.id) // before the Ma tree: BedtimeReminder reads the store at creation
                ShellView(me: me)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.state)
        .environment(link)
        .environment(morning)
        .environment(ritmus)
        .environment(\.foodClient, food)
        .environment(\.trainClient, train)
        .environment(\.planClient, session.planClient)
        .environment(\.serverCache, cache)
        .environment(\.workoutFolder, workoutFolder)
        .environment(penz)
        .environment(credit)
        .environment(purchaser)
        .environment(level)
        .environment(evad)
        .environment(suly)
        .environment(testadatok)
        .environment(rutin)
        .environment(dayReviews)
        .environment(dayMessages)
        .environment(tudas)
        .environment(aHeted)
        .environment(csengo)
        .environment(szakertok)
        .environment(szokasok)
        .environment(learningPause)
        .environment(sport)
        .environment(\.kapacitasClient, kapacitas)
        .environment(kapacitasStore)
        .environment(mozgas)
        .environment(vitals)
        .environment(night)
        .onChange(of: session.state, initial: true) { _, state in updateLink(state) }
        .background { if let link, case .ready = session.state { SyncTriggers(link: link) } }
        .background {
            if case .ready(let me) = session.state, let store = ReminderHub.store, let scheduler = ReminderHub.scheduler {
                ReminderTriggers(store: store, scheduler: scheduler).id(me.id)
            }
        }
        .background { if let ritmus, case .ready = session.state { RitmusTriggers(env: ritmus, morning: morning) } }
        .background { if let szokasok, SzokasokFeature.enabled, case .ready = session.state { SzokasReminderTriggers(store: szokasok, morning: morning, evad: evad) } }
        .background {
            if case .ready(let me) = session.state, let store = ReminderHub.store {
                WidgetTriggers(store: store, morning: morning).id(me.id)
            }
        }
        .background { if let ritmus, let penz, case .ready = session.state { PenzTriggers(env: ritmus, store: penz) } }
        .background { if let credit, case .ready = session.state { CreditTriggers(store: credit).environment(ritmus) } }
        .background { if let ritmus, let sport, case .ready = session.state { SportTriggers(env: ritmus, store: sport) } }
        .background {
            if let ritmus, let kapacitasStore, case .ready = session.state { KapacitasTriggers(env: ritmus, store: kapacitasStore) }
        }
        .background { if let ritmus, case .ready = session.state { PlanCardTriggers(env: ritmus, habits: szokasok, evad: evad) } }
        .background {
            // Évad is hidden (`mezo-r36n9.288.3`): its Sunday notification is not armed, and a pending one is removed
            if let evad, case .ready(let me) = session.state {
                if HiddenAreas.isHidden(HiddenArea.evad) { Color.clear.task { await WeeklyReviewReminder.signedOut(center: SystemReminderCenter()) } }
                else { WeeklyReviewTriggers(store: evad).id(me.id) }
            }
        }
    }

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
            Task { await WorkoutLiveActions.activities.endAll() }     // a workout card never outlives the account
            ritmus?.retire(); link = nil; morning = nil; ritmus = nil; food = nil; train = nil; cache = nil; workoutFolder = nil
            session.onWrite(nil)
            penz = nil; credit = nil; CreditPay.setRefresher(nil); purchaser = nil; storeUpdates?.cancel(); storeUpdates = nil; level = nil; evad = nil; suly = nil; testadatok = nil; rutin = nil; dayReviews = nil; dayMessages = nil; tudas?.clear(); tudas = nil; learningPause = nil; szakertok?.clear(); szakertok = nil; szokasok?.clear(); szokasok = nil; aHeted = nil; if let c = csengo { Task { await c.signOut() } }; csengo = nil; sport = nil; kapacitas = nil; kapacitasStore = nil; vitals = nil; night = nil; mozgas = nil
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
                let previewPenz = PenzStore(client: PenzPreview.client, cache: cache)
                penz = previewPenz
                let previewCredit = CreditStore(client: CreditPreview.client, cache: cache)
                credit = previewCredit
                CreditPay.setRefresher { await previewCredit.refresh() }
                purchaser = StorePurchaser(backend: CreditPreview.store, userId: me.id,
                                           post: { _ in CreditPreview.balance += 400 },
                                           refresh: { await previewCredit.refresh() })
                Task { await PenzPreview.primeCache(previewCache) }
                level = LevelStore(client: LevelPreview.client, cache: cache)
                Task { await LevelPreview.primeCache(previewCache) }
                evad = EvadStore(client: EvadPreviewFixtures.client, cache: cache)
                // the Rutin on review launches: demo wizard, fixture season, a scratch draft folder
                let previewDrafts = RutinDraftStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("rutin-preview"))
                if UserDefaults.standard.string(forKey: "rutinDraft") != "half" { previewDrafts.clear() }
                rutin = RutinHub(drafts: previewDrafts, evad: EvadPreviewFixtures.client) { draft in
                    RTModel(draft: draft, client: nil, body: nil, weights: nil, store: previewDrafts)
                }
                Task { await EvadPreviewFixtures.primeCache(previewCache) }
                suly = SulyPreview.store(cache: cache)
                // `-previewTestadatok empty` (+ `-evadState empty`): a new user with no profile, goal or learned week
                let tdRaw = RawJSONClient(transport: PreviewTransport(), baseURL: URL(string: "https://preview.invalid")!,
                                          token: { "preview" })
                testadatok = TestadatokStore(client: TestadatokClient(raw: tdRaw), evad: EvadPreviewFixtures.client, cache: cache)
                dayReviews = DayReviewStore(client: DayReviewClient(raw: tdRaw), cache: cache)
                // no phone copy: a review launch shows the state it asked for
                dayMessages = DayMessageStore(client: DayMessageClient(raw: tdRaw), cache: nil)
                tudas = TudasStore(client: TudasClient(raw: tdRaw), cache: cache)
                szakertok = SzakertokStore(client: SzakertokClient(raw: tdRaw), cache: cache, outbox: ritmus?.outbox)
                szokasok = HabitStore(client: nil, cache: cache,
                                      drafts: HabitDraftStore(directory: RitmusEnvironment.directories(for: me.id).outbox.deletingLastPathComponent()))
                Task { await SzokasokPreview.primeCache(previewCache) }
                aHeted = UserDefaults.standard.string(forKey: "previewAHeted") == nil ? nil : AHetedPreview.store(flagsURL: nil)
                csengo = CsengoModel(state: CsengoState(url: nil))
                learningPause = LearningPauseStore(client: LearningPauseClient(raw: tdRaw))
                Task { await SulyPreview.primeCache(previewCache) }
                sport = SportPreview.store(cache: cache)
                vitals = VitalsStore(reader: PreviewVitalsReader())
                night = NightStore(client: preview, reader: PreviewVitalsReader(), onUnauthorized: signOut)
                // B7 K3: the Átrendezés week answers from fixtures; the rest goes on to PreviewTransport
                kapacitas = KapacitasClient(raw: KapacitasPreview.raw)
                let previewKap = KapacitasStore(client: kapacitas, cache: cache, outbox: ritmus?.outbox)
                kapacitasStore = previewKap
                mozgas = MozgasPreview.store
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
            let liveCache = ServerCache(directory: RitmusEnvironment.directories(for: me.id).cache)
            cache = liveCache
            morning = MorningStore(client: session.client, cache: liveCache, onUnauthorized: signOut)
            ritmus = .live(client: session.client, health: HealthKitReader(), userId: me.id, train: liveTrain, raw: session.raw)
            // whatever is written past the queue (an edit, a delete, a card of the chat, a Health sync) is asked after
            session.onWrite { [weak live = ritmus] in Task { @MainActor in live?.days.wroteElsewhere() } }
            food = FoodClient(client: session.client, photos: session.photos)
            train = liveTrain
            penz = PenzStore(client: PenzClient(raw: session.raw), cache: cache)
            let creditClient = CreditClient(raw: session.raw)
            let liveCredit = CreditStore(client: creditClient, cache: cache)
            credit = liveCredit
            CreditPay.setRefresher { await liveCredit.refresh() }
            let livePurchaser = StorePurchaser(backend: StoreKitBackend(), userId: me.id,
                                               post: { jws in _ = try await creditClient.postAppleTransaction(jws) },
                                               refresh: { await liveCredit.refresh() })
            purchaser = livePurchaser
            // renewals, Ask to Buy and unfinished purchases arrive here; started off the launch path
            storeUpdates?.cancel()
            storeUpdates = StoreKitBackend.updates { p in await livePurchaser.deliver(p) }
            level = LevelStore(client: LevelClient(raw: session.raw), cache: cache)
            evad = EvadStore(client: EvadClient(raw: session.raw), cache: cache)
            suly = SulyStore(evad: EvadClient(raw: session.raw), client: SulyClient(raw: session.raw), health: HealthKitReader(), cache: cache)
            testadatok = TestadatokStore(client: TestadatokClient(raw: session.raw), evad: EvadClient(raw: session.raw), cache: cache)
            dayReviews = DayReviewStore(client: DayReviewClient(raw: session.raw), cache: cache)
            dayMessages = DayMessageStore(client: DayMessageClient(raw: session.raw), cache: cache)
            tudas = TudasStore(client: TudasClient(raw: session.raw), cache: cache)
            szakertok = SzakertokStore(client: SzakertokClient(raw: session.raw), cache: cache, outbox: ritmus?.outbox)
            szokasok = HabitStore(client: HabitClient(raw: session.raw), cache: cache, outbox: ritmus?.outbox,
                                  drafts: HabitDraftStore(directory: RitmusEnvironment.directories(for: me.id).outbox.deletingLastPathComponent()))
            aHeted = AHetedStore(client: AHetedClient(raw: session.raw), tudas: TudasClient(raw: session.raw), cache: cache,
                                 flagsURL: RitmusEnvironment.directories(for: me.id).outbox.deletingLastPathComponent()
                                     .appendingPathComponent("aheted-flags.json"))
            csengo = CsengoModel(state: CsengoState(url: RitmusEnvironment.directories(for: me.id).outbox
                .deletingLastPathComponent().appendingPathComponent("csengo.json")))
            learningPause = LearningPauseStore(client: LearningPauseClient(raw: session.raw))
            let rutinDrafts = RutinDraftStore(directory: RitmusEnvironment.directories(for: me.id).outbox.deletingLastPathComponent())
            let raw = session.raw, body = testadatok, liveFood = food
            rutin = RutinHub(drafts: rutinDrafts, evad: EvadClient(raw: raw)) { draft in
                RTModel(draft: draft, client: RutinClient(raw: raw), body: body, weights: SulyClient(raw: raw), store: rutinDrafts,
                        food: liveFood, evad: EvadClient(raw: raw))
            }
            sport = SportStore(client: SportClient(raw: session.raw), cache: cache)
            vitals = VitalsStore(reader: HealthKitReader())
            night = NightStore(client: session.client, reader: HealthKitReader(), cache: liveCache, onUnauthorized: signOut)
            kapacitas = KapacitasClient(raw: session.raw)
            let liveKap = KapacitasStore(client: kapacitas, cache: cache, outbox: ritmus?.outbox)
            kapacitasStore = liveKap
            mozgas = MovementStore(health: HealthKitReader(), answers: MovementAnswers(userId: me.id), clock: BoopClock.now) { day in
                try await liveTrain.dayMovement(date: day).blocks
            }
            Task { await liveKap.load() }
            workoutFolder = RitmusEnvironment.directories(for: me.id).outbox
            BackgroundSyncHost.ritmus = ritmus
            // A card left by a workout that is no longer on the phone (finished on another launch, file gone) is ended.
            if let folder = workoutFolder, !FileManager.default.fileExists(atPath: EdzesStore.sessionFile(in: folder).path) {
                Task { await WorkoutLiveActions.activities.endAll() }
            }
        }
        if case .ready = state { Task { await link?.syncIfStale() } }
    }
}

/// Keeps the user's own reminders armed: on open, on return to the foreground and on every edit (an edit may ask for the
/// alarm permission). The HealthKit wake does the same through `ReminderHub.scheduler`.
private struct ReminderTriggers: View {
    let store: ReminderStore
    let scheduler: ReminderScheduler
    @Environment(\.scenePhase) private var scenePhase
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
                let ask = shouldAskPermission(previous: seen, now: store.file.reminders)
                seen = store.file.reminders
                Task { await scheduler.refresh(askPermission: ask) }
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
                if phase == .active { Task { await link.syncIfStale() } }
                // The rest-end alarm sleeps while the app is open and wakes when it goes away (`.inactive` is a glance).
                if phase != .inactive { let fg = phase == .active; Task { await ReminderHub.restEnd?.foregroundChanged(fg) } }
            }
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
                Task { await link.calendarChanged() }
            }
    }
}

/// What re-plans the daily loop's reminders: the day's ledger, the bedtime target, a return to the foreground — and Boop's
/// built-in reminder settings, so a switch or a time changed on the Emlékeztetők page re-arms at once.
struct RitmusRefreshKey: Hashable {
    let done: [String]; let closed: Bool; let target: String?; let saved: Bool; let day: String; let foregrounds: Int
    let builtIn: BoopReminderSettings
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

    // saved = a check-in or the close is on the day: the moment the notification permission is first asked for
    private var plan: RitmusRefreshKey {
        let day = env.today
        let ledger = env.ledger.ledger(for: day)
        return RitmusRefreshKey(done: ledger.checkIns.map(\.slot).sorted(), closed: ledger.close != nil,
                                target: morning?.brief?.day.bedtimeTarget, saved: !ledger.checkIns.isEmpty || ledger.close != nil, day: day,
                                foregrounds: foregrounds, builtIn: ReminderHub.store?.file.builtIn ?? BoopReminderSettings())
    }

    var body: some View {
        let p = plan
        Color.clear
            .onAppear { env.flushOnTrigger() }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                env.flushOnTrigger()
                env.days.look()   // the night rewrote a text, the watch sent its day: the server knows more by now
                foregrounds += 1
            }
            .onDayChange(env.today, only: [.checkIn, .dayClose, .journal, .goal]) { await env.refreshDay(env.today) }
            .environment(env)
            .task(id: p) {
                await env.reminders.refresh(ledger: env.ledger, bedtimeTarget: p.target, askPermission: p.saved)
            }
    }
}

/// Pénz's upkeep, app-wide (L5 review): a cash expense queued, delivered or refused re-reads the outbox into the store,
/// and a delivery re-reads the server — whether or not the Pénz page is open. Without it an expense the
/// outbox delivered before the page was opened was neither pending nor among the transactions the store held, and the
/// Terv card never counted unsent cash.
private struct PenzTriggers: View {
    let env: RitmusEnvironment
    let store: PenzStore
    var body: some View {
        Color.clear
            .task { store.setPending(await env.outbox.queue) }
            .onChange(of: env.days.waiting([.money])) { Task { store.setPending(await env.outbox.queue) } }
            .onAnyDayChange([.money]) { store.setPending(await env.outbox.queue); await store.load(force: true) }
            .onChange(of: env.refused.count) { Task { store.setPending(await env.outbox.queue) } }
            .environment(env)
    }
}

/// A movement or its plan changed (`mezo-r36n9.581`): the sport week, its load and the body read again, whichever page
/// it was logged from.
private struct SportTriggers: View {
    let env: RitmusEnvironment
    let store: SportStore
    var body: some View {
        Color.clear.onAnyDayChange([.movement, .plan]) { await store.delivered() }.environment(env)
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
            .onAnyDayChange([.capacity, .plan]) { await store.outboxChanged() }
            .onChange(of: env.refused.count) { Task { await store.syncOutbox() } }
            .environment(env)
    }
}

/// The Sunday review's notification (`mezo-r36n9.196`): re-armed whenever the app comes forward and whenever the
/// season appears or goes — Sunday 18:00, only with a season and with notifications already allowed.
private struct WeeklyReviewTriggers: View {
    let store: EvadStore
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        Color.clear
            .onChange(of: scenePhase, initial: true) { _, phase in if phase == .active { arm() } }
            .onChange(of: store.overview == nil) { arm() }
            .onChange(of: store.empty) { arm() }
    }
    private func arm() {
        // unknown (not loaded yet, offline with no cache) is not "no season": only a known answer changes anything
        guard store.overview != nil || store.empty else { return }
        let hasSeason = store.overview != nil
        Task { await WeeklyReviewReminder(center: SystemReminderCenter(), log: weeklyReviewLog()).refresh(now: Date(), hasSeason: hasSeason) }
    }
}

/// A habit or a plan changed, by a card of the chat too (mezo-r36n9.414): the store of its area reads again. The week's
/// menu, list and experiment only when they were read before: a page that was never open loads by itself.
private struct PlanCardTriggers: View {
    let env: RitmusEnvironment
    let habits: HabitStore?
    let evad: EvadStore?
    var body: some View {
        Color.clear
            .onAnyDayChange([.habit]) { if SzokasokFeature.enabled { await habits?.refresh() } }
            .onAnyDayChange([.plan]) {
                guard let evad, evad.overview != nil else { return }
                await evad.menu.loadMenu(force: true)
                await evad.menu.loadList(force: true)
                await evad.experiments.load(force: true)
                await evad.load(force: true)
            }
            .environment(env)
    }
}
