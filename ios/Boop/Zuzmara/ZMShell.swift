import SwiftUI
import BoopCore
import BoopDesign

/// The five main pages of Atlas · Zúzmara, in order.
enum ZMTab: String, CaseIterable, Identifiable, Hashable {
    case ma, etel, naplo, edzes, test
    var id: String { rawValue }
    var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    var glyph: ZMGlyph {
        switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
    var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    init(_ t: VKTab) {
        switch t { case .ma: self = .ma; case .naplo: self = .naplo; case .edzes: self = .edzes; case .test: self = .test }
    }
}

extension EnvironmentValues {
    /// True on a page that is a tab's root in the Zúzmara shell (no back button; the bar is the way out).
    @Entry var zmTabRoot: Bool = false
}

/// **Atlas · Zúzmara shell** (mezo-r36n9.439, experiment branch only): five equal main pages Ma · Étel · Napló · Edzés ·
/// Test, each on its own navigation stack, one shared selected day (`ZMDay`), and the floating Zúzmara bar with the
/// Atlas entry and the global „+". Scrolling down folds the bar (tabs into the active tab's coin, Atlas into the
/// „Kérdezd Atlastól" field); scrolling up or a tap on the coin opens it. Pushed pages, routes, chat cards and
/// notifications go exactly where `VilagosShell` sends them — only the food room became the Étel tab.
struct ZMShell: View {
    @SceneStorage("zmtab") private var tabRaw = ZMTab.ma.rawValue
    @State private var paths: [ZMTab: [ShellPage]] = [:]
    @State private var visited: Set<ZMTab> = []
    @State private var folded = false
    @State private var tracker = ZMScrollTracker()
    @State private var day = ZMDay()
    /// Review only (`-zmDemo YES`): scripted scroll targets per tab.
    @State private var demoY: [ZMTab: CGFloat] = [:]
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var tab: ZMTab { ZMTab(rawValue: tabRaw) ?? .ma }
    /// A tab's root is covered by a page its own view pushed (`navigationDestination(isPresented:)` — Szokások, Rutin,
    /// Szakértők, the Étel sub-pages), which the path does not see; the root's appear/disappear does.
    @State private var rootCovered: Set<ZMTab> = []
    private var barShown: Bool { (paths[tab] ?? []).isEmpty && !rootCovered.contains(tab) }

    private func path(_ t: ZMTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        ZStack {
            ZMGround()
            ForEach(ZMTab.allCases) { t in
                if visited.contains(t) || t == tab {
                    stack(t)
                        .opacity(t == tab ? 1 : 0)
                        .offset(x: t == tab || reduce ? 0 : (t.index < tab.index ? -28 : 28))
                        .zIndex(t == tab ? 1 : 0)
                        .allowsHitTesting(t == tab)
                        .accessibilityHidden(t != tab)
                }
            }
        }
        .overlay(alignment: .bottom) {
            if barShown {
                ZStack(alignment: .bottom) {
                    ZMBarFloor()
                    ZMNavBar(items: ZMTab.allCases.map { ZMNavItem(id: $0.rawValue, title: $0.title, glyph: $0.glyph) },
                             selected: tab.rawValue, folded: folded,
                             onSelect: { id in if let t = ZMTab(rawValue: id) { tapTab(t) } },
                             onUnfold: { setFolded(false) },
                             onAtlas: { open(.chat) }, onMic: { open(.chat) }, onPlus: { openCapture() })
                        .padding(.bottom, 2)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(ZMMotion.resolve(ZMMotion.navigation, reduce: reduce), value: barShown)
        #if DEBUG
        .overlay { if UserDefaults.standard.bool(forKey: "zmGallery") { ZMGallery() } }
        #endif
        .environment(day)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { visited.insert(tab); if let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        .task { if UserDefaults.standard.bool(forKey: "zmDemo") { await runDemo() } }
        #endif
    }

    private func stack(_ t: ZMTab) -> some View {
        NavigationStack(path: path(t)) {
            tabPage(t)
                .onAppear { rootCovered.remove(t) }
                .onDisappear { if (paths[t] ?? []).isEmpty { rootCovered.insert(t) } }
                .environment(\.zmTabRoot, true)
                .environment(\.zmScrollSink, { y in scrolled(t, y) })
                .environment(\.zmDemoScroll, demoY[t])
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: ShellPage.self) { p in
                    shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                }
        }
        .vkZoomScope(zoom)
        // round 2 §1: the windows of this page (and of what it pushes) show the shown day's inner weather
        .modifier(ZMDayWeatherHost(day: day.day(allowFuture: t == .etel || t == .edzes), live: t == tab))
    }

    @ViewBuilder private func tabPage(_ t: ZMTab) -> some View {
        switch t {
        case .ma:
            ZMMaPage(onScore: { k in open(.score(k)) }, onTab: select, onRoom: { open(.room($0, over: nil)) },
                     onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            KajaRoot(onClose: {}, start: nil)
        case .naplo:
            ZMNaploPage(onTab: select, onHeted: { push(.aHeted) })
        case .edzes:
            NapView(initialRoom: .mozgas, onHome: { select(ZMTab.ma) })
                .environment(\.roomEntry, RoomEntry(.mozgas))
                .environment(\.edzesVilagos, true)
        case .test:
            ZMTestPage(onSleep: { open(.room(RoomEntry(.alvas), over: .test)) },
                       onWeight: { open(.room(RoomEntry(.suly), over: .test)) },
                       onTestadatok: { push(.testadatok(.page)) })
        }
    }

    /// A page pushed onto a tab's stack (as in `VilagosShell`).
    @ViewBuilder private func shellPage(_ p: ShellPage) -> some View {
        switch p {
        case .room(let entry):
            // the Zúzmara Súly room carries its own „+" coin; every other room gets the frost „+" bottom-right
            let ownPlus = entry.hue == .suly
            roomPage(entry)
                .environment(\.nkFloatingPlus, !ownPlus)
                .overlay(alignment: .bottomTrailing) { if !ownPlus { ZMFloatingPlus { openCapture() } } }
        case .aHeted:
            if let aHetedStore { AHetedPage(store: aHetedStore, onClose: pop, onHeti: { push(.testadatok(.het)) }) }
        case .testadatok(let start):
            TestadatokRoot(start: start, onClose: pop)
        case .score(let kind):
            ZMScoreDetailPage(kind: kind, onBack: pop, onChat: { open(.chat) })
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

    // MARK: - scroll → bar

    private func scrolled(_ t: ZMTab, _ y: CGFloat) {
        guard t == tab else { return }
        let dy = y - tracker.lastY
        tracker.lastY = y
        if y < 24 { setFolded(false) }
        else if dy > 4, y > 90 { setFolded(true) }
        else if dy < -16 { setFolded(false) }
    }

    private func setFolded(_ v: Bool) {
        guard folded != v else { return }
        withAnimation(ZMMotion.resolve(ZMMotion.navigation, reduce: reduce)) { folded = v }
    }

    // MARK: - routing (mirrors VilagosShell)

    private func openScreen(_ name: String) {
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": paths[.etel] = []; select(.etel)
        case "lista": push(.room(RoomEntry(.fuel, sub: "list")))
        case "menu": push(.room(RoomEntry(.fuel, sub: "menu")))
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": push(.aHeted)
        default: break
        }
    }

    private func tapTab(_ t: ZMTab) {
        if t == tab, !(paths[t] ?? []).isEmpty { paths[t] = [] }
        select(t)
    }

    private func select(_ t: VKTab) { select(ZMTab(t)) }

    private func select(_ t: ZMTab) {
        visited.insert(t)
        tracker.lastY = 0
        setFolded(false)
        withAnimation(ZMMotion.resolve(ZMMotion.navigation, reduce: reduce)) { tabRaw = t.rawValue }
    }

    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]
            select(ZMTab(t))
        case .room(let e, let over):
            if e.hue == .fuel, e.sub == nil { paths[.etel] = []; select(.etel); return }   // food is a tab here
            if let over { select(ZMTab(over)) }
            push(.room(e), on: over.map(ZMTab.init) ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    private func push(_ p: ShellPage, on target: ZMTab? = nil) {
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
    /// The scripted walk for the screen recording: scroll (the bar folds and opens), a score page, the five tabs,
    /// a day picked on one page and seen on the next, then the „+" panel.
    private func runDemo() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        await wait(3)
        demoY[.ma] = 700; await wait(2.6)
        demoY[.ma] = 1500; await wait(2.4)
        demoY[.ma] = 0; await wait(2.6)
        open(.score(.regeneracio)); await wait(3.4)
        pop(); await wait(2.2)
        for t in [ZMTab.etel, .naplo, .edzes, .test] { select(t); await wait(3.2) }
        demoY[.test] = 600; await wait(2.4)
        demoY[.test] = 1; await wait(2)
        let yesterday = maDayString(BoopClock.now().addingTimeInterval(-86_400))
        day.pick(yesterday); await wait(2.6)
        select(ZMTab.naplo); await wait(3)
        select(ZMTab.ma); await wait(3)
        day.pick(nil); await wait(2.4)
        openCapture(); await wait(3)
    }

    /// Simulator review: `-zmtab ma|etel|naplo|edzes|test`, `-zmFolded YES`, `-zmDay yyyy-MM-dd`,
    /// `-zmWeather "sun=…,clouds=…"` (every window's weather, `ZMDayWeatherHost`), plus the old `-vtab`,
    /// `-previewScore`, `-previewLayer chat`, `-previewRoom`.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "vtab").flatMap(VKTab.init(rawValue:)) { select(t) }
        if let t = d.string(forKey: "zmtab").flatMap(ZMTab.init(rawValue:)) { select(t) }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { push(.score(k)) }
        if d.string(forKey: "previewLayer") == "chat" { push(.chat) }
        if d.bool(forKey: "zmFolded") { folded = true }
        let y = d.double(forKey: "zmY")   // `-zmY 700`: the tab opens scrolled
        if y > 0 { let t = ZMTab(rawValue: d.string(forKey: "zmtab") ?? "") ?? .ma; Task { try? await Task.sleep(for: .seconds(2)); demoY[t] = y } }
        if let day = d.string(forKey: "zmDay") { self.day.pick(day) }
        if let h = d.string(forKey: "previewRoom") {
            let hue: Hue? = switch h { case "alvas": .alvas; case "suly": .suly; case "sport": .sport; default: nil }
            if let hue { push(.room(RoomEntry(hue, sub: d.string(forKey: "previewRoomSub")))) }
        }
    }
    #endif
}

/// Plain storage for the last scroll offset: written every frame, never observed (no re-render per frame).
final class ZMScrollTracker { var lastY: CGFloat = 0 }

/// Under the bar: the page fades into the ground so busy content never reads through the glass.
private struct ZMBarFloor: View {
    var body: some View {
        LinearGradient(colors: [ZM.ground2.opacity(0), ZM.ground2.opacity(0.9), ZM.ground2],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: 120)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The global „+" on a pushed room page: the bar's „+" coin, alone in the corner.
struct ZMFloatingPlus: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            ZMGlyphView(.plus, size: 22, weight: 2).foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .glassEffect(.regular.tint(ZM.glacier.opacity(0.85)).interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .padding(.trailing, ZM.margin).padding(.bottom, 18)
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyorsrögzítést")
    }
}
