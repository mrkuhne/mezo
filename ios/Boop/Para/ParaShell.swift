import SwiftUI
import BoopCore
import BoopDesign

/// The five main pages of the Pára experiment (mezo-r36n9.431), in the order of the bar.
enum PRTab: String, CaseIterable, Identifiable {
    case ma, etel, naplo, edzes, test
    var id: String { rawValue }
    var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    var symbol: String {
        switch self { case .ma: "sun.max"; case .etel: "fork.knife"; case .naplo: "book.closed"; case .edzes: "dumbbell"; case .test: "heart" }
    }
    var tone: PRTone {
        switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
    var item: PRBarItem { PRBarItem(id: rawValue, title: title, symbol: symbol, tone: tone) }
    init(_ old: VKTab) {
        switch old { case .ma: self = .ma; case .naplo: self = .naplo; case .edzes: self = .edzes; case .test: self = .test }
    }
}

/// The day the five pages share: picking a day on one page opens the others on it too, where they can show it.
@MainActor @Observable final class ParaDay {
    /// `yyyy-MM-dd`, nil = today.
    var picked: String?
    /// A link into the Étel place's week pages („menu" / „list"); the place takes it and clears it.
    var etelWeek: String?
    /// Bumped by every link into the Étel place: it closes the pages left open there.
    var etelReset = 0
}

/// **The Pára shell**: five places, each with its own navigation stack, under one custom bar — the five places,
/// the ATLAS entry and the „+" in one row. Scrolling a page down folds the places into the active one's icon and
/// stretches the ATLAS entry into „Kérdezd Atlastól"; scrolling up or a tap on the icon opens it again.
/// Routing, pushed pages, sheets and covers are the same as in `VilagosShell` (functions unchanged).
struct ParaShell: View {
    @SceneStorage("ptab") private var tabRaw = PRTab.ma.rawValue
    @State private var paths: [PRTab: [ShellPage]] = [:]
    @State private var visited: Set<PRTab> = []
    @State private var chrome = PRChromeState()
    @State private var day = ParaDay()
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.openAccount) private var openAccount
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.prDay) private var prDay

    private var tab: PRTab { PRTab(rawValue: tabRaw) ?? .ma }
    private func path(_ t: PRTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach(PRTab.allCases) { t in
                if t == tab || visited.contains(t) {
                    NavigationStack(path: path(t)) {
                        tabPage(t)
                            .toolbar(.hidden, for: .navigationBar)
                            .navigationDestination(for: ShellPage.self) { p in
                                shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                            }
                    }
                    .vkZoomScope(zoom)
                    .environment(\.prTone, t.tone)
                    .environment(\.prPlace, t.rawValue)
                    .environment(\.prActive, t == tab)
                    .opacity(t == tab ? 1 : 0)
                    .scaleEffect(t == tab || reduce ? 1 : 0.985)
                    .allowsHitTesting(t == tab)
                    .accessibilityHidden(t != tab)
                    .zIndex(t == tab ? 1 : 0)
                }
            }
            // The bar reads the fold and the push count in its own view: a fold mid-scroll redraws the bar only,
            // never the five mounted pages under it.
            ParaBarHost(chrome: chrome, selected: tab, stackEmpty: (paths[tab] ?? []).isEmpty,
                        onSelect: tap, onAsk: { open(.chat) }, onPlus: { openCapture() })
                .zIndex(5)
        }
        .environment(chrome)
        .environment(day)
        .environment(\.prOpenSettings, openAccount)
        .tint(.white)
        .sensoryFeedback(.selection, trigger: tabRaw)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { visited.insert(tab); if let d = router?.takeDestination() { route(d) } }
        .task(id: prDay) { PRBackdropStore.shared.warm(day: prDay); PRTextureStore.shared.warm() }   // the other places' backdrops, off the main thread
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    @ViewBuilder private func tabPage(_ t: PRTab) -> some View {
        switch t {
        case .ma:
            ParaMaPage(onScore: { k in open(.score(k)) }, onTab: { select(PRTab($0)) }, onPlace: select,
                       onRoom: { e in open(.room(e, over: nil)) },
                       onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            ParaEtelTab()
        case .naplo:
            ParaNaploPage(onTab: { select(PRTab($0)) }, onHeted: { push(.aHeted) })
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
            ParaScorePage(kind: kind, onBack: pop, onChat: { open(.chat) })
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
        case "etel": openEtel(nil)
        case "lista": openEtel("list")
        case "menu": openEtel("menu")
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": push(.aHeted)
        default: break
        }
    }

    /// A tap on the bar: the same place again goes back to its top.
    private func tap(_ t: PRTab) {
        if t == tab { paths[t] = []; return }
        select(t)
    }

    private func select(_ t: PRTab) {
        visited.insert(t)
        chrome.folded = false
        withAnimation(reduce ? PRMotion.still : PRMotion.navigation) { tabRaw = t.rawValue }
    }

    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]
            select(PRTab(t))
        case .room(let e, let over):
            // food is a place of its own now: the plain Étel room is the Étel tab
            if e.hue == .fuel {
                openEtel(e.sub)
                return
            }
            if let over { select(PRTab(over)) }
            push(.room(e), on: over.map(PRTab.init) ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    /// A link into Étel: the place itself, its pages closed, then the week page the link names.
    private func openEtel(_ week: String?) {
        paths = [:]
        day.etelReset += 1
        select(.etel)
        day.etelWeek = week
    }

    private func push(_ p: ShellPage, on target: PRTab? = nil) {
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
    /// Simulator review: `-vtab ma|etel|naplo|edzes|test`, `-previewScore …`, `-previewLayer chat`, `-barFolded YES`.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "vtab").flatMap(PRTab.init(rawValue:)) { visited.insert(t); tabRaw = t.rawValue }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { push(.score(k)) }
        if d.string(forKey: "previewLayer") == "chat" { push(.chat) }
        if d.bool(forKey: "barFolded") { chrome.folded = true }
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
        // `-paraDay yyyy-MM-dd`: every page opens on that day (the shared day picker).
        if let ymd = d.string(forKey: "paraDay") { day.picked = ymd }
        // `-paraTour YES`: a hands-free walk through the app for the screen recording — the five places, a fold and
        // unfold of the bar, a score page and back, a day in the past and back, the „+".
        if d.bool(forKey: "paraTour") { Task { await tour() } }
    }

    private func tour() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func anim(_ body: () -> Void) { withAnimation(reduce ? PRMotion.still : PRMotion.component, body) }
        await wait(2.5)
        anim { chrome.folded = true }; await wait(1.8)
        anim { chrome.folded = false }; await wait(1.2)
        push(.score(.terheles)); await wait(2.8)
        pop(); await wait(1.6)
        for t in [PRTab.etel, .naplo, .edzes, .test] { tap(t); await wait(2.4) }
        let cal = Calendar.current
        if let past = cal.date(byAdding: .day, value: -3, to: Date()) { day.picked = maDayString(past) }
        await wait(2.6)
        tap(.edzes); await wait(2.2)
        tap(.etel); await wait(2.6)   // the Étel place follows the shared day too
        day.picked = nil; await wait(1.8)
        tap(.ma); await wait(1.6)
        openCapture(); await wait(3)
    }
    #endif
}

/// The bar, shown while the place on screen has no page pushed over it.
private struct ParaBarHost: View {
    let chrome: PRChromeState
    let selected: PRTab
    let stackEmpty: Bool
    let onSelect: (PRTab) -> Void
    let onAsk: () -> Void
    let onPlus: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var shown: Bool { stackEmpty && chrome.pushed(in: selected.rawValue) == 0 }

    var body: some View {
        ZStack(alignment: .bottom) {
            if shown {
                PRBar(items: PRTab.allCases.map(\.item), selected: selected.rawValue, folded: chrome.folded,
                      onSelect: { id in if let t = PRTab(rawValue: id) { onSelect(t) } },
                      onUnfold: { withAnimation(reduce ? PRMotion.still : PRMotion.component) { chrome.folded = false } },
                      onAsk: onAsk, onMic: onAsk, onPlus: onPlus)
                    .padding(.bottom, 2)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduce ? PRMotion.still : PRMotion.navigation, value: shown)
    }
}
