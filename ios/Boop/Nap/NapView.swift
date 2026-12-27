import SwiftUI
import BoopCore
import BoopDesign

/// Nap · Mai. With the morning brief in hand it is the Mai hero (`MaiView`, S3); before that, the Napkelte page with a
/// still orb and the right state — not connected, syncing, learning (< 14 nights), no calendar, offline, ready — or,
/// when the brief did not arrive, a calm retry.
struct NapView: View {
    /// Opened from the home screen's ring with that area's room already on screen (nil = the plain page).
    var initialRoom: Hue? = nil
    /// The Nap room's tab to open on (Ma, or Napok — the old Napló place).
    var initialNapTab: NapTab = .ma
    /// The way back to the home screen's ring (nil = Ma is the place's own root).
    var onHome: (@MainActor @Sendable () -> Void)? = nil
    @Environment(\.openAccount) private var openAccount
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(Session.self) private var session
    @State private var connecting = false
    @State private var toast: String?
    @State private var motion = OrbMotion()
    /// The detail sheet behind a tapped Boop mondja phrase.
    @State private var sheet: DetailSheet?
    /// Boop's proposals, shared by Ma and the rooms.
    @State private var desk = ProposalDesk()
    /// B7 K3: the wall's Átrendezés card opens the page — presented here, at page level (boop-ios.md §9).
    @State private var atrendezes = false
    @Environment(KapacitasStore.self) private var kapacitas: KapacitasStore?
    @Environment(\.openDestination) private var openDestination

    /// What the wall's Átrendezés card calls (nil before sign-in: no store, no card action).
    private var atrendezesOpener: (@MainActor @Sendable () -> Void)? {
        guard kapacitas != nil else { return nil }
        return { atrendezes = true }
    }

    /// *Megbeszélem Boop-pal* on the Átrendezés page: close it, open Boop.
    private var askBoop: @MainActor @Sendable () -> Void {
        { atrendezes = false; openDestination(.chat) }
    }

    private var state: NapEmptyState { napEmptyState(link) }

    /// Simulator review (`-preview shell`) always shows the brief (the preview user is never connected), unless
    /// `-previewEmpty YES` asks for the empty states.
    private var forceBrief: Bool {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "preview") == "shell" { return !UserDefaults.standard.bool(forKey: "previewEmpty") }
        #endif
        return false
    }

    var body: some View {
        let s = state
        Group {
            switch napScreen(state: s, hasStore: morning != nil, hasBrief: morning?.brief != nil, loading: morning?.loading ?? false,
                             problem: morning?.problem, forceBrief: forceBrief) {
            case .mai:
                if let morning, let brief = morning.brief {
                    MaiView(brief: brief, initialRoom: initialRoom, onHome: onHome, initialNapTab: initialNapTab) { ctx in
                        cards(brief, morning, ctx)
                    } drill: { hue, ctx in
                        if hue == .fuel {
                            // Fuel's room is the food room (B4): its own tabs, its own data.
                            EtelRoom()
                        } else if hue == .mozgas {
                            // Mozgás's room is the training room (B5): the same shared page, fed by the training
                            // API rather than by the brief alone.
                            EdzesRoom()
                        } else if hue == .penz {
                            // Pénz's room has its own data (L5): the money API, not the brief.
                            PenzRoom()
                        } else if hue == .level {
                            // Levél's room has its own data (mezo-r36n9.39): the mail API, not the brief.
                            LevelRoom()
                        } else if hue == .evad {
                            // Évad's room (decision #132): Most · Hét · Terv · Kísérlet.
                            EvadRoom().pcNarrow()
                        } else if hue == .suly {
                            // Súly's room (mezo-r36n9.158): the season's weight course, the trend and the weigh-ins.
                            SulyRoom()
                        } else if hue == .sport {
                            // mezo-r36n9.203; the Porcelán face with the „Új kinézet" switch on (row 23, mezo-r36n9.421.21)
                            if PorcelanLook.on { PSportPage() } else { SportRoom() }
                        } else if hue == .alvas {
                            // Alvás's room in the new look (S6, mezo-r36n9.288.10); the hidden hues keep AreaRoom.
                            AlvasRoom(brief: morning.brief ?? brief, ctx: ctx) { sheet = DetailSheet($0) }
                        } else {
                            AreaRoom(hue: hue, brief: morning.brief ?? brief, store: morning, ctx: ctx, desk: desk) { sheet = DetailSheet($0) }
                        }
                    } sheets: { ctx in
                        // Read both flags here so the page re-renders when they flip (a plain binding passed down
                        // left presentations unpresented, see the connect cover below).
                        NapSheets(sheet: Binding(get: { [s = sheet] in s }, set: { sheet = $0 }),
                                  why: Binding(get: { [w = desk.why] in w }, set: { desk.why = $0 }),
                                  atrendezes: Binding(get: { [a = atrendezes] in a }, set: { atrendezes = $0 }),
                                  desk: desk, brief: morning.brief ?? brief, store: morning, ctx: ctx,
                                  kapacitas: kapacitas, ask: askBoop)
                    }
                }
            case .loading:
                page(s, copy: loadingCopy, offline: false) {}
            case .problem(let problem):
                page(s, copy: morningProblemCopy(problem), offline: problem == .offline) { Task { await morning?.load(date: Date()) } }
            case .empty(let e):
                page(e, copy: napCopy(e), offline: e == .offline) { act(e) }
            }
        }
        .nkToast($toast)
        .environment(\.openAtrendezes, atrendezesOpener)
        .onAppear { if sheet == nil { sheet = NapView.initialSheet } }
        // Read the flag here so the page re-renders when it flips (a binding passed down left the cover unpresented).
        .connectCover(link, isPresented: Binding(get: { [showing = connecting] in showing }, set: { connecting = $0 }))
        .onDisappear { motion.stop() }
        .onChange(of: link?.sync.phase) { old, new in
            if new == .failed(.unauthorized) { session.signOut() }
            // last night reached the server: fetch the brief again (the server regenerates when its inputs changed)
            if let new, reloadsBriefAfterSync(from: old, to: new) { Task { await morning?.load(date: Date()) } }
        }
    }

    /// Below the hero: the lens strip and the day's three phases, then the Health row (sync status and "refresh now"
    /// stay one scroll away, as on the empty states).
    @ViewBuilder private func cards(_ brief: Brief, _ store: MorningStore, _ ctx: MaiContext) -> some View {
        MaBelow(brief: brief, store: store, ctx: ctx, phase: DayPhase.at(ctx.now), desk: desk,
                onDrill: ctx.drill) { link in sheet = DetailSheet(link) }
        if let link { ConnectCard(link: link) { connecting = true }.padding(.top, 8) }
        Color.clear.frame(height: 90)
    }

    /// Simulator review: `-previewSheet sleep|heart|day` opens that sheet (`-previewDetent large` at the large detent).
    private static var initialSheet: DetailSheet? {
        #if DEBUG
        if let k = UserDefaults.standard.string(forKey: "previewSheet").flatMap(Brief.Link.init(rawValue:)) { return DetailSheet(k) }
        #endif
        return nil
    }

    /// Not connected, syncing, learning, offline, loading or a failed brief — in the new look (S6 `mezo-r36n9.288.10`):
    /// back and the account on the glass, a quiet lit head with a still ring holding the state's word, the words and
    /// the one action; the Health row and the calendar note below.
    @ViewBuilder private func page(_ s: NapEmptyState, copy: NapCopy, offline: Bool, onAction: @escaping () -> Void) -> some View {
        if PorcelanLook.on {
            // Every room this container hosts waits in the Porcelán frame (Edzés first, `mezo-r36n9.438`; all of
            // them since the Zárás, Z2).
            PRoomWaiting(tab: initialRoom == .mozgas ? .edzes : .ma, copy: copy, progress: s.syncFraction, offline: offline,
                         onHome: onHome == nil ? nil : { onHome?() }, onAction: onAction) {
                if let link { ConnectCard(link: link) { connecting = true } }
                if s == .noCalendar {
                    PRoomNote(symbol: "calendar", title: "A naptárad még üres nálam",
                              line: "Add hozzá a Google-fiókod az iPhone-on: Beállítások › Naptár › Fiókok, és onnan én is látom.")
                }
            }
        } else {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(spacing: 14) {
                    HStack {
                        if let onHome { VKRoundButton("chevron.left", label: "Vissza") { onHome() } }
                        Spacer()
                        VKRoundButton("person.crop.circle", label: "A fiókod", action: openAccount)
                    }
                    .padding(.top, 8)
                    ZStack {
                        VKRing(spec: VKRingSpec(value: s.syncFraction, hue: .neutral), size: 150, stroke: 12, sweeps: false)
                        VStack(spacing: 2) {
                            Text(copy.orb).font(.system(.largeTitle, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                                .monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
                            if let c = copy.orbCaption { Text(c).font(.footnote).foregroundStyle(VK.ink2) }
                        }
                        .frame(width: 110)
                    }
                    .opacity(offline ? 0.6 : 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel([copy.orb == "–" ? nil : copy.orb, copy.orbCaption].compactMap { $0 }.joined(separator: " "))
                    .accessibilityHidden(copy.orb == "–")
                    Text(vkSentence(copy.caps)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text(copy.title).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                        .minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                    Text(copy.sentence).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if let action = copy.action {
                        VKButton(action, action: onAction).frame(maxWidth: 280).padding(.top, 4)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 28)
                .frame(maxWidth: .infinity)
                .background { VKHeroPanel(tone: .nodata) }
                VStack(spacing: 12) {
                    if let link { ConnectCard(link: link) { connecting = true } }
                    if s == .noCalendar {
                        VKNote(icon: "calendar", title: "A naptárad még üres nálam",
                               line: "Add hozzá a Google-fiókod az iPhone-on: Beállítások › Naptár › Fiókok, és onnan én is látom.")
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkScheme()
        }
    }

    private func act(_ s: NapEmptyState) {
        switch s {
        case .notConnected: connecting = true
        case .offline, .syncFailed: Task { await link?.syncNow() }
        default: break
        }
    }
}


/// The morning's empty state from the Health link (shared by Nap and the Világos Ma page).
@MainActor func napEmptyState(_ link: HealthLink?) -> NapEmptyState {
        guard let link else { return .notConnected }
        var progress: Double?
        var online = true, failed = false
        switch link.sync.phase {
        case .running(let p): progress = p
        case .failed(.offline): online = false
        case .failed: failed = true
        default: break
        }
        let t = link.sync.totals ?? link.sync.lastSummary
        return .from(connected: link.connected, syncProgress: progress, nights: t?.nights ?? 0, calendarRows: t?.events ?? 0, online: online, syncFailed: failed)
}

/// The page-level sheets of Ma and its rooms (boop-ios.md §9): the detail sheet behind a Boop mondja phrase or a
/// room's detail row, and a proposal's "miért?" page. They hang outside the navigation stack, so they present over
/// Ma and over a pushed room alike.
private struct NapSheets: ViewModifier {
    @Binding var sheet: DetailSheet?
    @Binding var why: Proposal?
    @Binding var atrendezes: Bool
    let desk: ProposalDesk
    let brief: Brief
    let store: MorningStore
    let ctx: MaiContext
    let kapacitas: KapacitasStore?
    let ask: @MainActor @Sendable () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(item: $sheet) { kind in
                DetailSheetView(kind: kind, brief: store.brief ?? brief, store: store, ctx: ctx) { sheet = nil }
            }
            .sheet(item: $why) { p in
                ProposalWhySheet(proposal: p, desk: desk, brief: brief, store: store, ctx: ctx)
            }
            .navigationDestination(isPresented: $atrendezes) {
                AtrendezesPage(monday: kapacitasWallMonday(ctx.now), crumb: "Ma", close: { atrendezes = false }, ask: ask)
                    .environment(kapacitas)
                    .vkPage()
            }
            #if DEBUG
            .task {
                // Simulator review: `-previewWhy YES` opens the first proposal's "miért?" page.
                if UserDefaults.standard.bool(forKey: "previewWhy"), why == nil {
                    try? await Task.sleep(for: .seconds(1)); why = desk.pending(brief, now: ctx.now, conflictKept: store.conflictKept).first
                }
            }
            #endif
    }
}

/// Loads the brief of the device's day when the page appears and on every return to the foreground. Its own invisible
/// view, like the root's sync triggers: reading the scene phase on the page itself can stop presentations.
/// Loads the day's brief and keeps it fresh (on appear, on return to the foreground, and past midnight). It hangs on
/// the home screen, which is always on screen behind the Nap page.
struct MorningTriggers: View {
    let store: MorningStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    var body: some View {
        Color.clear
            .task { await store.load(date: Date()) }
            // A night typed by hand reached the server: the brief carries it now (`mezo-r36n9.334`).
            .onChange(of: ritmus?.sleepTick) { Task { await store.load(date: Date()) } }
            // A check-in reached the server: its answers are in the score now (`mezo-r36n9.288.21`).
            .onChange(of: ritmus?.checkInTick) { Task { await store.load(date: Date()) } }
            .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await store.load(date: Date()) } } }
            // left open past midnight: the new day's brief
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                Task { await store.load(date: Date()) }
            }
    }
}

/// What Nap · Mai shows.
enum NapScreen: Equatable { case mai, loading, problem(MorningProblem), empty(NapEmptyState) }

/// A brief replaces every state except "not connected" (a refresh, a failed sync or a lost network leave the morning on
/// screen; the Health row reports them). Without a brief: syncing / sync failed / offline keep their pages; otherwise
/// the page waits calmly for the first load (never the "Holnap reggel…" promise), or offers a retry after a problem.
func napScreen(state s: NapEmptyState, hasStore: Bool, hasBrief: Bool, loading: Bool, problem: MorningProblem?,
               forceBrief: Bool) -> NapScreen {
    guard hasStore, forceBrief || s != .notConnected else { return .empty(s) }
    if hasBrief { return .mai }
    switch s {
    case .syncing, .syncFailed, .offline: return .empty(s)
    default: break
    }
    if !loading, let problem { return .problem(problem) }
    return .loading      // in flight, or about to start (the load fires on appear)
}

/// A Health sync that finished and sent something: the brief may now know last night.
func reloadsBriefAfterSync(from old: HealthSync.Phase?, to new: HealthSync.Phase) -> Bool {
    guard case .running = old, case .done(let s) = new else { return false }
    return s.nights + s.days + s.workouts > 0
}

/// While the brief is being put together.
let loadingCopy = NapCopy(orb: "", orbCaption: nil, caps: "EGY PILLANAT", title: "Boop összerakja a reggeledet…",
                          sentence: "Átnézem az éjszakádat és a mai napodat, pár másodperc.", action: nil)

/// The words and the orb label for each state.
struct NapCopy: Equatable { let orb: String, orbCaption: String?, caps: String, title: String, sentence: String, action: String? }

func napCopy(_ s: NapEmptyState) -> NapCopy {
    switch s {
    case .notConnected:
        NapCopy(orb: "–", orbCaption: nil, caps: "MÉG ÜRES", title: "Még üres a napod",
                sentence: "Kösd össze az Egészséget és a naptárat, és holnap reggeltől én viszem a napodat.", action: "Összekötöm")
    case .syncing(let p):
        NapCopy(orb: "\(Int((p * 100).rounded())) %", orbCaption: "betöltve", caps: "BEHÚZOM", title: "Olvasom az elmúlt 60 napot",
                sentence: "Pár perc, közben használhatod a telefont.", action: nil)
    case .syncFailed:
        NapCopy(orb: "–", orbCaption: nil, caps: "MEGAKADTAM", title: "Nem sikerült frissíteni",
                sentence: "Az utolsó frissítés közben hibát kaptam. Amit eddig behúztam, megvan; próbáljuk újra.", action: "Újra próbálom")
    case .learning(let n):
        NapCopy(orb: "\(n)", orbCaption: "éjszaka", caps: "ISMERKEDÜNK", title: "Még ismerkedem a ritmusoddal",
                sentence: "Minden éjszakával pontosabb leszek. Ha hordod az órát, vagy beírod az alvásod, reggel már kapsz pontszámot.",
                action: nil)
    case .noCalendar:
        NapCopy(orb: "✓", orbCaption: nil, caps: "MAJDNEM KÉSZ", title: "Már csak a naptárad hiányzik",
                sentence: "Az alvásodat és a mozgásodat látom. A naptár nélkül nem tudom, mi fér bele a napodba.", action: nil)
    case .offline:
        NapCopy(orb: "–", orbCaption: nil, caps: "NINCS KAPCSOLAT", title: "Most nem érem el az adataidat",
                sentence: "Amit ma rögzítettél, megvan. Amint visszajön a net, frissítem a reggeledet.", action: "Újra próbálom")
    case .ready:
        NapCopy(orb: "✓", orbCaption: nil, caps: "KÉSZEN ÁLLOK", title: "Holnap reggel jön az első üzenetem",
                sentence: "Minden adatod megvan. Reggel elmondom, hogyan aludtál és mire lesz erőd.", action: nil)
    }
}

extension NapEmptyState {
    /// How far the empty page's still ring is filled: the backfill's progress, or the nights learned out of 14.
    var syncFraction: Double? {
        switch self {
        case .syncing(let p): p
        case .learning(let n): Double(n) / Double(NapEmptyState.nightsNeeded)
        default: nil
        }
    }
}
