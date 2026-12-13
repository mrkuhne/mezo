import SwiftUI
import BoopCore
import BoopDesign

/// **ATLAS · Horizont** — the design experiment's shell (mezo-r36n9.440, docs/superpowers/research/atlas-horizont/).
///
/// Five equal tabs — Ma · Étel · Napló · Edzés · Test — with the Atlas entry and the „+” beside them in one dock
/// (`HZDock`). It keeps `VilagosShell`'s routing word for word (the same `ShellPage` stack per tab, the same
/// `shellPlace(for:)`, the same chat-card screen names); what changes is the frame: the custom dock folds on scroll,
/// Étel became a tab instead of a room pushed from Ma, and every tab shares one selected day (`HZDayStore`).
/// Tabs stay mounted once visited (the Edzés player lives on its tab, as in the native tab view).
struct HorizontShell: View {
    @SceneStorage("hztab") private var tabRaw = HZTab.ma.rawValue
    @State private var paths: [HZTab: [ShellPage]] = [:]
    @State private var visited: Set<HZTab> = []
    @State private var chrome = HZChrome()
    @State private var day = HZDayStore()
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tab: HZTab { HZTab(rawValue: tabRaw) ?? .ma }

    private func path(_ t: HZTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    private var dockShown: Bool {
        (paths[tab] ?? []).isEmpty && (chrome.pushDepth[tab.rawValue] ?? 0) == 0
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            HZGround()
            ForEach(HZTab.allCases) { t in
                if visited.contains(t) || t == tab {
                    NavigationStack(path: path(t)) {
                        tabPage(t)
                            .toolbar(.hidden, for: .navigationBar)
                            .navigationDestination(for: ShellPage.self) { p in
                                shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                            }
                    }
                    .vkZoomScope(zoom)
                    .environment(\.hzTabID, t.rawValue)
                    // the incoming tab slides in from its side of the dock and the outgoing one fades: you always
                    // know which way you went (Spatial Consistency); Reduce Motion: a cross-fade only
                    .opacity(t == tab ? 1 : 0)
                    .offset(x: t == tab || reduceMotion ? 0 : CGFloat(t.index - tab.index).clamped(-1, 1) * 36)
                    .scaleEffect(t == tab || reduceMotion ? 1 : 0.985)
                    .allowsHitTesting(t == tab)
                    .accessibilityHidden(t != tab)
                    .zIndex(t == tab ? 1 : 0)
                }
            }
            if dockShown {
                VStack(spacing: 0) {
                    Spacer()
                    ZStack(alignment: .bottom) {
                        HZDockFloor()
                        HZDock(tabs: HZTab.allCases.map(\.dock), selected: tab.rawValue, folded: chrome.dockFolded,
                               onSelect: { id in if let t = HZTab(rawValue: id) { tapTab(t) } },
                               onUnfold: { chrome.unfold() },
                               onAsk: { open(.chat) },
                               onMic: { push(.chatVoice) },
                               onPlus: { openCapture() })
                    }
                }
                .zIndex(2)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(HZMotion.or(HZMotion.navigation, reduce: reduceMotion), value: tabRaw)
        .animation(HZMotion.or(HZMotion.component, reduce: reduceMotion), value: dockShown)
        .environment(\.hzChrome, chrome)
        .environment(day)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear {
            visited.insert(tab)
            if let d = router?.takeDestination() { route(d) }
        }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout": the player lives on the Edzés tab, which stays mounted once opened
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    @ViewBuilder private func tabPage(_ t: HZTab) -> some View {
        switch t {
        case .ma:
            HZMaHost(onScore: { k in open(.score(k)) }, onTab: { select(HZTab($0)) },
                     onRoom: { openRoom($0) }, onChat: { open(.chat) },
                     onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) }, onEtel: { select(.etel) })
        case .etel:
            KajaRoot(onClose: {}, start: nil)
        case .naplo:
            NaploPage(onTab: { select(HZTab($0)) }, onHeted: { push(.aHeted) })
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

    /// A page pushed onto a tab's stack — the same pages as the Világos shell.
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
            HZScoreDetailPage(kind: kind, onBack: pop, onChat: { open(.chat) })
        case .chat:
            BoopTabView(onBack: pop, onScreen: openScreen)
        case .chatVoice:
            BoopTabView(onBack: pop, onScreen: openScreen, startWithMic: true)
        }
    }

    private var edzesTab: some View {
        NapView(initialRoom: .mozgas, onHome: { select(.ma) })
            .environment(\.roomEntry, RoomEntry(.mozgas))
            .environment(\.edzesVilagos, true)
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

    /// A room asked for by a page: Étel is a tab now, everything else stacks as before.
    private func openRoom(_ e: RoomEntry) {
        if e.hue == .fuel && e.sub == nil { select(.etel) } else { open(.room(e, over: nil)) }
    }

    /// The screen one of Atlas's chat cards points to (mezo-r36n9.407): the server's closed list of names.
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

    /// A tap on a dock tab: another tab switches; the visible one scrolls home (pops its stack).
    private func tapTab(_ t: HZTab) {
        if t == tab { paths[t] = []; chrome.unfold(); return }
        select(t)
    }

    private func select(_ t: HZTab) {
        visited.insert(t)
        chrome.reset()
        tabRaw = t.rawValue
    }

    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]
            select(HZTab(t))
        case .room(let e, let over):
            if e.hue == .fuel && e.sub == nil { paths = [:]; select(.etel); return }
            if let over { select(HZTab(over)) }
            push(.room(e), on: over.map(HZTab.init) ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    private func push(_ p: ShellPage, on target: HZTab? = nil) {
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
    /// Simulator review: `-hztab ma|etel|naplo|edzes|test`, `-previewScore …`, `-previewLayer chat`, `-hzFold YES`.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = (d.string(forKey: "hztab") ?? d.string(forKey: "vtab")).flatMap(HZTab.init(rawValue:)) { select(t) }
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
        default: break
        }
        if let h = d.string(forKey: "previewRoom") {
            let hue: Hue? = switch h { case "alvas": .alvas; case "suly": .suly; case "sport": .sport; default: nil }
            if h == "etel" { select(.etel) } else if let hue { push(.room(RoomEntry(hue, sub: d.string(forKey: "previewRoomSub")))) }
        }
        if d.bool(forKey: "hzFold") {
            Task { try? await Task.sleep(for: .milliseconds(1200)); chrome.dockFolded = true }
        }
        if d.bool(forKey: "hzTour") { Task { await tour() } }
    }

    /// `-hzTour YES`: a scripted walk for the screen recording — scroll folds the dock, scroll back unfolds it, the
    /// five tabs one by one, a score page zooms out of its ring and back, the „+” opens.
    private func tour() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func scroll(_ y: CGFloat) { NotificationCenter.default.post(name: .hzTourScroll, object: tab.rawValue, userInfo: ["y": y]) }
        await wait(3)
        scroll(760); await wait(2.6)
        scroll(0); await wait(2.2)
        for t in [HZTab.etel, .naplo, .edzes, .test] {
            select(t); await wait(2.4)
            if t == .etel { scroll(900); await wait(2.2); scroll(0); await wait(1.6) }
        }
        select(.ma); await wait(2)
        open(.score(.alvas)); await wait(3)
        pop(); await wait(2.2)
        openCapture(); await wait(3)
    }
    #endif
}

/// The five tabs of Horizont.
enum HZTab: String, CaseIterable, Identifiable {
    case ma, etel, naplo, edzes, test
    var id: String { rawValue }
    var index: Int { HZTab.allCases.firstIndex(of: self) ?? 0 }
    var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    var dock: HZDockTab {
        let g: HZGlyph = switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
        return HZDockTab(id: rawValue, title: title, glyph: g)
    }
    init(_ vk: VKTab) {
        switch vk { case .ma: self = .ma; case .naplo: self = .naplo; case .edzes: self = .edzes; case .test: self = .test }
    }
}

/// The one selected day every Horizont tab shares (`yyyy-MM-dd`, nil = today). Each page keeps its own model: it
/// writes here when its own pick moves, and adopts the shared day when it comes into view — so the day follows you
/// from tab to tab without any page's rules changing (a page that cannot show that day keeps its own and says so).
@MainActor @Observable
final class HZDayStore {
    var selected: String?
    func set(_ day: String?) { if day != selected { selected = day } }
}

private extension CGFloat {
    func clamped(_ lo: CGFloat, _ hi: CGFloat) -> CGFloat { Swift.min(Swift.max(self, lo), hi) }
}
