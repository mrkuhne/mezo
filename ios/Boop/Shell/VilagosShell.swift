import SwiftUI
import BoopCore
import BoopDesign

/// **The new shell** (spec §5.1, §11, `mezo-r36n9.288.3`): four tabs — Ma · Napló · Edzés · Test — a separate „+",
/// and the „Kérdezd Boopot" bar on every tab. It is the native tab bar (`mezo-r36n9.288.18`): scrolling down on any
/// tab folds it into one row — the tab's icon · Kérdezd Boopot · „+" — and scrolling up or a tap on the icon opens it. Rooms, score pages and the chat are pushed onto the tab's own navigation
/// stack (mezo-r36n9.358; never as presentations: the shell's own sheets and covers must stay free to present —
/// boop-ios.md §9). Every destination
/// goes through `shellPlace(for:)`, which answers nil for a hidden area.
///
/// Napló, Edzés and Test are placeholders until S3–S5: they open today's Napok list, the Edzés room, and the Alvás
/// and Súly rooms, so nothing of the core is lost.
struct VilagosShell: View {
    @SceneStorage("vtab") private var tabRaw = VKTab.ma.rawValue
    /// Each tab's own navigation stack (mezo-r36n9.358): rooms, score pages, the chat, Testadatok and A heted are
    /// pushed onto the tab they were opened from — a card zooms its page out of itself, everything swipes back.
    @State private var paths: [VKTab: [ShellPage]] = [:]
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    /// The bell (`mezo-r36n9.460`): its model, the stores it reads, its sheet.
    @Environment(CsengoModel.self) private var csengo: CsengoModel?
    @Environment(EvadStore.self) private var evad: EvadStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.scenePhase) private var scenePhase
    @State private var bellOpen = false
    /// The screen a card's button asked for: opened once the sheet is down.
    @State private var bellScreen: String?

    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture

    private var tab: VKTab { VKTab(rawValue: tabRaw) ?? .ma }
    private var shellSelection: Binding<ShellTab> {
        Binding(get: { .tab(tab) }, set: { v in
            switch v {
            case .tab(let t): select(t)
            case .plus: openCapture()
            }
        })
    }

    private func path(_ t: VKTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VK.ground.ignoresSafeArea()
            TabView(selection: shellSelection) {
                ForEach(VKTab.allCases) { t in
                    Tab(t.title, systemImage: t.symbol, value: ShellTab.tab(t)) {
                        NavigationStack(path: path(t)) {
                            tabPage(t)
                                .overlay(alignment: .bottom) { BarFloor() }
                                .toolbar(.hidden, for: .navigationBar)
                                .navigationDestination(for: ShellPage.self) { p in
                                    // the tab bar's ink tint stays on the bar; pages keep the system default
                                    shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                                }
                        }
                        .vkZoomScope(zoom)
                    }
                }
                // the „+" is a separate circle on the right of the bar and stays there when the bar folds (iOS 27's
                // prominent tab; iOS 26 falls back to the search role); selecting it never switches, it opens capture
                Tab("Rögzítés", systemImage: "plus", value: ShellTab.plus, role: plusRole) { Color.clear }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .askBoopAccessory(shown: (paths[tab] ?? []).isEmpty) { open(.chat) }
            .tint(VK.ink)
        }
        .environment(\.openBell, { bellOpen = true })
        .sheet(isPresented: $bellOpen, onDismiss: {
            if let s = bellScreen { bellScreen = nil; openScreen(s) }
        }) {
            if let csengo {
                CsengoSheet(model: csengo) { screen in bellScreen = screen; bellOpen = false }
                    .vkSheetStyle([.large])
            }
        }
        .task { await loadForBell() }
        .task(id: bellKey) { await refreshBell() }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refreshBell() } } }
        .onChange(of: bellOpen) { _, open in if open { Task { await refreshBell() } } }
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { if let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout" (rest-over notification, Lock Screen card): the player lives on the Edzés tab, which
        // stays mounted once opened (TabView keeps it) — bring it up so the player opens there, not over another tab
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        .onAppear { if UserDefaults.standard.bool(forKey: "previewBell") { bellOpen = true } }
        #endif
    }

    /// What the bell's to-dos read: a change to any of them (the menu's state, A heted, today's ledger, the
    /// weigh-ins, the tab) recomputes the bell.
    private var bellKey: String {
        let ledger = ritmus.map { $0.ledger.ledger(for: $0.today) }
        return [evad?.overview?.menu?.status ?? "-", evad?.overview?.menu?.weekStart ?? "-",
                "\(aHetedStore?.cardOpen ?? false)", "\(ledger?.checkIns.count ?? -1)", "\(ledger?.close != nil)",
                "\(suly?.snapshot?.logs.count ?? -1)", "\(testadatok?.card?.minWeighInDays ?? 0)", "\(ritmus?.weightTick ?? 0)", tabRaw].joined(separator: "|")
    }

    private func refreshBell() async {
        await csengo?.refresh(evad: evad, aHeted: aHetedStore, ritmus: ritmus, suly: suly, testadatok: testadatok)
    }

    /// The bell reads the menu and the weigh-ins from any tab: if Ma has not loaded them yet, load them (cached first).
    private func loadForBell() async {
        if RutinFeature.enabled, evad?.overview == nil { await evad?.load() }
        if suly?.snapshot == nil { await suly?.load() }
    }

    private var plusRole: TabRole {
        if #available(iOS 27.0, *) { .prominent } else { .search }
    }

    @ViewBuilder private func tabPage(_ t: VKTab) -> some View {
        switch t {
        case .ma:
            MaPage(onScore: { k in open(.score(k)) }, onTab: select, onRoom: { open(.room($0, over: nil)) },
                   onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .naplo:
            NaploPage(onTab: select, onHeted: { push(.aHeted) })   // S3 (`mezo-r36n9.288.5`)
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

    /// A page pushed onto a tab's stack.
    @ViewBuilder private func shellPage(_ p: ShellPage) -> some View {
        switch p {
        case .room(let entry):
            roomPage(entry)
                .environment(\.nkFloatingPlus, true)
                .overlay(alignment: .bottom) { VKFloatingPlus(raised: true) { openCapture() } }
        case .aHeted:
            if let aHetedStore {
                AHetedPage(store: aHetedStore, onClose: pop, onHeti: { push(.testadatok(.het)) })
            }
        case .testadatok(let start):
            TestadatokRoot(start: start, onClose: pop)
        case .score(let kind):
            ScoreDetailPage(kind: kind, onBack: pop, onChat: { open(.chat) })
        case .chat:
            BoopTabView(onBack: pop, onScreen: openScreen)
        }
    }

    private var edzesTab: some View {
        NapView(initialRoom: .mozgas, onHome: { select(.ma) })
            .environment(\.roomEntry, RoomEntry(.mozgas))
            .environment(\.edzesVilagos, true)
    }

    @ViewBuilder private func roomPage(_ entry: RoomEntry) -> some View {
        if entry.hue == .fuel {   // the Kaja page (mezo-r36n9.288.8)
            KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
        } else { roomPageReal(entry) }
    }

    @ViewBuilder private func roomPageReal(_ entry: RoomEntry) -> some View {
        NapView(initialRoom: entry.hue, onHome: pop)
            .environment(\.roomEntry, entry)
            .environment(\.closeRoom, pop)
    }

    /// The screen one of Boop's chat cards points to (mezo-r36n9.407); the server's closed list of names.
    private func openScreen(_ name: String) {
        // *Indítom* on a saved own-workout card (mezo-r36n9.449): the Edzés tab starts it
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
        case "etel": push(.room(RoomEntry(.fuel)))
        case "lista": push(.room(RoomEntry(.fuel, sub: "list")))
        case "menu": push(.room(RoomEntry(.fuel, sub: "menu")))
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": if aHetedStore != nil { push(.aHeted) }   // never an empty page
        default: break
        }
    }

    private func select(_ t: VKTab) {
        tabRaw = t.rawValue
    }

    /// A destination from outside the shell (a page, the „+" sheet, a restored old place, a notification).
    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]   // as before: going to a tab closes every open page
            select(t)
        case .room(let e, let over):
            if let over { select(over) }
            push(.room(e), on: over ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    /// Pushes onto the visible tab's stack; the same page twice in a row is not stacked.
    private func push(_ p: ShellPage, on target: VKTab? = nil) {
        let t = target ?? tab
        var stack = paths[t] ?? []
        guard stack.last != p else { return }
        stack.append(p)
        paths[t] = stack
    }

    /// The pushed page's own back button (and a room's „home").
    private func pop() {
        guard var stack = paths[tab], !stack.isEmpty else { return }
        stack.removeLast()
        paths[tab] = stack
    }

    #if DEBUG
    /// Simulator review: `-vtab ma|naplo|edzes|test`, `-previewScore terheles|regeneracio|alvas`, `-previewLayer chat`.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "vtab").flatMap(VKTab.init(rawValue:)) { select(t) }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { push(.score(k)) }
        if d.string(forKey: "previewLayer") == "chat" { push(.chat) }
        if d.bool(forKey: "previewOwnWorkout") { openScreen("sajat_edzes") }
        // `-previewAHeted page|reward|empty|offline` opens „A heted” over Ma; `card` / `naplo` show the entry points
        switch d.string(forKey: "previewAHeted") {
        case "page", "reward", "empty", "offline": select(.ma); push(.aHeted, on: .ma)
        case "naplo": select(.naplo)
        default: break
        }
        // `-previewTestadatok page|wizard|het` opens the Testadatok layer over Test; `macard` / `empty` show Ma / Test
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
            if let hue { push(.room(RoomEntry(hue, sub: d.string(forKey: "previewRoomSub")))) }
        }
    }
    #endif
}

/// A page pushed onto a tab's stack (mezo-r36n9.358); also the zoom id its card uses.
enum ShellPage: Hashable {
    case room(RoomEntry)
    case score(ScoreKind)
    case chat
    case testadatok(TDLayerStart)
    case aHeted
}

/// The shell's tab values: the four tabs and the „+" (never really selected).
enum ShellTab: Hashable { case tab(VKTab), plus }

private extension View {
    /// The „Kérdezd Boopot" accessory, switched off while a page is pushed on the visible tab: pushed pages hide the
    /// tab bar (`vkPage`), and an accessory left on stays behind as a lone row — over the chat's own composer it read
    /// as a second „Kérdezd Boopot", and after the pop the bar did not come back (mezo-r36n9.367).
    @ViewBuilder func askBoopAccessory(shown: Bool, onAsk: @escaping () -> Void) -> some View {
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: shown) { AskBoopAccessory(onAsk: onAsk) }
        } else {
            tabViewBottomAccessory { AskBoopAccessory(onAsk: onAsk) }
        }
    }
}

/// „Kérdezd Boopot" as the tab bar's bottom accessory: a full-width row above the bar, and the middle of the one
/// folded row once the page scrolls down (iOS moves it inline).
private struct AskBoopAccessory: View {
    let onAsk: () -> Void
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    var body: some View {
        Button(action: onAsk) {
            HStack(spacing: 10) {
                VKBoopDot(size: placement == .inline ? 22 : 26)
                Text("Kérdezd Boopot").font(.body).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if placement != .inline {
                    Image(systemName: "mic").font(.body.weight(.medium)).foregroundStyle(VK.ink3)
                }
            }
            .padding(.horizontal, 14)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kérdezd Boopot")
        .accessibilityHint("Megnyitja a beszélgetést Booppal")
        .accessibilityAddTraits(.isButton)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// Under the bar, over the page: the page fades into the ground and a soft green → amber glow lights the bar from
/// below (the look of the old bar), so busy content never reads through the glass.
private struct BarFloor: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [VK.ground.opacity(0), VK.ground.opacity(0.85), VK.ground.opacity(0.97)],
                           startPoint: .top, endPoint: .init(x: 0.5, y: 0.6))
                .frame(height: 150)
            Ellipse().fill(LinearGradient(colors: [VK.regen2.opacity(0.22), VK.terheles2.opacity(0.18)],
                                          startPoint: .leading, endPoint: .trailing))
                .frame(height: 90).blur(radius: 40).offset(y: 50)
        }
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
