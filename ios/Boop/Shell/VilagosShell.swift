import SwiftUI
import BoopCore
import BoopDesign

/// **The Atlas shell — Rosé experiment** (`mezo-r36n9.429`): five equal places — Ma · Étel · Napló · Edzés · Test —
/// the Atlas entry and a separate „+", all in one floating dock (`RZDock`). Going down a page folds the places into
/// the icon of the place you are on and stretches the Atlas medallion into the „Kérdezd Atlastól" field; going up,
/// or a tap on the icon, opens it again.
///
/// Each place keeps its own navigation stack and stays alive once visited (mounted on first visit, so launch stays
/// light). Rooms, score pages and the chat are pushed onto the stack of the place they were opened from
/// (mezo-r36n9.358; never presentations — the shell's own sheets and covers must stay free, boop-ios.md §9); the
/// dock steps aside while a page is pushed. Every destination goes through `shellPlace(for:)`, which answers nil
/// for a hidden area.
struct VilagosShell: View {
    @SceneStorage("vtab") private var tabRaw = VKTab.ma.rawValue
    /// Each tab's own navigation stack (mezo-r36n9.358): rooms, score pages, the chat, Testadatok and A heted are
    /// pushed onto the tab they were opened from — a card zooms its page out of itself, everything swipes back.
    @State private var paths: [VKTab: [ShellPage]] = [:]
    /// The places opened so far: a place is built on its first visit and then kept.
    @State private var visited: Set<VKTab> = []
    @State private var chrome = RZChrome()
    @State private var atlasDay = AtlasDay()
    /// The Étel place asked to open on its weekly menu or shopping list (a chat card, a Ma card): the key rebuilds it.
    @State private var etelStart: KajaRoot.Week?
    @State private var etelKey = 0
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture

    private var tab: VKTab { VKTab(rawValue: tabRaw) ?? .ma }
    private var pushed: Bool { !(paths[tab] ?? []).isEmpty }

    private func path(_ t: VKTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    private static let dockItems = VKTab.allCases.map { RZDockItem(id: $0.rawValue, title: $0.title, symbol: $0.symbol) }

    var body: some View {
        ZStack(alignment: .bottom) {
            VK.ground.ignoresSafeArea()
            ForEach(VKTab.allCases) { t in
                if visited.contains(t) || t == tab {
                    place(t)
                        .opacity(t == tab ? 1 : 0)
                        .offset(x: t == tab || reduceMotion ? 0 : (index(t) < index(tab) ? -28 : 28))
                        .allowsHitTesting(t == tab)
                        .accessibilityHidden(t != tab)
                        .zIndex(t == tab ? 1 : 0)
                }
            }
            if !pushed {
                // the floor the dock floats over: drawn here, full width and down to the screen's edge, so nothing
                // reads through under the dock
                RZDockFloor().zIndex(2).transition(.opacity)
                RZDock(items: Self.dockItems, selected: tab.rawValue, folded: chrome.dockCollapsed,
                       onSelect: { id in if let t = VKTab(rawValue: id) { tapped(t) } },
                       onOpen: { withAnimation(RZMotion.nav) { chrome.dockCollapsed = false } },
                       onAsk: { open(.chat) }, onMic: { open(.chat) }, onPlus: { openCapture() })
                    .padding(.bottom, 4)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .zIndex(3)
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : RZMotion.component, value: tab)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : RZMotion.nav, value: pushed)
        .environment(chrome)
        .environment(atlasDay)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { visited.insert(tab); if let d = router?.takeDestination() { route(d) } }
        .onChange(of: tabRaw) { _, _ in visited.insert(tab); chrome.expand() }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout" (rest-over notification, Lock Screen card): the player lives on the Edzés tab, which
        // stays mounted once opened — bring it up so the player opens there, not over another tab
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    private func index(_ t: VKTab) -> Int { VKTab.allCases.firstIndex(of: t) ?? 0 }

    /// One place: its own stack, its root page, and the floor the dock floats over.
    private func place(_ t: VKTab) -> some View {
        NavigationStack(path: path(t)) {
            tabPage(t)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: ShellPage.self) { p in
                    shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                }
        }
        .vkZoomScope(zoom)
        .tint(VK.ink)
    }

    /// A tap on a place in the dock: go there; a tap on the place you are on pops it to its root.
    private func tapped(_ t: VKTab) {
        if t == tab { paths[t] = [] } else { select(t) }
    }

    @ViewBuilder private func tabPage(_ t: VKTab) -> some View {
        switch t {
        case .ma:
            MaPage(onScore: { k in open(.score(k)) }, onTab: select, onRoom: { open(.room($0, over: nil)) },
                   onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            // Étel is a place of its own (Rosé §19): the Kaja page as a root — no back, no floating plus of its own
            KajaRoot(onClose: { select(.ma) }, start: etelStart)
                .id(etelKey)
                .environment(\.atlasTabRoot, true)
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
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": open(.room(RoomEntry(.fuel), over: nil))
        case "lista": open(.room(RoomEntry(.fuel, sub: "list"), over: nil))
        case "menu": open(.room(RoomEntry(.fuel, sub: "menu"), over: nil))
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": push(.aHeted)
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
            if e.hue == .fuel {   // Étel is a place, not a room: go there (and on to its menu or list when asked)
                paths[.etel] = []
                if let week = e.sub.flatMap(KajaRoot.Week.init(rawValue:)) { etelStart = week; etelKey += 1 }
                select(.etel)
                return
            }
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
        if d.string(forKey: "dock") == "folded" { chrome.dockCollapsed = true }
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
            if let hue { open(.room(RoomEntry(hue, sub: d.string(forKey: "previewRoomSub")), over: nil)) }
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

/// The day picked on one main page, offered to the others (Rosé §20: one date across the five places where each
/// page's own rules allow it). `nil` = today. A page adopts it when it appears and writes it when its day changes.
@MainActor @Observable final class AtlasDay {
    /// yyyy-MM-dd, or nil for today.
    var picked: String?
}

extension EnvironmentValues {
    /// True for a page that is the root of a dock place (no back button, no floating plus of its own).
    @Entry var atlasTabRoot: Bool = false
}
