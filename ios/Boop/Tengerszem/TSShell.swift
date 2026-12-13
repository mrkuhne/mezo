import SwiftUI
import BoopCore
import BoopDesign

/// **The Tengerszem shell** (design experiment, `mezo-r36n9.432`): five equal main pages — Ma · Étel · Napló ·
/// Edzés · Test — Atlas's own entry and the global „+", in one hand-built bottom bar (`TSBar`) that folds as the
/// page scrolls. It routes exactly like `VilagosShell` (same `ShellPage` stack per tab, same `shellPlace(for:)`,
/// same pushed rooms, score pages and chat), so every existing page, sheet and deep link keeps working; only the
/// frame and the five page faces are new. Food is promoted from a pushed room to the second tab.
struct TSShell: View {
    @SceneStorage("tstab") private var tabRaw = TSTab.ma.rawValue
    @State private var paths: [TSTab: [ShellPage]] = [:]
    /// Tabs whose own page is covered by a page the tab pushed itself (`navigationDestination(item:)` and the like,
    /// which never reach `paths`): the root disappears when something is pushed over it and appears on the way back.
    @State private var covered: Set<TSTab> = []
    /// A page is built the first time it is opened and then kept, like a tab view would.
    @State private var visited: Set<TSTab> = []
    @State private var chrome = TSChrome()
    @Namespace private var zoom

    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var still

    private var tab: TSTab { TSTab(rawValue: tabRaw) ?? .ma }
    private var pushed: Bool { !(paths[tab] ?? []).isEmpty || covered.contains(tab) }

    private func path(_ t: TSTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // round 2: the tab's photograph also sits behind every page the tab pushes (their ground is a veil)
            TSBackdrop(tab.weather)
                .animation(TSMotion.fog, value: tabRaw)
            ForEach(TSTab.allCases) { t in
                if t == tab || visited.contains(t) {
                    NavigationStack(path: path(t)) {
                        tabPage(t)
                            .onAppear { covered.remove(t) }
                            .onDisappear { covered.insert(t) }
                            .toolbar(.hidden, for: .navigationBar)
                            .navigationDestination(for: ShellPage.self) { p in
                                // round 2: the tab's photograph behind every pushed page (the navigation container
                                // paints an opaque system ground of its own, so it has to sit inside the destination)
                                shellPage(p).tint(nil).background { TSBackdrop(t.weather) }.vkZoomPage(p).vkPage()
                            }
                    }
                    .vkZoomScope(zoom)
                    // pages change like weather: the old one thins out, the new one drifts in from its side
                    .opacity(t == tab ? 1 : 0)
                    .offset(x: t == tab || still ? 0 : (order(t) < order(tab) ? -16 : 16))
                    .zIndex(t == tab ? 1 : 0)
                    .allowsHitTesting(t == tab)
                    .accessibilityHidden(t != tab)
                }
            }
            .animation(TSMotion.nav, value: tabRaw)

            ZStack(alignment: .bottom) {
                TSBarFloor()
                TSBar(tab: tab, onSelect: select, onAsk: { open(.chat) }, onMic: { open(.chat) },
                      onPlus: { openCapture() })
            }
            .zIndex(2)
            .opacity(pushed ? 0 : 1)
            .offset(y: pushed ? 90 : 0)
            .allowsHitTesting(!pushed)
            .accessibilityHidden(pushed)
            .animation(TSMotion.nav, value: pushed)
        }
        .environment(\.tsChrome, chrome)
        .environment(\.tsLook, .tengerszem)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear {
            visited.insert(tab)
            if let d = router?.takeDestination() { route(d) }
        }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    private func order(_ t: TSTab) -> Int { TSTab.allCases.firstIndex(of: t) ?? 0 }

    // MARK: the five pages (the existing hosts; each draws its Tengerszem face when the look is on)

    @ViewBuilder private func tabPage(_ t: TSTab) -> some View {
        switch t {
        case .ma:
            MaPage(onScore: { k in open(.score(k)) }, onTab: { select(TSShell.tab($0)) },
                   onRoom: { open(.room($0, over: nil)) },
                   onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            KajaRoot(onClose: {}, start: nil)
                .environment(\.tsMainTab, true)
        case .naplo:
            NaploPage(onTab: { select(TSShell.tab($0)) }, onHeted: { push(.aHeted) })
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

    static func tab(_ t: VKTab) -> TSTab {
        switch t { case .ma: .ma; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }

    private var edzesTab: some View {
        NapView(initialRoom: .mozgas, onHome: { select(.ma) })
            .environment(\.roomEntry, RoomEntry(.mozgas))
            .environment(\.edzesVilagos, true)
    }

    // MARK: pushed pages — the same ones as before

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

    @ViewBuilder private func roomPage(_ entry: RoomEntry) -> some View {
        if entry.hue == .fuel {
            KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
        } else {
            NapView(initialRoom: entry.hue, onHome: pop)
                .environment(\.roomEntry, entry)
                .environment(\.closeRoom, pop)
        }
    }

    /// The screen one of the chat's cards points to; the server's closed list of names.
    private func openScreen(_ name: String) {
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": paths = [:]; select(.etel)
        case "lista": push(.room(RoomEntry(.fuel, sub: "list")))
        case "menu": push(.room(RoomEntry(.fuel, sub: "menu")))
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": push(.aHeted)
        default: break
        }
    }

    // MARK: routing

    private func select(_ t: TSTab) {
        visited.insert(t)
        if t == tab, pushed { paths[t] = [] }   // a second tap on the page's own tab goes back to its top
        tabRaw = t.rawValue
        chrome.open()
    }

    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]
            select(TSShell.tab(t))
        case .room(let e, let over):
            // food is a main page now: the plain room request lands on the Étel tab
            if e.hue == .fuel, e.sub == nil, e.tab == nil { paths = [:]; select(.etel); return }
            let target = over.map(TSShell.tab)
            if let target { select(target) }
            push(.room(e), on: target ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    private func push(_ p: ShellPage, on target: TSTab? = nil) {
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
    /// The demo tour (`-tsTour 1`) for the screen recordings: the real transitions, driven by the same calls a tap
    /// makes — the five pages, Ma scrolled down and back (the header compacts, the bar folds), the week changed and
    /// brought back, the Regeneráció tarn zoomed into its page and back, the chat opened.
    private func tour() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        // a loaded machine draws a first visit slowly: every page is visited once first, then the tour waits
        let step = max(UserDefaults.standard.double(forKey: "tsTourStep"), 2.6)
        await wait(step * 3)
        for t in [TSTab.etel, .naplo, .edzes, .test, .ma] { select(t); await wait(step) }
        NotificationCenter.default.post(name: .tsTourScroll, object: "mid"); await wait(step)
        NotificationCenter.default.post(name: .tsTourScroll, object: "top"); await wait(step)
        withAnimation(TSMotion.component) { TSDay.shared.shift(weeks: -1) }; await wait(step)
        withAnimation(TSMotion.component) { TSDay.shared.select(nil) }; await wait(step)
        push(.score(.regeneracio)); await wait(step * 1.4)
        pop(); await wait(step)
        open(.chat); await wait(step * 1.4)
        pop()
    }

    /// Simulator review: `-vtab ma|etel|naplo|edzes|test`, `-previewScore …`, `-previewLayer chat`, and the same
    /// `-previewAHeted`, `-previewTestadatok`, `-previewRoom` switches as the shipped shell.
    private func applyPreview() {
        let d = UserDefaults.standard
        if d.bool(forKey: "tsTour") { Task { await tour() } }
        if let t = d.string(forKey: "vtab").flatMap(TSTab.init(rawValue:)) { select(t) }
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
        if d.double(forKey: "tsFold") > 0 { chrome.fold = CGFloat(min(d.double(forKey: "tsFold"), 1)) }
    }
    #endif
}

extension EnvironmentValues {
    /// True when the food page is mounted as a main tab (no back button, the shared header instead).
    @Entry var tsMainTab: Bool = false
}

#if DEBUG
extension Notification.Name {
    /// The demo tour asks the Ma face to scroll to a section id.
    static let tsTourScroll = Notification.Name("tsTourScroll")
}
#endif
