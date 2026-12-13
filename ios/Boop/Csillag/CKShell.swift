import SwiftUI
import BoopCore
import BoopDesign

/// The look experiments' switch (`mezo-r36n9.436`): `-atlas.look csillag` (or the stored value) mounts the
/// Csillagkép shell; anything else is the shipped look. Experiment branch only.
enum AtlasLook {
    static let key = "atlas.look"
    static let csillag = "csillag"
    static var isCsillag: Bool { UserDefaults.standard.string(forKey: key) == csillag }
}

/// The day all five pages show (nil = today). A page writes it when its own day changes and follows it when it
/// becomes the visible page; a future day (Edzés can plan ahead) stays that page's own and is never shared.
@MainActor @Observable
final class CKDay {
    var ymd: String?

    /// A page picked `day` (`yyyy-MM-dd`); today and anything after it mean "today".
    func share(_ day: String?, today: String) {
        let next = day.flatMap { $0 < today ? $0 : nil }
        if next != ymd { ymd = next }
    }
}

/// **The Csillagkép shell** — five equal pages (Ma · Étel · Napló · Edzés · Test), each on its own navigation stack,
/// under one custom bar (`CKBar`) that folds while the page scrolls. It replaces `VilagosShell` when the look is on;
/// `ShellView` around it keeps every sheet, cover and the capture panel exactly as shipped. Routing mirrors
/// `VilagosShell` (`ShellPage`, `shellPlace(for:)`), with one change: food is a tab, so a fuel room request selects it.
struct CKShell: View {
    @SceneStorage("cktab") private var tabRaw = CKTab.ma.rawValue
    @State private var paths: [CKTab: [ShellPage]] = [:]
    @State private var visited: Set<CKTab> = []
    @State private var pushed: [CKTab: Bool] = [:]
    @State private var chrome = CKChromeState()
    @State private var day = CKDay()
    @State private var travel = 1   // the direction of the last page change (+1 = to the right)
    @Namespace private var zoom

    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.openAccount) private var openAccount
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var tab: CKTab { CKTab(rawValue: tabRaw) ?? .ma }
    private var barHidden: Bool { !(paths[tab] ?? []).isEmpty || pushed[tab] == true }

    private func path(_ t: CKTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            CK.ground0.ignoresSafeArea()
            ForEach(CKTab.allCases) { t in
                if t == tab || visited.contains(t) {
                    NavigationStack(path: path(t)) {
                        tabPage(t)
                            .overlay(alignment: .bottom) { CKBarFloor() }
                            .toolbar(.hidden, for: .navigationBar)
                            .navigationDestination(for: ShellPage.self) { p in
                                shellPage(p).tint(nil).vkZoomPage(p).vkPage().ckPushed()
                            }
                    }
                    .vkZoomScope(zoom)
                    .onPreferenceChange(CKPushedKey.self) { up in pushed[t] = up }
                    .environment(\.ckActive, t == tab)
                    .opacity(t == tab ? 1 : 0)
                    .offset(x: t == tab || reduce ? 0 : CGFloat(index(t) < index(tab) ? -28 : 28))
                    .allowsHitTesting(t == tab)
                    .accessibilityHidden(t != tab)
                    .zIndex(t == tab ? 1 : 0)
                }
            }
            CKBar(selected: tab, folded: chrome.folded,
                  onTab: tapped, onUnfold: { chrome.unfold() },
                  onAsk: { open(.chat) }, onMic: { open(.chat) }, onPlus: { openCapture() })
                .padding(.horizontal, 14)
                .padding(.bottom, 4)
                .offset(y: barHidden ? 190 : 0)
                .opacity(barHidden ? 0 : 1)
                .allowsHitTesting(!barHidden)
                .accessibilityHidden(barHidden)
                .zIndex(5)
                .ignoresSafeArea(.keyboard)
        }
        .animation(CK.motion(CK.navigation, reduce: reduce), value: tab)
        .animation(CK.motion(CK.navigation, reduce: reduce), value: barHidden)
        .environment(\.ckLook, true)
        .environment(\.ckChrome, chrome)
        .environment(\.ckOpenRoom, CKEnvAction { e in push(.room(e)) })
        .environment(\.ckSettings, CKEnvAction { openAccount() })   // the top row's gear: the shipped account sheet
        .environment(day)
        .tint(CK.cyan)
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

    // MARK: pages

    @ViewBuilder private func tabPage(_ t: CKTab) -> some View {
        switch t {
        case .ma:
            MaPage(onScore: { k in open(.score(k)) }, onTab: { select(Self.ck($0)) }, onRoom: openRoom,
                   onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            KajaRoot(onClose: {})
        case .naplo:
            NaploPage(onTab: { select(Self.ck($0)) }, onHeted: { push(.aHeted) })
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

    /// A page pushed onto a tab's stack — the shipped pages, unchanged.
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
            CKScorePage(kind: kind, onBack: pop, onChat: { open(.chat) })
        case .chat:
            BoopTabView(onBack: pop, onScreen: openScreen)
        }
    }

    @ViewBuilder private func roomPage(_ entry: RoomEntry) -> some View {
        if entry.hue == .fuel, entry.tab == nil {
            // the weekly menu or the shopping list, asked for by name: the Étel pages over whatever tab is up
            KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
                .environment(\.ckLook, false)
        } else {
            // every other room — and the Étel room's own tabs (Receptek, Kamra, Hét), re-homed from the Étel page
            NapView(initialRoom: entry.hue, onHome: pop)
                .environment(\.roomEntry, entry)
                .environment(\.closeRoom, pop)
        }
    }

    // MARK: routing

    private static func ck(_ t: VKTab) -> CKTab {
        switch t { case .ma: .ma; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }

    private func index(_ t: CKTab) -> Int { CKTab.allCases.firstIndex(of: t) ?? 0 }

    /// A tap on the bar: another page selects it; the page that is already up goes back to its root.
    private func tapped(_ t: CKTab) {
        if t == tab { paths[t] = [] } else { select(t) }
    }

    private func select(_ t: CKTab) {
        guard t != tab else { return }
        travel = index(t) > index(tab) ? 1 : -1
        visited.insert(t)
        chrome.reset()
        tabRaw = t.rawValue
    }

    /// A room request from a page: food is a page of its own now, everything else is pushed.
    private func openRoom(_ e: RoomEntry) {
        if e.hue == .fuel, e.sub == nil, e.tab == nil { select(.etel) } else { push(.room(e)) }
    }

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

    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]
            select(Self.ck(t))
        case .room(let e, let over):
            if e.hue == .fuel, e.sub == nil, e.tab == nil { paths = [:]; select(.etel); return }
            if let over { select(Self.ck(over)) }
            push(.room(e), on: over.map(Self.ck) ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    private func push(_ p: ShellPage, on target: CKTab? = nil) {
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
    /// Simulator review, the shipped shell's flags plus the fifth page: `-vtab ma|etel|naplo|edzes|test`,
    /// `-previewScore …`, `-previewLayer chat`, `-previewRoom …`, `-previewTestadatok …`, `-previewAHeted …`,
    /// `-ckFolded YES` (the bar starts folded).
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "vtab").flatMap(CKTab.init(rawValue:)) { select(t) }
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
            if let hue { push(.room(RoomEntry(hue, tab: d.string(forKey: "previewRoomTab"), sub: d.string(forKey: "previewRoomSub")))) }
        }
        if d.bool(forKey: "ckFolded") { chrome.folded = true }
        if d.bool(forKey: "ckDemo") { Task { await demoTour() } }
    }

    /// Simulator review: `-ckDemo YES` walks the five pages, a day change and a detail page on its own, so one
    /// screen recording shows the whole flow without touch automation.
    private func demoTour() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        await wait(2.5)
        for t in [CKTab.etel, .naplo, .edzes, .test, .ma] { select(t); await wait(2.4) }
        let today = CKWeek.ymd(Date())
        if let y = Calendar.current.date(byAdding: .day, value: -1, to: Date()) {
            day.share(CKWeek.ymd(y), today: today); await wait(2.4)
            day.share(nil, today: today); await wait(2.0)
        }
        if let k = ScoreKind(rawValue: "regeneracio") { push(.score(k)); await wait(3.2); pop(); await wait(2.0) }
    }
    #endif
}

extension EnvironmentValues {
    /// This page is the visible tab (a hidden tab must not drive the chrome or run its hero).
    @Entry var ckActive: Bool = true
}
