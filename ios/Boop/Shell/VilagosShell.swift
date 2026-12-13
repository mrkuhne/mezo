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
    /// Kavics (`mezo-r36n9.435`): the bar is the look's own, one per tab root (each tab folds with its own scroll),
    /// and the five pages share the selected day.
    @State private var chromes: [VKTab: KVChrome] = Dictionary(uniqueKeysWithValues: VKTab.allCases.map { ($0, KVChrome()) })
    @State private var kvShell = KVShell()
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?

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
            KV.ground.ignoresSafeArea()
            TabView(selection: shellSelection) {
                ForEach(VKTab.allCases) { t in
                    Tab(t.title, systemImage: t.symbol, value: ShellTab.tab(t)) {
                        NavigationStack(path: path(t)) {
                            tabPage(t)
                                .environment(chrome(t))
                                // the bar lives in the stack's root, so every pushed page covers it natively
                                .overlay(alignment: .bottom) {
                                    KVBarDock(tab: t, chrome: chrome(t), from: kvShell.previous, onSelect: select,
                                              onAsk: { open(.chat) }, onPlus: { openCapture() })
                                }
                                .toolbar(.hidden, for: .navigationBar)
                                .toolbarVisibility(.hidden, for: .tabBar)
                                .navigationDestination(for: ShellPage.self) { p in
                                    // the tab bar's ink tint stays on the bar; pages keep the system default
                                    shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                                }
                        }
                        .vkZoomScope(zoom)
                    }
                }
            }
            .tint(VK.ink)
        }
        .environment(kvShell)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { if let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout" (rest-over notification, Lock Screen card): the player lives on the Edzés tab, which
        // stays mounted once opened (TabView keeps it) — bring it up so the player opens there, not over another tab
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        .task { await kvDemo() }
        #endif
    }

    #if DEBUG
    /// `-kvDemo YES` (simulator review / screen recording, no touch needed): visits the five tabs in order and on each
    /// scrolls down (the bar folds into the Atlas field) and back up (it opens), so the motion can be recorded.
    private func kvDemo() async {
        guard UserDefaults.standard.bool(forKey: "kvDemo") else { return }
        func scroll(_ y: Double) { NotificationCenter.default.post(name: .init("kvDemoScroll"), object: y) }
        try? await Task.sleep(for: .seconds(3))
        for t in VKTab.allCases {
            select(t)
            try? await Task.sleep(for: .seconds(1.8))
            scroll(720)
            try? await Task.sleep(for: .seconds(2.2))
            scroll(0)
            try? await Task.sleep(for: .seconds(1.6))
        }
    }
    #endif

    private func chrome(_ t: VKTab) -> KVChrome { chromes[t] ?? KVChrome() }

    @ViewBuilder private func tabPage(_ t: VKTab) -> some View {
        switch t {
        case .ma:
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "kvGallery") {
                KVGallery()   // `-kvGallery YES`: the Kavics design system on one page
            } else {
                KVMaPage(onScore: { k in open(.score(k)) }, onTab: select, onRoom: { open(.room($0, over: nil)) },
                         onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
            }
            #else
            KVMaPage(onScore: { k in open(.score(k)) }, onTab: select, onRoom: { open(.room($0, over: nil)) },
                     onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
            #endif
        case .etel:
            KajaRoot(onClose: { select(.ma) }, start: nil, asTab: true)
        case .naplo:
            KVNaploPage(onTab: select, onHeted: { push(.aHeted) })   // S3 (`mezo-r36n9.288.5`)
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
            KVScorePage(kind: kind, onBack: pop, onChat: { open(.chat) })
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
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": open(.tab(.etel))
        case "lista": push(.room(RoomEntry(.fuel, sub: "list")))
        case "menu": push(.room(RoomEntry(.fuel, sub: "menu")))
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": push(.aHeted)
        default: break
        }
    }

    private func select(_ t: VKTab) {
        if t != tab { kvShell.previous = tab }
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
            // Étel is a main page now: the plain room request (Ma's tile, a habit's „Rögzítem") goes to its tab
            if e.hue == .fuel, e.sub == nil { select(.etel); return }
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
