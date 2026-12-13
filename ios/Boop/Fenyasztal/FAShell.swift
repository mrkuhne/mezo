import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Fényasztal (design experiment, mezo-r36n9.434): the shell — five main pages (Ma · Étel · Napló · Edzés ·
// Test), each on its own navigation stack, under one dock: „Kérdezd Atlastól" and „+" over the five tabs, folding
// into one row (the active tab's icon · the question field · „+") when the page scrolls down.
// The routing is `VilagosShell`'s, unchanged in meaning: the same places, the same pushed pages, the same preview
// flags; only the food area is a tab now instead of a pushed room.

/// The five main pages.
enum FATab: String, CaseIterable, Identifiable, Hashable {
    case ma, etel, naplo, edzes, test
    var id: String { rawValue }
    var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    var icon: String {
        switch self {
        case .ma: "sun.max"
        case .etel: "fork.knife"
        case .naplo: "book.closed"
        case .edzes: "dumbbell"
        case .test: "heart"
        }
    }
    var index: Int { FATab.allCases.firstIndex(of: self) ?? 0 }
    init(_ vk: VKTab) {
        switch vk { case .ma: self = .ma; case .naplo: self = .naplo; case .edzes: self = .edzes; case .test: self = .test }
    }
    static let dock: [FADockTab] = allCases.map { FADockTab($0.rawValue, $0.title, icon: $0.icon) }
}

/// What the dock reads from the pages: folded while the visible page is scrolled down.
@MainActor @Observable final class FAChrome {
    var folded = false
}

/// A main page is the root of its tab (no back button, the dock under it).
private struct FATabRootKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var faTabRoot: Bool {
        get { self[FATabRootKey.self] }
        set { self[FATabRootKey.self] = newValue }
    }
}

/// Follows a main page's scroll: `compact` for its header, and the dock's fold with hysteresis (down 28 pt folds,
/// up 44 pt or the top opens). Writes state only when something flips, so scrolling costs nothing.
private struct FAScrollTracker: ViewModifier {
    @Binding var compact: Bool
    @Environment(FAChrome.self) private var chrome: FAChrome?
    @State private var box = Box()
    final class Box { var pivot: CGFloat = 0; var last: CGFloat = 0; var down = true }

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self) { g in
            let top = g.contentOffset.y + g.contentInsets.top
            let end = max(g.contentSize.height + g.contentInsets.bottom - g.containerSize.height + g.contentInsets.top, 0)
            return min(max(top, 0), end)   // the rubber band at either end is not a scroll
        } action: { _, y in
            let nowCompact = y > 36
            if compact != nowCompact { compact = nowCompact }
            guard let chrome else { return }
            if y < 12 {
                if chrome.folded { chrome.folded = false }
                box.pivot = y; box.last = y; box.down = true
                return
            }
            let goingDown = y > box.last
            if goingDown != box.down { box.down = goingDown; box.pivot = box.last }
            box.last = y
            if goingDown, y - box.pivot > 28, !chrome.folded { chrome.folded = true }
            if !goingDown, box.pivot - y > 44, chrome.folded { chrome.folded = false }
        }
    }
}

extension View {
    /// On a main page's scroll view: drives the header's compact state and the dock's fold.
    func faTracksScroll(compact: Binding<Bool>) -> some View { modifier(FAScrollTracker(compact: compact)) }
}

/// The shell the look asks for: Fényasztal's five tabs, or the untouched four-tab shell (`-look eredeti`).
struct ShellLook: View {
    var body: some View {
        if FALook.enabled { FAShell() } else { VilagosShell() }
    }
}

struct FAShell: View {
    @SceneStorage("fatab") private var tabRaw = FATab.ma.rawValue
    /// Each tab's own navigation stack: rooms, score pages, the chat, Testadatok and A heted are pushed onto the tab
    /// they were opened from; a card zooms its page out of itself, everything swipes back.
    @State private var paths: [FATab: [ShellPage]] = [:]
    /// Tabs are mounted on their first visit and kept (nothing heavy at launch).
    @State private var visited: Set<FATab> = []
    /// A page pushed from inside a main page (Szokások, Rutin …) says so through `vkPage()`'s preference.
    @State private var deep: [FATab: Bool] = [:]
    @State private var chrome = FAChrome()
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// A food sub-page asked for from elsewhere (chat, the Ma wall): the Étel tab's own room opens it, so back
    /// lands on the Étel page with its dock — never a second room stacked on the first.
    @State private var etelStart: KajaRoot.Week?
    @State private var etelRootID = 0

    private var tab: FATab { FATab(rawValue: tabRaw) ?? .ma }
    private var dockHidden: Bool { !(paths[tab] ?? []).isEmpty || deep[tab] == true }

    private func path(_ t: FATab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            FAGround()
            ZStack {
                ForEach(FATab.allCases) { t in
                    // Étel is mounted only while in front: its room watches meal jobs and offers sheets, which
                    // must not run (or pop up) behind another tab. The other tabs keep their place.
                    if t == tab || (visited.contains(t) && t != .etel) {
                        NavigationStack(path: path(t)) {
                            tabPage(t)
                                .environment(\.faTabRoot, true)
                                .toolbar(.hidden, for: .navigationBar)
                                .navigationDestination(for: ShellPage.self) { p in
                                    shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                                }
                        }
                        .vkZoomScope(zoom)
                        .environment(\.faStill, t != tab)
                        .onPreferenceChange(FADockHiddenKey.self) { hidden in if deep[t] != hidden { deep[t] = hidden } }
                        .opacity(t == tab ? 1 : 0)
                        .offset(x: t == tab || reduceMotion ? 0 : (t.index < tab.index ? -28 : 28))
                        .allowsHitTesting(t == tab)
                        .accessibilityHidden(t != tab)
                        .zIndex(t == tab ? 1 : 0)
                    }
                }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.12) : FAMotion.nav, value: tabRaw)
            if !dockHidden {
                FADock(tabs: FATab.dock, selected: tab.rawValue, folded: chrome.folded,
                       onSelect: { id in if let t = FATab(rawValue: id) { tapped(t) } },
                       onUnfold: { chrome.folded = false },
                       onAsk: { open(.chat) },
                       onPlus: { openCapture() })
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .ignoresSafeArea(.keyboard, edges: .bottom)
                    .zIndex(2)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.12) : FAMotion.nav, value: dockHidden)
        .environment(chrome)
        .tint(FA.light)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { visited.insert(tab); if let d = router?.takeDestination() { route(d) } }
        .onChange(of: tabRaw) { _, _ in
            visited.insert(tab); chrome.folded = false
            if tab != .etel { etelStart = nil }   // the next visit opens the plain Étel page
        }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout" (rest-over notification, Lock Screen card): the player lives on the Edzés tab
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    // MARK: - Pages

    @ViewBuilder private func tabPage(_ t: FATab) -> some View {
        switch t {
        case .ma:
            MaPage(onScore: { k in open(.score(k)) }, onTab: { select(FATab($0)) }, onRoom: { openRoom($0, over: nil) },
                   onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            // the food area is a main page now: the same root, with nothing to close
            KajaRoot(onClose: { select(.ma) }, start: etelStart).id(etelRootID)
        case .naplo:
            NaploPage(onTab: { select(FATab($0)) }, onHeted: { push(.aHeted) })
        case .edzes:
            #if DEBUG
            if let v = EdzesFulFixture.asked { EdzesFulFixtureTab(variant: v) } else { edzesTab }
            #else
            edzesTab
            #endif
        case .test:
            TestTab(onSleep: { openRoom(RoomEntry(.alvas), over: .test) },
                    onWeight: { openRoom(RoomEntry(.suly), over: .test) },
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
        if entry.hue == .fuel {   // a sub-page of the food area (the list, the menu) opened from elsewhere
            KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
        } else {
            NapView(initialRoom: entry.hue, onHome: pop)
                .environment(\.roomEntry, entry)
                .environment(\.closeRoom, pop)
        }
    }

    // MARK: - Routing (as `VilagosShell`)

    /// The screen one of Atlas's chat cards points to; the server's closed list of names.
    private func openScreen(_ name: String) {
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": paths = [:]; select(.etel)
        case "lista": openRoom(RoomEntry(.fuel, sub: "list"), over: nil)
        case "menu": openRoom(RoomEntry(.fuel, sub: "menu"), over: nil)
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": push(.aHeted)
        default: break
        }
    }

    /// A tap on a dock tab: the active tab's second tap goes back to its root.
    private func tapped(_ t: FATab) {
        if t == tab { paths[t] = [] } else { select(t) }
    }

    private func select(_ t: FATab) {
        tabRaw = t.rawValue
    }

    /// A destination from outside the shell (a page, the „+" panel, a restored old place, a notification).
    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]   // as before: going to a tab closes every open page
            select(FATab(t))
        case .room(let e, let over): openRoom(e, over: over.map(FATab.init))
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    /// A room: the food area is its own tab (its sub-pages are pushed there); every other room is pushed as before.
    private func openRoom(_ e: RoomEntry, over: FATab?) {
        if e.hue == .fuel {
            paths[.etel] = []
            if let week = e.sub.flatMap(KajaRoot.Week.init(rawValue:)) { etelStart = week; etelRootID += 1 }
            select(.etel)
            return
        }
        if let over { select(over) }
        push(.room(e), on: over ?? tab)
    }

    /// Pushes onto the visible tab's stack; the same page twice in a row is not stacked.
    private func push(_ p: ShellPage, on target: FATab? = nil) {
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
    /// Simulator review: `-fatab ma|etel|naplo|edzes|test` (or the old `-vtab`), `-previewScore`, `-previewLayer chat`,
    /// `-faFolded YES` (the dock starts folded), and the old shell's `-previewAHeted` / `-previewTestadatok` / `-previewRoom`.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "vtab").flatMap(VKTab.init(rawValue:)) { select(FATab(t)) }
        if let t = d.string(forKey: "fatab").flatMap(FATab.init(rawValue:)) { select(t) }
        if d.bool(forKey: "faFolded") { chrome.folded = true }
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
            if let hue { openRoom(RoomEntry(hue, sub: d.string(forKey: "previewRoomSub")), over: nil) }
        }
    }
    #endif
}
