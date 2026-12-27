import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán, the final look (owner 2026-12-18, #263), behind a switch until every area is rebuilt (#264):
// the look switch and the five-tab shell. Creative direction: docs/superpowers/research/atlas-porcelan/01-kreativ-irany.md.

/// The look switch as the app's screens ask it: the stored „Új kinézet" setting, off by default (`PCLook`).
enum PorcelanLook {
    static var on: Bool { PCLook.on }
}

/// The shell `ShellView` hosts: Porcelán's with the switch on, the shipping one otherwise. It reads the stored value,
/// so flipping the row in Settings rebuilds the shell at once (a fresh identity: no page keeps a half-old state).
struct ShellFace: View {
    @AppStorage(PCLook.key) private var stored = false
    var body: some View {
        Group {
            if stored && PorcelanLook.on {
                PorcelanShell()
                    #if DEBUG
                    // `-pcStill YES`: review stills on an overloaded Mac, where the simulator hands the app almost no
                    // frames and every animation would freeze on its first frame. State changes apply at once.
                    .transaction { t in if PorcelanStill.on { t.animation = nil; t.disablesAnimations = true } }
                    #endif
            } else { VilagosShell() }
        }
        .id(stored)
    }
}

#if DEBUG
enum PorcelanStill {
    static let on = UserDefaults.standard.bool(forKey: "pcStill")
}
#endif

private struct PCTabRootKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// The page is a main page of the Porcelán shell (not pushed): it draws the shared header and no back button.
    var pcTabRoot: Bool {
        get { self[PCTabRootKey.self] }
        set { self[PCTabRootKey.self] = newValue }
    }
}

extension VKTab {
    /// The Porcelán page an old four-tab value means.
    var pc: PCTab {
        switch self {
        case .ma: .ma
        case .naplo: .naplo
        case .edzes: .edzes
        case .test: .test
        }
    }
}

/// **The Porcelán shell**: five equal main pages — Ma · Étel · Napló · Edzés · Test — each with its own navigation
/// stack, under one floating bar (`PCNavBar`) that also carries the Atlas entry and the „+". Scrolling a page down
/// folds the bar into the active page's icon and the „Kérdezz Atlastól" field. Everything a page pushes is the
/// existing `ShellPage` set, so no route of the shipping shell is lost; `ShellView` still owns every sheet and cover.
struct PorcelanShell: View {
    @SceneStorage("ptab") private var tabRaw = PCTab.ma.rawValue
    @State private var paths: [PCTab: [ShellPage]] = [:]
    /// A page is mounted the first time it is opened, then kept (its scroll place and state stay).
    @State private var visited: Set<PCTab> = [.ma]
    @State private var launched = false
    /// Each page has its own copy of the bar's state and of the shared day: the page in view moves at once, the hidden
    /// ones follow when it has come to rest (`followDay`). Moving all five together cost two thirds of the frames.
    @State private var chromes = Dictionary(uniqueKeysWithValues: PCTab.allCases.map { ($0, PCChromeState()) })
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// The bell (`mezo-r36n9.460`) in every page's header, and the stores its to-dos read (A2, `mezo-r36n9.421.4`).
    @Environment(CsengoModel.self) private var csengo: CsengoModel?
    @Environment(EvadStore.self) private var evad: EvadStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @State private var bellOpen = false
    /// The screen a bell card asked for: opened once the sheet is down.
    @State private var bellScreen: String?
    /// The credit counter (`mezo-r36n9.458`) on Ma and Napló, and its door to Keretem.
    @Environment(CreditStore.self) private var credit: CreditStore?
    @State private var keretemOpen = false

    private var tab: PCTab { PCTab(rawValue: tabRaw) ?? .ma }
    private var chrome: PCChromeState { chromes[tab] ?? chromes[.ma]! }
    private var pushed: Bool { !(paths[tab] ?? []).isEmpty }
    /// The bar is out of the way: a pushed page, or a page of the tab with its own foot of buttons (`pcOwnFoot`).
    private var barAway: Bool { pushed || !chrome.footed.isEmpty }

    private func path(_ t: PCTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            tab.skin.ground.ignoresSafeArea()
            ForEach(PCTab.allCases) { t in
                if visited.contains(t) {
                    NavigationStack(path: path(t)) {
                        tabPage(t)
                            .environment(\.pcTabRoot, true)
                            // the header's doors belong to the main page only: a page pushed over it draws its own head
                            .environment(\.pcBell, headerBell)
                            .environment(\.pcCredit, t == .ma || t == .naplo ? headerCredit : nil)
                            .toolbar(.hidden, for: .navigationBar)
                            .navigationDestination(for: ShellPage.self) { p in
                                shellPage(p).vkZoomPage(p).vkPage()
                            }
                    }
                    .environment(chromes[t])
                    .environment(\.pcSkin, t.skin)   // sub-pages and sheets keep the page's hue
                    .pcWidePage()                    // cards run the full width on a page and on what it pushes (`PCWide`)
                    .vkZoomScope(zoom)
                    .opacity(t == tab ? 1 : 0)
                    .offset(x: t == tab || reduceMotion ? 0 : (t.index < tab.index ? -32 : 32))
                    .allowsHitTesting(t == tab)
                    .accessibilityHidden(t != tab)
                    .zIndex(t == tab ? 1 : 0)
                }
            }
            if !barAway {
                PCBarFloor(skin: tab.skin, tall: !chrome.folded)
                    .animation(reduceMotion ? PCMotion.fade : PCMotion.fold, value: chrome.folded)
                    .overlay(alignment: .bottom) {
                        PCNavBar(selected: tab, folded: chrome.folded,
                                 onSelect: { t in if t == tab { paths[t] = [] } else { select(t) } },
                                 onUnfold: { chrome.folded = false },
                                 onAsk: { open(.chat) },
                                 onPlus: { openCapture() })
                            .padding(.bottom, 6)
                    }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
                    .zIndex(2)
            }
        }
        .ignoresSafeArea(.keyboard)
        .environment(\.openBell, { bellOpen = true })   // an old-look page's own bell opens the same sheet
        .sheet(isPresented: $bellOpen, onDismiss: {
            if let s = bellScreen { bellScreen = nil; openScreen(s) }
        }) {
            if let csengo {
                PCsengoSheet(model: csengo) { screen in bellScreen = screen; bellOpen = false }
                    .pcSheetStyle([.large])
            }
        }
        .sheet(isPresented: $keretemOpen) { if let credit { KeretemSheet(store: credit) } }
        .task { await loadForBell() }
        .task(id: bellKey) { await refreshBell() }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refreshBell() } } }
        .onChange(of: bellOpen) { _, open in if open { Task { await refreshBell() } } }
        .task(id: testadatok != nil) { await testadatok?.loadProfile() }
        .task(id: chrome.day) { await followDay() }
        .task(id: tabRaw) { await mount() }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: tabRaw)
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: barAway)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { if let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout": the player lives on the Edzés page
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        .onAppear { if UserDefaults.standard.bool(forKey: "previewBell") { bellOpen = true } }
        .onAppear { if UserDefaults.standard.bool(forKey: "previewKeretem") { keretemOpen = true } }
        #endif
    }

    // MARK: - The header's doors

    /// The bell for every page's header (as the old head: shown with 0 until the bell's model is there).
    private var headerBell: PCHeaderBell {
        PCHeaderBell(count: csengo?.count ?? 0) { bellOpen = true }
    }

    /// The credit counter: only once the balance is known, as on the old head.
    private var headerCredit: PCHeaderCredit? {
        guard let credit, credit.overview != nil else { return nil }
        return PCHeaderCredit(tenths: credit.balanceTenths) { keretemOpen = true }
    }

    /// What the bell's to-dos read (the old shell's rule): a change to any of them recomputes the bell.
    private var bellKey: String {
        let ledger = ritmus.map { $0.ledger.ledger(for: $0.today) }
        return [evad?.overview?.menu?.status ?? "-", evad?.overview?.menu?.weekStart ?? "-",
                "\(aHetedStore?.cardOpen ?? false)", "\(ledger?.checkIns.count ?? -1)", "\(ledger?.close != nil)",
                "\(suly?.snapshot?.logs.count ?? -1)", "\(testadatok?.card?.minWeighInDays ?? 0)", "\(ritmus?.weightTick ?? 0)", tabRaw].joined(separator: "|")
    }

    private func refreshBell() async {
        await csengo?.refresh(evad: evad, aHeted: aHetedStore, ritmus: ritmus, suly: suly, testadatok: testadatok)
    }

    /// The bell reads the menu and the weigh-ins from any page: if Ma has not loaded them yet, load them (cached first).
    private func loadForBell() async {
        if RutinFeature.enabled, evad?.overview == nil { await evad?.load() }
        if suly?.snapshot == nil { await suly?.load() }
    }

    @ViewBuilder private func tabPage(_ t: PCTab) -> some View {
        switch t {
        case .ma:
            PMaPage(onScore: { k in open(.score(k)) }, onTab: { select($0.pc) }, onRoom: openRoom,
                    onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) },
                    onEtel: { select(.etel) })
        case .etel:
            // the food page is a main page here: the same root and plumbing, the Porcelán face inside it
            KajaRoot(onClose: {}, start: nil)
        case .naplo:
            PNaploPage(onTab: { select($0.pc) }, onHeted: { push(.aHeted) })
        case .edzes:
            #if DEBUG
            if let v = EdzesFulFixture.asked { EdzesFulFixtureTab(variant: v) } else { edzesTab }
            #else
            edzesTab
            #endif
        case .test:
            TestTab(onSleep: { open(.room(RoomEntry(.alvas), over: .test)) },
                    onWeight: { open(.room(RoomEntry(.suly), over: .test)) },
                    onTestadatok: { push(.testadatok(.page)) })
        }
    }

    private var edzesTab: some View {
        NapView(initialRoom: .mozgas, onHome: { select(.ma) })
            .environment(\.roomEntry, RoomEntry(.mozgas))
            .environment(\.edzesVilagos, true)
    }

    /// A page pushed onto a tab's stack: the shipping shell's set, unchanged.
    @ViewBuilder private func shellPage(_ p: ShellPage) -> some View {
        switch p {
        case .room(let entry):
            roomPage(entry)
                .environment(\.nkFloatingPlus, true)
                // the global „+" on a pushed page: the bar is hidden there, so a Porcelán round „+" stands in for it
                .overlay(alignment: .bottomTrailing) {
                    PCRoundButton("plus", label: "Új rögzítés", filled: true, size: 56) { openCapture() }
                        .padding(.trailing, PC.margin).padding(.bottom, 8)
                }
        case .aHeted:
            if let aHetedStore {
                PAHetedPage(store: aHetedStore, onClose: pop, onHeti: { push(.testadatok(.het)) })   // row 5
            }
        case .testadatok(let start):
            if start == .page { PTestadatokRoot(onClose: pop) } else { TestadatokRoot(start: start, onClose: pop) }
        case .score(let kind):
            PScoreDetailPage(kind: kind, onBack: pop, onChat: { open(.chat) })
        case .chat:
            BoopTabView(onBack: pop, onScreen: openScreen)
                .pcNarrow()   // a conversation: its cards stay in the column of the words
        }
    }

    @ViewBuilder private func roomPage(_ entry: RoomEntry) -> some View {
        if entry.hue == .fuel {
            KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
        } else if entry.hue == .suly {
            // the representative Test detail: the weight trend in Porcelán (same store and log action as the room)
            PTestWeightPage(onBack: pop)
        } else {
            NapView(initialRoom: entry.hue, onHome: pop)
                .environment(\.roomEntry, entry)
                .environment(\.closeRoom, pop)
                // no path shows the old four-tab Edzés page: a training room that is pushed wears the tab's face
                .environment(\.edzesVilagos, entry.hue == .mozgas)
        }
    }

    /// A room a page asks for. The plain food room is the Étel main page here.
    private func openRoom(_ e: RoomEntry) {
        switch PorcelanRoomRoute.target(e) {
        case .tab(let t): paths = [:]; select(t)   // going to a main page closes every open page, as `open` does
        case .push: open(.room(e, over: nil))
        }
    }

    /// The screen one of the chat's cards points to (the server's closed list of names).
    private func openScreen(_ name: String) {
        // *Indítom* on a saved own-workout card (mezo-r36n9.449): the Edzés page starts it
        if name.hasPrefix("edzes_indit:") {
            router?.ownWorkoutStart = String(name.dropFirst("edzes_indit:".count))
            open(.tab(.edzes))
            return
        }
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "sajat_edzes": router?.ownWorkoutAsked = true; open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": paths = [:]; select(.etel)
        case "lista": push(.room(RoomEntry(.fuel, sub: "list")))
        case "menu": push(.room(RoomEntry(.fuel, sub: "menu")))
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": if aHetedStore != nil { push(.aHeted) }   // never an empty page
        default: break
        }
    }

    private func select(_ t: PCTab) {
        carryDay(to: t)
        chromes[t]?.folded = false
        tabRaw = t.rawValue
    }

    /// Builds the page in view if it was never open: after the menu's dip has slid there, because building a page holds
    /// up every animation for a moment. At launch it is built at once.
    private func mount() async {
        let wait = launched
        launched = true
        guard !visited.contains(tab) else { return }
        if wait {
            try? await Task.sleep(for: .seconds(0.3))
            if Task.isCancelled { return }
        }
        _ = withAnimation(PCMotion.fade) { visited.insert(tab) }
    }

    /// Gives a page the day in view, without motion: it is out of sight.
    private func carryDay(to t: PCTab) {
        guard let target = chromes[t], target.day != chrome.day else { return }
        var still = Transaction(animation: nil)
        still.disablesAnimations = true
        withTransaction(still) { target.day = chrome.day }
    }

    /// The hidden pages take the new day one by one once the move is over; another pick starts the wait again.
    private func followDay() async {
        try? await Task.sleep(for: .seconds(0.9))
        for t in PCTab.allCases where t != tab && visited.contains(t) && chromes[t]?.day != chrome.day {
            if Task.isCancelled { return }
            carryDay(to: t)
            try? await Task.sleep(for: .seconds(0.3))
        }
    }

    /// A destination from outside the shell (a page, the „+" panel, a notification).
    private func route(_ d: BoopDestination) {
        if case .room(let e) = d, e.hue == .fuel, e.sub == nil, e.tab == nil, !HiddenAreas.isHidden(d) {
            paths = [:]; select(.etel); return
        }
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]   // going to a main page closes every open page
            select(t.pc)
        case .room(let e, let over):
            if let over { select(over.pc) }
            push(.room(e), on: over?.pc ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    /// Pushes onto the visible page's stack; the same page twice in a row is not stacked.
    private func push(_ p: ShellPage, on target: PCTab? = nil) {
        let t = target ?? tab
        var stack = paths[t] ?? []
        guard stack.last != p else { return }
        stack.append(p)
        paths[t] = stack
    }

    private func pop() {
        guard var stack = paths[tab], !stack.isEmpty else { return }
        stack.removeLast()
        paths[tab] = stack
    }

    #if DEBUG
    /// Simulator review: `-ptab ma|etel|naplo|edzes|test` (the old `-vtab` works too), `-pcFolded YES` the folded
    /// bar, `-pcDay yyyy-MM-dd` a past day, `-previewScore …`, `-previewLayer chat`, `-previewRoom …`.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "ptab").flatMap(PCTab.init(rawValue:)) { select(t) }
        else if let t = d.string(forKey: "vtab").flatMap(VKTab.init(rawValue:)) { select(t.pc) }
        if d.bool(forKey: "pcFolded") { chrome.folded = true }
        if let day = d.string(forKey: "pcDay") {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = .current
            chrome.pick(f.date(from: day))
        }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { push(.score(k)) }
        if d.string(forKey: "previewLayer") == "chat" { push(.chat) }
        switch d.string(forKey: "previewAHeted") {
        case "page", "reward", "empty", "offline": select(.ma); push(.aHeted, on: .ma)
        case "naplo": select(.naplo)
        default: break
        }
        switch d.string(forKey: "previewTestadatok") {
        case "page": select(.test); push(.testadatok(.page), on: .test)
        case "wizard": select(.test); push(.testadatok(.wizard), on: .test)
        case "het": select(.test); push(.testadatok(.het), on: .test)
        case "macard": select(.ma)
        case "empty", "nudge": select(.test); if d.string(forKey: "tdOpen") == "page" { push(.testadatok(.page), on: .test) }
        default: break
        }
        if let h = d.string(forKey: "previewRoom") {
            let hue: Hue? = switch h { case "alvas": .alvas; case "suly": .suly; case "etel": .fuel; case "sport": .sport; default: nil }
            if hue == .fuel, d.string(forKey: "previewRoomSub") == nil { select(.etel) }
            else if let hue { push(.room(RoomEntry(hue, sub: d.string(forKey: "previewRoomSub")))) }
        }
        if d.bool(forKey: "pcDemo") { Task { await demo() } }
        if d.bool(forKey: "pcSlide") { Task { await slideTour() } }
    }

    /// `-pcSlide YES`: changes days and pages by itself and logs every late frame (`PorcelanProbe`).
    private func slideTour() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        let probe = PorcelanProbe()
        await wait(4)
        func days(_ label: String) async {
            for back in [1, 2, 3, 1, 0] {
                let date = back == 0 ? nil : Calendar.current.date(byAdding: .day, value: -back, to: Date())
                await probe.measure("\(label) day -\(back)") { chrome.pick(date) }
                await probe.measure("   …the hidden pages follow", seconds: 2) {}
            }
        }
        await days("\(tab.rawValue), alone")
        if UserDefaults.standard.bool(forKey: "pcSlideOne") { print("PCSLIDE done"); return }
        for round in ["first", "again"] {
            for t in [PCTab.etel, .naplo, .edzes, .test, .ma] {
                await probe.measure("tab \(t.rawValue) \(round)") { select(t) }
                await wait(2)
            }
        }
        for t in [PCTab.ma, .naplo, .etel, .edzes, .test] { select(t); await wait(1.5); await days(t.rawValue) }
        print("PCSLIDE done")
    }

    /// `-pcDemo YES`: plays the frame's main transitions by itself, for a screen recording (the simulator cannot be
    /// tapped from the review scripts): the bar folds and opens, every tab in turn, a past day picked and dropped,
    /// a score opening into its page and back, the weight page and back.
    private func demo() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        let start = UserDefaults.standard.double(forKey: "pcDemoDelay")
        await wait(start > 0 ? start : 3)
        chrome.folded = true; await wait(1.8)
        chrome.folded = false; await wait(1.6)
        for t in [PCTab.etel, .naplo, .edzes, .test, .ma] { select(t); await wait(2.2) }
        chrome.pick(Calendar.current.date(byAdding: .day, value: -3, to: Date())); await wait(2.2)
        select(.naplo); await wait(2)
        chrome.pick(nil); await wait(2)
        select(.ma); await wait(1.6)
        push(.score(.regeneracio)); await wait(3)
        pop(); await wait(2)
        select(.test); await wait(1.6)
        push(.room(RoomEntry(.suly))); await wait(3)
        pop(); await wait(2)
        select(.ma)
    }
    #endif
}

/// „Dec. 13., Vasárnap" — the header's date line on every page.
func pcDateLine(_ date: Date) -> String { maHeadDate(date) }

/// „yyyy-MM-dd" → a date at noon in the device's zone (nil for a malformed day).
func pcDate(_ ymd: String) -> Date? {
    let p = ymd.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current
    return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
}

