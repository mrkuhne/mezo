import SwiftUI
import BoopCore
import BoopDesign

/// The five main pages of the Harmat experiment, in their order. A type of its own: `VKTab` stays the shipped four.
enum HarmatTab: String, CaseIterable, Identifiable, Hashable {
    case ma, etel, naplo, edzes, test
    var id: String { rawValue }
    var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    var symbol: String {
        switch self {
        case .ma: "sun.horizon.fill"
        case .etel: "fork.knife"
        case .naplo: "book.closed.fill"
        case .edzes: "dumbbell.fill"
        case .test: "heart.fill"
        }
    }
    init(_ tab: VKTab) {
        switch tab { case .ma: self = .ma; case .naplo: self = .naplo; case .edzes: self = .edzes; case .test: self = .test }
    }
    var dock: HMDockTab { HMDockTab(id: rawValue, title: title, symbol: symbol) }
}

/// The day the five pages show together (`nil` = today). Each page keeps its own rules and state; it mirrors this
/// value in and out, so picking Tuesday on Étel shows Tuesday on Napló too.
@MainActor @Observable
final class HarmatDay {
    /// `yyyy-MM-dd`, nil = today.
    var picked: String?
}

/// **The Harmat shell** (`mezo-r36n9.433`): five main pages — Ma · Étel · Napló · Edzés · Test — under one head, and the
/// dock: five tabs, Atlas's entry and „+", folding into icon · „Kérdezd Atlastól" · „+" as the page scrolls. It sits
/// where `VilagosShell` sits, inside `ShellView`, so every sheet, cover, toast and router of the app is the same.
/// Pages are pushed on their own tab's stack and zoom out of their card exactly as before.
struct HarmatShell: View {
    @SceneStorage("htab") private var tabRaw = HarmatTab.ma.rawValue
    @State private var paths: [HarmatTab: [ShellPage]] = [:]
    @State private var visited: Set<HarmatTab> = []
    /// A page of the tab's own (not a `ShellPage`) is pushed: the dock makes room for it too.
    @State private var inner: [HarmatTab: Bool] = [:]
    @State private var chrome = HMChromeState()
    @State private var day = HarmatDay()
    @Namespace private var zoom

    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.openAccount) private var openAccount
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var tab: HarmatTab { HarmatTab(rawValue: tabRaw) ?? .ma }
    private var pushed: Bool { !(paths[tab] ?? []).isEmpty || inner[tab] == true }

    private func path(_ t: HarmatTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            HMGround().ignoresSafeArea()
            ForEach(HarmatTab.allCases) { t in
                if visited.contains(t) || t == tab {
                    stack(t)
                        .opacity(t == tab ? 1 : 0)
                        .offset(x: t == tab || reduce ? 0 : (index(t) < index(tab) ? -18 : 18))
                        .allowsHitTesting(t == tab)
                        .accessibilityHidden(t != tab)
                        .zIndex(t == tab ? 1 : 0)
                }
            }
            if !pushed {
                ZStack(alignment: .bottom) {
                    HMDockFloor()
                    HMDock(tabs: HarmatTab.allCases.map(\.dock), selected: tab.rawValue, folded: chrome.folded,
                           onTab: { id in if let t = HarmatTab(rawValue: id) { select(t) } },
                           onUnfold: { chrome.open() },
                           onAsk: { open(.chat) }, onMic: { open(.chat) }, onPlus: { openCapture() })
                        .padding(.bottom, 2)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(5)
            }
        }
        .animation(HMMotion.navigation, value: pushed)
        .environment(chrome)
        .environment(day)
        .environment(\.hmSettings, openAccount)
        .background { if let morning { MorningTriggers(store: morning) } }
        // The athlete pictures follow the profile's stored sex, so the profile is read once, after launch has settled
        // (cache first, the existing store's own load; nothing new is computed).
        .task(id: testadatok != nil) {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled, testadatok?.profile == nil else { return }
            await testadatok?.load()
        }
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

    private func index(_ t: HarmatTab) -> Int { HarmatTab.allCases.firstIndex(of: t) ?? 0 }

    private func stack(_ t: HarmatTab) -> some View {
        NavigationStack(path: path(t)) {
            tabPage(t)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: ShellPage.self) { p in
                    shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                }
        }
        .vkZoomScope(zoom)
        .onPreferenceChange(HMInnerPageKey.self) { now in
            Task { @MainActor in if inner[t] != now { inner[t] = now } }
        }
    }

    @ViewBuilder private func tabPage(_ t: HarmatTab) -> some View {
        switch t {
        case .ma:
            MaPage(onScore: { k in open(.score(k)) }, onTab: { select(HarmatTab($0)) }, onRoom: { open(.room($0, over: nil)) },
                   onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            KajaRoot(onClose: { select(.ma) }, start: nil)
        case .naplo:
            NaploPage(onTab: { select(HarmatTab($0)) }, onHeted: { push(.aHeted) })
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

    /// A page pushed onto a tab's stack — the same pages the shipped shell pushes.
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

    /// The screen one of the chat's cards points to: the server's closed list of names, Étel now a main page.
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

    private func select(_ t: HarmatTab) {
        visited.insert(t)
        chrome.open()
        guard t != tab else { return }
        withAnimation(reduce ? .easeOut(duration: 0.15) : HMMotion.navigation) { tabRaw = t.rawValue }
    }

    /// A destination from outside the shell (a page, the „+" panel, a notification): through `shellPlace`, so a
    /// hidden area stays hidden.
    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]
            select(HarmatTab(t))
        case .room(let e, let over):
            // the food room is a main page here; its menu and list keep their own pushed doors
            if e.hue == .fuel, e.sub == nil { paths = [:]; select(.etel); return }
            if let over { select(HarmatTab(over)) }
            push(.room(e), on: over.map(HarmatTab.init) ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    private func push(_ p: ShellPage, on target: HarmatTab? = nil) {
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
    /// Simulator review: `-htab ma|etel|naplo|edzes|test`, `-previewScore …`, `-previewLayer chat`, `-harmatDock folded`.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "htab").flatMap(HarmatTab.init(rawValue:)) { visited.insert(t); tabRaw = t.rawValue }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { push(.score(k)) }
        if d.string(forKey: "previewLayer") == "chat" { push(.chat) }
        if d.string(forKey: "harmatDock") == "folded" { chrome.folded = true }
        if let h = d.string(forKey: "previewRoom") {
            let hue: Hue? = switch h { case "alvas": .alvas; case "suly": .suly; case "sport": .sport; default: nil }
            if let hue { push(.room(RoomEntry(hue, sub: d.string(forKey: "previewRoomSub")))) }
        }
        switch d.string(forKey: "previewTestadatok") {
        case "page": tabRaw = HarmatTab.test.rawValue; push(.testadatok(.page), on: .test)
        case "het": tabRaw = HarmatTab.test.rawValue; push(.testadatok(.het), on: .test)
        default: break
        }
    }
    #endif
}
