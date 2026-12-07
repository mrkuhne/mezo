import SwiftUI
import BoopCore
import BoopDesign

/// **The new shell** (spec §5.1, §11, `mezo-r36n9.288.3`): four tabs — Ma · Napló · Edzés · Test — a separate „+",
/// and the „Kérdezd Boopot" bar on every tab. Rooms, score pages and the chat lie over the tabs as layers (never as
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
    /// Tabs opened at least once stay alive (the Edzés room keeps its place); the others are not built at launch.
    @State private var visited: Set<VKTab> = []

    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tab: VKTab { VKTab(rawValue: tabRaw) ?? .ma }
    private var tabBinding: Binding<VKTab> { Binding(get: { tab }, set: { select($0) }) }

    var body: some View {
        ZStack(alignment: .bottom) {
            VK.ground.ignoresSafeArea()
            ForEach(VKTab.allCases) { t in
                if t == tab || visited.contains(t) {
                    tabPage(t)
                        .opacity(t == tab ? 1 : 0)
                        .allowsHitTesting(t == tab)
                        .accessibilityHidden(t != tab || overlayUp)
                }
            }
            VKBottomChrome(tab: tabBinding, onAsk: { open(.chat) }, onPlus: openCapture)
                .ignoresSafeArea(.keyboard, edges: .bottom)   // stays under the keyboard (Napló's journal field, S3)
                .opacity(overlayUp ? 0 : 1)
                .allowsHitTesting(!overlayUp)
                .accessibilityHidden(overlayUp)

            if let room {
                roomPage(room)
                    .environment(\.nkFloatingPlus, true)
                    .accessibilityHidden(score != nil || chat)
                    .transition(layerTransition)
                    .zIndex(2)
                NKFloatingPlus(raised: true) { openCapture() }.accessibilityHidden(score != nil || chat).zIndex(3)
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
        .onAppear { visited.insert(tab) }
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { if let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        // „back to the workout" (rest-over notification, Lock Screen card): the player lives on the Edzés tab, which
        // stays mounted once visited — bring it up so the player opens there, not over another tab
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { open(.tab(.edzes)) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    private var overlayUp: Bool { room != nil || score != nil || chat }
    private var layerTransition: AnyTransition { reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity) }

    @ViewBuilder private func tabPage(_ t: VKTab) -> some View {
        switch t {
        case .ma:
            MaPage(onScore: { k in open(.score(k)) }, onTab: select, onRoom: { open(.room($0, over: nil)) },
                   onChat: { open(.chat) })
        case .naplo:
            NaploPage(onTab: select)   // S3 (`mezo-r36n9.288.5`)
        case .edzes:
            NapView(initialRoom: .mozgas, onHome: { select(.ma) })
                .environment(\.roomEntry, RoomEntry(.mozgas))
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 150) }
        case .test:
            #if DEBUG
            TestPage(state: .preview(UserDefaults.standard.string(forKey: "previewTest") ?? "default"),
                     onSleep: { open(.room(RoomEntry(.alvas), over: .test)) }, onSleepLog: {},
                     onWeight: { open(.room(RoomEntry(.suly), over: .test)) }, onWeightLog: {})
            #else
            TestPlaceholder { open(.room(RoomEntry($0), over: .test)) }
            #endif
        }
    }

    @ViewBuilder private func roomPage(_ entry: RoomEntry) -> some View {
        NapView(initialRoom: entry.hue, onHome: { close { room = nil } })
            .environment(\.roomEntry, entry)
            .environment(\.closeRoom, { close { room = nil } })
    }

    private func select(_ t: VKTab) {
        visited.insert(t)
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
                room = nil; score = nil; chat = false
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
        if let h = d.string(forKey: "previewRoom") {
            let hue: Hue? = switch h { case "alvas": .alvas; case "suly": .suly; case "etel": .fuel; case "sport": .sport; default: nil }
            if let hue { room = RoomEntry(hue) }
        }
    }
    #endif
}

/// Test — a clean placeholder until S5 (spec §5.7): the two core rooms that will lead the tab, Alvás and Súly.
struct TestPlaceholder: View {
    let open: (Hue) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                Text("Test").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 12).padding(.horizontal, 4)
                door(icon: "moon.fill", title: "Alvás", text: "Az éjszakáid, a mélyalvás, a lefekvési cél.", hue: .alvas, color: VK.alvas2)
                door(icon: "scalemass.fill", title: "Súly", text: "A mérések, a trend és a testösszetétel.", hue: .suly, color: VK.regen2)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 170)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }

    private func door(icon: String, title: String, text: String, hue: Hue, color: Color) -> some View {
        Button { open(hue) } label: {
            VKCard {
                VStack(alignment: .leading, spacing: 10) {
                    VKCardHead(icon: icon, title: title)
                    Text(text).font(.body).foregroundStyle(VK.ink.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .overlay(alignment: .topTrailing) {
                Circle().fill(color.opacity(0.35)).frame(width: 60, height: 60).blur(radius: 30).allowsHitTesting(false)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(text)")
        .accessibilityAddTraits(.isButton)
    }
}
