import SwiftUI
import BoopCore
import BoopDesign

/// The five main pages of the Gleccser experiment (mezo-r36n9.430): Ma · Étel · Napló · Edzés · Test.
enum GLTab: String, CaseIterable, Identifiable, Sendable {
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
        case .test: "figure.arms.open"
        }
    }
    var tint: GLTint {
        switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
    init(_ old: VKTab) {
        switch old { case .ma: self = .ma; case .naplo: self = .naplo; case .edzes: self = .edzes; case .test: self = .test }
    }
}

/// The shell's tab values: the five tabs and the „+" (never really selected).
enum GLShellTab: Hashable { case tab(GLTab), plus }

/// One selected day for all five main pages: pick Tuesday on Étel, and Napló shows Tuesday too. nil = today.
/// A page that cannot show a day (a future day on Ma) shows today instead and leaves the choice alone.
@MainActor @Observable final class GLDay {
    /// `yyyy-MM-dd`, nil = today.
    private(set) var ymd: String?
    func pick(_ day: String?) { ymd = (day == GLDay.today()) ? nil : day }
    /// The chosen day, or today.
    var shown: String { ymd ?? GLDay.today() }
    var isToday: Bool { ymd == nil }
    var isFuture: Bool { ymd.map { $0 > GLDay.today() } ?? false }

    nonisolated static let zone = TimeZone(identifier: "Europe/Budapest") ?? .current
    nonisolated static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = zone; c.firstWeekday = 2; c.locale = Locale(identifier: "hu_HU"); return c
    }
    nonisolated static func ymd(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    nonisolated static func date(_ ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }
    nonisolated static func today() -> String { ymd(Date()) }
}

/// **The Gleccser shell**: the Világos shell's routing (every pushed page, the router hand-off, the review flags)
/// with five tabs, one shared day and Atlas's own entry. It stays the native tab bar: scrolling down folds the
/// five tabs into the open tab's icon, „Kérdezd Atlastól" becomes the long field in the middle, and the mic and
/// the „+" stay; scrolling up or a tap on the icon opens it again.
struct GleccserShell: View {
    @SceneStorage("gltab") private var tabRaw = GLTab.ma.rawValue
    @State private var paths: [GLTab: [ShellPage]] = [:]
    @State private var day = GLDay()
    /// The Étel tab's one-shot deep link (the weekly menu / the shopping list from a chat card or a notification).
    @State private var etelStart: KajaRoot.Week?
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture

    private var tab: GLTab { GLTab(rawValue: tabRaw) ?? .ma }
    private var selection: Binding<GLShellTab> {
        Binding(get: { .tab(tab) }, set: { v in
            switch v {
            case .tab(let t): select(t)
            case .plus: openCapture()
            }
        })
    }
    private func path(_ t: GLTab) -> Binding<[ShellPage]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    var body: some View {
        TabView(selection: selection) {
            ForEach(GLTab.allCases) { t in
                Tab(t.title, systemImage: t.symbol, value: GLShellTab.tab(t)) {
                    NavigationStack(path: path(t)) {
                        tabPage(t)
                            .toolbar(.hidden, for: .navigationBar)
                            .navigationDestination(for: ShellPage.self) { p in
                                shellPage(p).tint(nil).vkZoomPage(p).vkPage()
                            }
                    }
                    .vkZoomScope(zoom)
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .askAtlasAccessory(shown: (paths[tab] ?? []).isEmpty, onAsk: { open(.chat) }, onPlus: { openCapture() })
        .tint(GL.azure)
        .environment(day)
        .sensoryFeedback(.selection, trigger: tabRaw)
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { if let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }


    @ViewBuilder private func tabPage(_ t: GLTab) -> some View {
        switch t {
        case .ma:
            GLMaPage(onScore: { k in open(.score(k)) }, onTab: { select(GLTab($0)) }, onEtel: { select(.etel) },
                     onRoom: { open(.room($0, over: nil)) }, onChat: { open(.chat) },
                     onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            GLEtelTab(start: $etelStart)
        case .naplo:
            GLNaploPage(onTab: { select(GLTab($0)) }, onHeted: { push(.aHeted) })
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
            GLScoreDetail(kind: kind, onBack: pop, onChat: { open(.chat) })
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
            // only a deep link that slipped past `open` lands here; the food page is the Étel tab
            KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
        } else {
            NapView(initialRoom: entry.hue, onHome: pop)
                .environment(\.roomEntry, entry)
                .environment(\.closeRoom, pop)
        }
    }

    /// The screen one of Atlas's chat cards points to; the server's closed list of names.
    private func openScreen(_ name: String) {
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": openEtel(nil)
        case "lista": openEtel(.list)
        case "menu": openEtel(.menu)
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": push(.aHeted)
        default: break
        }
    }

    private func select(_ t: GLTab) { tabRaw = t.rawValue }

    private func openEtel(_ start: KajaRoot.Week?) {
        paths = [:]
        etelStart = start
        select(.etel)
    }

    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        switch place {
        case .tab(let t): open(.tab(GLTab(t)))
        case .room(let e, let over): open(.room(e, over: over.map(GLTab.init)))
        case .score(let k): open(.score(k))
        case .chat: open(.chat)
        }
    }

    private enum Place { case tab(GLTab), room(RoomEntry, over: GLTab?), score(ScoreKind), chat }

    private func open(_ place: Place) {
        switch place {
        case .tab(let t):
            paths = [:]
            select(t)
        case .room(let e, let over):
            if e.hue == .fuel { openEtel(e.sub.flatMap(KajaRoot.Week.init(rawValue:))); return }
            if let over { select(over) }
            push(.room(e), on: over ?? tab)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    private func push(_ p: ShellPage, on target: GLTab? = nil) {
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
    /// Simulator review: `-vtab ma|etel|naplo|edzes|test`, `-glDay yyyy-MM-dd`, and the Világos shell's own flags
    /// (`-previewScore`, `-previewLayer chat`, `-previewAHeted`, `-previewTestadatok`, `-previewRoom`).
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "vtab").flatMap(GLTab.init(rawValue:)) { select(t) }
        if let g = d.string(forKey: "glDay") { day.pick(g) }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { push(.score(k)) }
        if d.bool(forKey: "glCapture") { openCapture() }   // `-glCapture YES`: the „+" panel open
        if d.bool(forKey: "glDemo") { Task { await motionDemo() } }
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
            switch h {
            case "etel": openEtel(d.string(forKey: "previewRoomSub").flatMap(KajaRoot.Week.init(rawValue:)))
            case "alvas": push(.room(RoomEntry(.alvas, sub: d.string(forKey: "previewRoomSub"))))
            case "suly": push(.room(RoomEntry(.suly, sub: d.string(forKey: "previewRoomSub"))))
            case "sport": push(.room(RoomEntry(.sport, sub: d.string(forKey: "previewRoomSub"))))
            default: break
            }
        }
    }

    /// `-glDemo YES`: a scripted walk through the motion for the screen recordings (mezo-r36n9.430): Ma scrolls down
    /// (the tab bar folds, the Ask row goes inline) and back, a score lens zooms into its page and back, the five tabs,
    /// the „+" panel.
    private func motionDemo() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
        await wait(3)
        GLDemo.scroll("Ma", to: "bottom"); await wait(3)
        GLDemo.scroll("Ma", to: "gl-top"); await wait(2.5)
        push(.score(.regeneracio)); await wait(3.5)
        pop(); await wait(2.5)
        for t in [GLTab.etel, .naplo, .edzes, .test, .ma] { select(t); await wait(2.2) }
        openCapture(); await wait(3)
    }
    #endif
}

private extension View {
    /// „Kérdezd Atlastól" as the tab bar's bottom accessory, off while a page is pushed on the visible tab (a pushed
    /// page hides the bar; an accessory left on stays behind as a lone row — mezo-r36n9.367).
    @ViewBuilder func askAtlasAccessory(shown: Bool, onAsk: @escaping () -> Void, onPlus: @escaping () -> Void) -> some View {
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: shown) { AskAtlasAccessory(onAsk: onAsk, onPlus: onPlus) }
        } else {
            tabViewBottomAccessory { AskAtlasAccessory(onAsk: onAsk, onPlus: onPlus) }
        }
    }
}

/// „Kérdezd Atlastól": a full-width row above the bar, and the long field in the middle of the folded row.
/// Atlas's orb on the left; the mic and the global „+” on the right in both placements. Five tabs fill the bar
/// (a sixth item turns into „Továbbiak” on iOS 27), so the „+” lives here and stays when the bar folds.
private struct AskAtlasAccessory: View {
    let onAsk: () -> Void
    let onPlus: () -> Void
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    var body: some View {
        HStack(spacing: 4) {
            Button(action: onAsk) {
                HStack(spacing: 10) {
                    GLAtlasOrb(size: placement == .inline ? 22 : 26)
                    Text("Kérdezd Atlastól").font(GLType.callout).foregroundStyle(GL.ink2).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Image(systemName: "mic.fill").font(.callout.weight(.medium)).foregroundStyle(GL.azure)
                        .frame(width: 32)
                }
                .padding(.leading, 14)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Kérdezd Atlastól")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal; ott gépelhetsz vagy diktálhatsz")
            .accessibilityAddTraits(.isButton)
            Capsule().fill(GL.hairline).frame(width: 1.5, height: 20).accessibilityHidden(true)
            Button(action: onPlus) {
                Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).foregroundStyle(GL.azure)
                    .frame(width: 44).frame(maxHeight: .infinity).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 6)
            .accessibilityLabel("Rögzítés")
            .accessibilityHint("Étel, edzés, sport, víz vagy napló gyors rögzítése")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
