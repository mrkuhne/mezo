import SwiftUI
import BoopCore
import BoopDesign

/// The switch of the Menta experiment (`mezo-r36n9.437`). On this branch Menta is what opens;
/// `-look eredeti` shows the unchanged app for a side-by-side comparison.
enum MentaLook {
    static var on: Bool { UserDefaults.standard.string(forKey: "look") != "eredeti" }

    /// One-shot: the next chat that opens starts listening (the folded bar's microphone).
    @MainActor private static var listen = false
    @MainActor static func askListening() { listen = true }
    @MainActor static func takeListening() -> Bool { defer { listen = false }; return listen }
}

/// What a Menta page can ask of the frame. Pages never touch the paths themselves.
struct MentaShellActions: Sendable {
    /// Pushes a page onto the visible tab's stack. Any `Hashable` a `navigationDestination` is declared for:
    /// `ShellPage` (the existing pages), `MentaRoute`, or a page's own route type.
    var push: @MainActor @Sendable (any Hashable & Sendable) -> Void = { _ in }
    var pop: @MainActor @Sendable () -> Void = {}
    var select: @MainActor @Sendable (MTTab) -> Void = { _ in }
    /// Atlas's chat; `listening` starts the microphone at once.
    var chat: @MainActor @Sendable (_ listening: Bool) -> Void = { _ in }
}

private struct MentaShellKey: EnvironmentKey { static let defaultValue = MentaShellActions() }
extension EnvironmentValues {
    var mtShell: MentaShellActions {
        get { self[MentaShellKey.self] }
        set { self[MentaShellKey.self] = newValue }
    }
}

/// Pages of the Menta look that the frame itself must be able to open (a router ask, a chat card).
enum MentaRoute: Hashable, Sendable {
    /// One of the three daily scores, on its own page (Ma's detail page).
    case score(ScoreKind)
}

/// **The Menta frame**: five equal main pages — Ma · Étel · Napló · Edzés · Test — each on its own navigation
/// stack, kept alive once visited; one ground under all of them whose warm end follows the tab; the shared day and
/// the bar's folded state in the environment; the bottom bar over everything, gone while a page is pushed.
///
/// It replaces `VilagosShell` and keeps every contract that one had with `ShellView` and `RitmusRouter`: the same
/// destinations (`shellPlace(for:)`), the same pushed pages (`ShellPage`), the same chat-card screen names, the
/// same DEBUG launch arguments (plus `-mtab`).
struct MentaShell: View {
    @SceneStorage("mtab") private var tabRaw = MTTab.ma.rawValue
    @State private var paths: [MTTab: NavigationPath] = [:]
    @State private var visited: Set<MTTab> = []
    @State private var day = MentaDay()
    @State private var chrome = MentaChrome()
    @Namespace private var zoom

    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var tab: MTTab { MTTab(rawValue: tabRaw) ?? .ma }
    private var pushed: Bool { !(paths[tab] ?? NavigationPath()).isEmpty }

    private func path(_ t: MTTab) -> Binding<NavigationPath> {
        Binding(get: { paths[t] ?? NavigationPath() }, set: { paths[t] = $0 })
    }

    private var actions: MentaShellActions {
        MentaShellActions(push: { push($0) }, pop: { pop() }, select: { select($0) }, chat: { openChat(listening: $0) })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            MTGround(tone: tab.tone)
            ForEach(MTTab.allCases) { t in
                if t == tab || visited.contains(t) {
                    stack(t)
                        .opacity(t == tab ? 1 : 0)
                        .offset(x: t == tab || reduce ? 0 : (order(t) < order(tab) ? -28 : 28))
                        .allowsHitTesting(t == tab)
                        .accessibilityHidden(t != tab)
                        .zIndex(t == tab ? 1 : 0)
                }
            }
            if !pushed {
                MTBarFloor().zIndex(2)
                MTNavBar(tab: tab, collapsed: chrome.collapsed,
                         onTab: { t in t == tab ? chrome.expand() : select(t) },
                         onExpand: { chrome.expand() },
                         onAtlas: { openChat(listening: false) },
                         onMic: { openChat(listening: true) },
                         onPlus: { openCapture() })
                    .padding(.bottom, 2)
                    .zIndex(3)
                    .transition(reduce ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(MTMotion.pick(MTMotion.component, reduce: reduce), value: pushed)
        .environment(day)
        .environment(chrome)
        .environment(\.mtShell, actions)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear {
            chrome.reduceMotion = reduce
            visited.insert(tab)
            if let d = router?.takeDestination() { route(d) }
        }
        .onChange(of: reduce) { _, now in chrome.reduceMotion = now }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout" (rest-over notification, Lock Screen card): the player lives on the Edzés tab
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    private func order(_ t: MTTab) -> Int { MTTab.allCases.firstIndex(of: t) ?? 0 }

    // MARK: the five stacks

    private func stack(_ t: MTTab) -> some View {
        NavigationStack(path: path(t)) {
            root(t)
                // the stack's root hosts an opaque system background; paint the page's own ground over it
                .background { MTGround(tone: t.tone) }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: ShellPage.self) { p in
                    existingPage(p).tint(nil).vkZoomPage(p).vkPage()
                }
                .navigationDestination(for: MentaRoute.self) { r in
                    mentaPage(r).vkZoomPage(r)
                }
        }
        .vkZoomScope(zoom)
    }

    @ViewBuilder private func root(_ t: MTTab) -> some View {
        switch t {
        case .ma:
            MentaMaPage(onScore: { k in push(MentaRoute.score(k)) },
                        onTab: { select(mtTab($0)) },
                        onRoom: { openRoom($0) },
                        onChat: { openChat(listening: false) },
                        onHeti: { push(ShellPage.testadatok(.het)) },
                        onHeted: { push(ShellPage.aHeted) })
        case .etel:
            MentaEtelPage()
        case .naplo:
            MentaNaploPage(onTab: { select(mtTab($0)) }, onHeted: { push(ShellPage.aHeted) })
        case .edzes:
            // The room keeps the workout's store, player and covers (one `EdzesStore`, the Live Activity's owner);
            // only its face is Menta's (`MentaEdzesFace`, switched in `EdzesRoom.vilagosFace`).
            NapView(initialRoom: .mozgas, onHome: { select(.ma) })
                .environment(\.roomEntry, RoomEntry(.mozgas))
                .environment(\.edzesVilagos, true)
        case .test:
            MentaTestPage(onSleep: { push(ShellPage.room(RoomEntry(.alvas))) },
                          onWeight: { push(ShellPage.room(RoomEntry(.suly))) },
                          onTestadatok: { push(ShellPage.testadatok(.page)) })
        }
    }

    /// A Menta page the frame opens itself.
    @ViewBuilder private func mentaPage(_ r: MentaRoute) -> some View {
        switch r {
        case .score(let kind):
            MentaScorePage(kind: kind, onBack: pop, onChat: { openChat(listening: false) })
        }
    }

    /// The existing pages, exactly as `VilagosShell` pushes them: deeper pages keep their implementation.
    @ViewBuilder private func existingPage(_ p: ShellPage) -> some View {
        switch p {
        case .room(let entry):
            roomPage(entry)
                .environment(\.nkFloatingPlus, true)
                .overlay(alignment: .bottom) { VKFloatingPlus(raised: true) { openCapture() } }
        case .aHeted:
            if let aHetedStore {
                AHetedPage(store: aHetedStore, onClose: pop, onHeti: { push(ShellPage.testadatok(.het)) })
            }
        case .testadatok(let start):
            TestadatokRoot(start: start, onClose: pop)
        case .score(let kind):
            ScoreDetailPage(kind: kind, onBack: pop, onChat: { openChat(listening: false) })
        case .chat:
            BoopTabView(onBack: pop, onScreen: openScreen)
        }
    }

    @ViewBuilder private func roomPage(_ entry: RoomEntry) -> some View {
        if entry.hue == .fuel {
            // the existing food page: only for its menu / shopping-list sub-pages (the Étel tab is the food page now)
            KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
        } else {
            NapView(initialRoom: entry.hue, onHome: pop)
                .environment(\.roomEntry, entry)
                .environment(\.closeRoom, pop)
        }
    }

    // MARK: routing

    private func mtTab(_ t: VKTab) -> MTTab {
        switch t { case .ma: .ma; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }

    private func select(_ t: MTTab) {
        guard t != tab else { return }
        visited.insert(t)
        chrome.expand()
        withAnimation(MTMotion.pick(MTMotion.component, reduce: reduce)) { tabRaw = t.rawValue }
    }

    /// A room asked for by a page: food is a main page now, everything else is pushed as before.
    private func openRoom(_ entry: RoomEntry) {
        if entry.hue == .fuel, entry.sub == nil { open(.tab(.etel)) }
        else { push(ShellPage.room(entry)) }
    }

    private func openChat(listening: Bool) {
        if listening { MentaLook.askListening() }
        push(ShellPage.chat)
    }

    /// The screen one of the chat's cards points to (the server's closed list of names).
    private func openScreen(_ name: String) {
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": open(.tab(.etel))
        case "lista": push(ShellPage.room(RoomEntry(.fuel, sub: "list")))
        case "menu": push(ShellPage.room(RoomEntry(.fuel, sub: "menu")))
        case "alvas": push(ShellPage.room(RoomEntry(.alvas)))
        case "suly": push(ShellPage.room(RoomEntry(.suly)))
        case "testadatok": push(ShellPage.testadatok(.page))
        case "a_heted": push(ShellPage.aHeted)
        default: break
        }
    }

    private enum Place { case tab(MTTab), room(RoomEntry, over: MTTab?), score(ScoreKind), chat }

    /// A destination from outside the frame (a page, the „+" panel, a restored place, a notification).
    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        switch place {
        case .tab(let t): open(.tab(mtTab(t)))
        case .room(let e, let over): open(.room(e, over: over.map(mtTab)))
        case .score(let k): open(.score(k))
        case .chat: open(.chat)
        }
    }

    private func open(_ place: Place) {
        switch place {
        case .tab(let t):
            paths = [:]   // as before: going to a tab closes every open page
            select(t)
        case .room(let e, let over):
            if e.hue == .fuel, e.sub == nil { paths = [:]; select(.etel); return }
            if let over { select(over) }
            push(ShellPage.room(e), on: over ?? tab)
        case .score(let k): push(MentaRoute.score(k))
        case .chat: openChat(listening: false)
        }
    }

    private func push(_ page: any Hashable & Sendable, on target: MTTab? = nil) {
        let t = target ?? tab
        var p = paths[t] ?? NavigationPath()
        p.append(page)
        paths[t] = p
    }

    private func pop() {
        guard var p = paths[tab], !p.isEmpty else { return }
        p.removeLast()
        paths[tab] = p
    }

    #if DEBUG
    /// Simulator review: `-mtab ma|etel|naplo|edzes|test` (or the old `-vtab`), `-previewScore`, `-previewLayer chat`,
    /// `-previewAHeted`, `-previewTestadatok`, `-previewRoom` as in the original shell; `-mtFold YES` opens folded.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = (d.string(forKey: "mtab") ?? d.string(forKey: "vtab")).flatMap(MTTab.init(rawValue:)) {
            visited.insert(t); tabRaw = t.rawValue
        }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { push(MentaRoute.score(k)) }
        if d.string(forKey: "previewLayer") == "chat" { push(ShellPage.chat) }
        switch d.string(forKey: "previewAHeted") {
        case "page", "reward", "empty", "offline": tabRaw = MTTab.ma.rawValue; push(ShellPage.aHeted, on: .ma)
        case "naplo": visited.insert(.naplo); tabRaw = MTTab.naplo.rawValue
        default: break
        }
        switch d.string(forKey: "previewTestadatok") {
        case "page": visited.insert(.test); tabRaw = MTTab.test.rawValue; push(ShellPage.testadatok(.page), on: .test)
        case "wizard": visited.insert(.test); tabRaw = MTTab.test.rawValue; push(ShellPage.testadatok(.wizard), on: .test)
        case "het": visited.insert(.test); tabRaw = MTTab.test.rawValue; push(ShellPage.testadatok(.het), on: .test)
        case "macard": tabRaw = MTTab.ma.rawValue
        case "empty", "nudge":
            visited.insert(.test); tabRaw = MTTab.test.rawValue
            if d.string(forKey: "tdOpen") == "page" { push(ShellPage.testadatok(.page), on: .test) }
        default: break
        }
        if let h = d.string(forKey: "previewRoom") {
            let hue: Hue? = switch h { case "alvas": .alvas; case "suly": .suly; case "etel": .fuel; case "sport": .sport; default: nil }
            if let hue {
                if hue == .fuel, d.string(forKey: "previewRoomSub") == nil { visited.insert(.etel); tabRaw = MTTab.etel.rawValue }
                else { push(ShellPage.room(RoomEntry(hue, sub: d.string(forKey: "previewRoomSub")))) }
            }
        }
        if d.bool(forKey: "mtFold") {
            chrome.scrolled(from: .init(y: 100, max: 2000), to: .init(y: 220, max: 2000))
        }
    }
    #endif
}
