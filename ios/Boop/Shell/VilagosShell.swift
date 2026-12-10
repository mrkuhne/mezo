import SwiftUI
import BoopCore
import BoopDesign

/// **The new shell** (spec §5.1, §11, `mezo-r36n9.288.3`): four tabs — Ma · Napló · Edzés · Test — a separate „+",
/// and the „Kérdezd Boopot" bar on every tab. It is the native tab bar (`mezo-r36n9.288.18`): scrolling down on any
/// tab folds it into one row — the tab's icon · Kérdezd Boopot · „+" — and scrolling up or a tap on the icon opens it. Rooms, score pages and the chat lie over the tabs as layers (never as
/// presentations: the shell's own sheets and covers must stay free to present — boop-ios.md §9). Every destination
/// goes through `shellPlace(for:)`, which answers nil for a hidden area.
///
/// Napló, Edzés and Test are placeholders until S3–S5: they open today's Napok list, the Edzés room, and the Alvás
/// and Súly rooms, so nothing of the core is lost.
struct VilagosShell: View {
    @SceneStorage("vtab") private var tabRaw = VKTab.ma.rawValue
    @State private var room: RoomEntry?
    @State private var score: ScoreKind?
    @State private var chat = false
    /// The Testadatok és célok layer (`mezo-r36n9.288.29`): the page, or the Heti tanulás page from Ma's Monday card.
    @State private var testadatok: TDLayerStart?
    /// „A heted” (mezo-r36n9.320): the weekly page, from Ma's Monday scene or the Napló row; its Heti tanulás opens above it.
    @State private var aHeted = false
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?

    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tab: VKTab { VKTab(rawValue: tabRaw) ?? .ma }
    private var shellSelection: Binding<ShellTab> {
        Binding(get: { .tab(tab) }, set: { v in
            switch v {
            case .tab(let t): select(t)
            case .plus: openCapture()
            }
        })
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VK.ground.ignoresSafeArea()
            TabView(selection: shellSelection) {
                ForEach(VKTab.allCases) { t in
                    Tab(t.title, systemImage: t.symbol, value: ShellTab.tab(t)) {
                        tabPage(t)
                            .overlay(alignment: .bottom) { BarFloor() }
                            .accessibilityHidden(overlayUp)
                    }
                }
                // the „+" is a separate circle on the right of the bar and stays there when the bar folds (iOS 27's
                // prominent tab; iOS 26 falls back to the search role); selecting it never switches, it opens capture
                Tab("Rögzítés", systemImage: "plus", value: ShellTab.plus, role: plusRole) { Color.clear }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .tabViewBottomAccessory { AskBoopAccessory { open(.chat) } }
            .tint(VK.ink)
            .accessibilityHidden(overlayUp)

            if let room {
                roomPage(room)
                    .environment(\.nkFloatingPlus, true)
                    .accessibilityHidden(score != nil || chat)
                    .transition(layerTransition)
                    .zIndex(2)
                VKFloatingPlus(raised: true) { openCapture() }.accessibilityHidden(score != nil || chat).zIndex(3)
            }
            if aHeted, let aHetedStore {
                AHetedPage(store: aHetedStore, onClose: { close { aHeted = false } }, onHeti: { openTestadatok(.het) })
                    .accessibilityHidden(testadatok != nil || score != nil || chat)
                    .transition(layerTransition)
                    .zIndex(3.4)
            }
            if let testadatok {
                TestadatokRoot(start: testadatok, onClose: { close { self.testadatok = nil } })
                    .accessibilityHidden(score != nil || chat)
                    .transition(layerTransition)
                    .zIndex(3.5)
            }
            if let score {
                ScoreDetailPage(kind: score, onBack: { close { self.score = nil } }, onChat: { open(.chat) })
                    .accessibilityHidden(chat)
                    .transition(layerTransition)
                    .zIndex(4)
            }
            if chat {
                BoopTabView(onBack: { close { chat = false } })
                    .transition(layerTransition)
                    .zIndex(5)
            }
        }
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { if let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout" (rest-over notification, Lock Screen card): the player lives on the Edzés tab, which
        // stays mounted once opened (TabView keeps it) — bring it up so the player opens there, not over another tab
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    private var plusRole: TabRole {
        if #available(iOS 27.0, *) { .prominent } else { .search }
    }

    private var overlayUp: Bool { room != nil || score != nil || chat || testadatok != nil || aHeted }
    private var layerTransition: AnyTransition { reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity) }

    @ViewBuilder private func tabPage(_ t: VKTab) -> some View {
        switch t {
        case .ma:
            MaPage(onScore: { k in open(.score(k)) }, onTab: select, onRoom: { open(.room($0, over: nil)) },
                   onChat: { open(.chat) }, onHeti: { openTestadatok(.het) }, onHeted: openAHeted)
        case .naplo:
            NaploPage(onTab: select, onHeted: openAHeted)   // S3 (`mezo-r36n9.288.5`)
        case .edzes:
            #if DEBUG
            if let v = EdzesFulFixture.asked { EdzesFulFixtureTab(variant: v) } else { edzesTab }
            #else
            edzesTab
            #endif
        case .test:
            TestTab(onSleep: { open(.room(RoomEntry(.alvas), over: .test)) },
                    onWeight: { open(.room(RoomEntry(.suly), over: .test)) },
                    onTestadatok: { openTestadatok(.page) })
        }
    }

    private var edzesTab: some View {
        NapView(initialRoom: .mozgas, onHome: { select(.ma) })
            .environment(\.roomEntry, RoomEntry(.mozgas))
            .environment(\.edzesVilagos, true)
    }

    @ViewBuilder private func roomPage(_ entry: RoomEntry) -> some View {
        if entry.hue == .fuel {   // the Kaja page (mezo-r36n9.288.8)
            KajaRoot(onClose: { close { room = nil } })
        } else { roomPageReal(entry) }
    }

    @ViewBuilder private func roomPageReal(_ entry: RoomEntry) -> some View {
        NapView(initialRoom: entry.hue, onHome: { close { room = nil } })
            .environment(\.roomEntry, entry)
            .environment(\.closeRoom, { close { room = nil } })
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
        let anim: Animation = reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.35)
        withAnimation(anim) {
            switch place {
            case .tab(let t):
                room = nil; score = nil; chat = false; testadatok = nil
                select(t)
            case .room(let e, let over):
                if let over { select(over) }
                score = nil
                room = e
            case .score(let k): score = k
            case .chat: chat = true
            }
        }
    }

    private func openAHeted() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.35)) { aHeted = true }
    }

    private func openTestadatok(_ start: TDLayerStart) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.35)) { testadatok = start }
    }

    private func close(_ change: () -> Void) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.3), change)
    }

    #if DEBUG
    /// Simulator review: `-vtab ma|naplo|edzes|test`, `-previewScore terheles|regeneracio|alvas`, `-previewLayer chat`.
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "vtab").flatMap(VKTab.init(rawValue:)) { select(t) }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { score = k }
        if d.string(forKey: "previewLayer") == "chat" { chat = true }
        // `-previewAHeted page|reward|empty|offline` opens „A heted” over Ma; `card` / `naplo` show the entry points
        switch d.string(forKey: "previewAHeted") {
        case "page", "reward", "empty", "offline": select(.ma); aHeted = true
        case "naplo": select(.naplo)
        default: break
        }
        // `-previewTestadatok page|wizard|het` opens the Testadatok layer over Test; `macard` / `empty` show Ma / Test
        switch d.string(forKey: "previewTestadatok") {
        case "page": select(.test); testadatok = .page
        case "wizard": select(.test); testadatok = .wizard
        case "het": select(.test); testadatok = .het
        case "macard": select(.ma)
        case "empty", "nudge": select(.test); if d.string(forKey: "tdOpen") == "page" { testadatok = .page }
        default: break
        }
        if let h = d.string(forKey: "previewRoom") {
            let hue: Hue? = switch h { case "alvas": .alvas; case "suly": .suly; case "etel": .fuel; case "sport": .sport; default: nil }
            if let hue { room = RoomEntry(hue) }
        }
    }
    #endif
}

/// The shell's tab values: the four tabs and the „+" (never really selected).
enum ShellTab: Hashable { case tab(VKTab), plus }

/// „Kérdezd Boopot" as the tab bar's bottom accessory: a full-width row above the bar, and the middle of the one
/// folded row once the page scrolls down (iOS moves it inline).
private struct AskBoopAccessory: View {
    let onAsk: () -> Void
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    var body: some View {
        Button(action: onAsk) {
            HStack(spacing: 10) {
                VKBoopDot(size: placement == .inline ? 22 : 26)
                Text("Kérdezd Boopot").font(.body).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if placement != .inline {
                    Image(systemName: "mic").font(.body.weight(.medium)).foregroundStyle(VK.ink3)
                }
            }
            .padding(.horizontal, 14)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kérdezd Boopot")
        .accessibilityHint("Megnyitja a beszélgetést Booppal")
        .accessibilityAddTraits(.isButton)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// Under the bar, over the page: the page fades into the ground and a soft green → amber glow lights the bar from
/// below (the look of the old bar), so busy content never reads through the glass.
private struct BarFloor: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [VK.ground.opacity(0), VK.ground.opacity(0.85), VK.ground.opacity(0.97)],
                           startPoint: .top, endPoint: .init(x: 0.5, y: 0.6))
                .frame(height: 150)
            Ellipse().fill(LinearGradient(colors: [VK.regen2.opacity(0.22), VK.terheles2.opacity(0.18)],
                                          startPoint: .leading, endPoint: .trailing))
                .frame(height: 90).blur(radius: 40).offset(y: 50)
        }
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
