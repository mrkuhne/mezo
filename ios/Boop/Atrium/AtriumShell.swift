import SwiftUI
import BoopCore
import BoopDesign

/// **The Atrium shell** (design experiment, mezo-r36n9.428): five equal main pages — Ma · Étel · Napló · Edzés · Test —
/// under one shared ATLAS header, with the Atrium's own bottom navigation (dock · Atlas · „+").
///
/// It keeps `VilagosShell`'s routing word for word where it can: each tab has its own navigation stack of the same
/// `ShellPage`s, every outside destination goes through `shellPlace(for:)`, `MorningTriggers` stays on the shell, and
/// the shell's sheets and covers stay on `ShellView`. What differs: the tab bar is hidden and replaced by `AtriumBar`,
/// the header is the shell's (one component for all five pages), the selected day is shared, and food is a tab — a
/// request for the fuel room selects Étel instead of pushing a page.
struct AtriumShell: View {
    @SceneStorage("atab") private var tabRaw = ATRoom.ma.rawValue
    @State private var paths: [ATRoom: [ShellPage]] = [:]
    @State private var chrome = AtriumChrome()
    /// What the Étel page should open on when it was asked for by name (the weekly menu or the shopping list).
    @State private var etelStart: KajaRoot.Week?
    @State private var calendarOpen = false
    @Namespace private var zoom
    @Environment(AHetedStore.self) private var aHetedStore: AHetedStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @AppStorage("atriumContrastSlider") private var contrastSlider = false
    @Environment(\.openAccount) private var openAccount
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var room: ATRoom { chrome.room }
    private var selection: Binding<ATRoom> {
        Binding(get: { chrome.room }, set: { select($0) })
    }
    private func path(_ r: ATRoom) -> Binding<[ShellPage]> {
        Binding(get: { paths[r] ?? [] }, set: { paths[r] = $0 })
    }
    /// The shared header and bar belong to the five main pages only: a pushed page brings its own.
    private var chromeShown: Bool { (paths[room] ?? []).isEmpty && chrome.rootShown[room] != false }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                AT.wall.ignoresSafeArea()
                TabView(selection: selection) {
                    ForEach(ATRoom.allCases) { r in
                        Tab(value: r) {
                            NavigationStack(path: path(r)) {
                                roomPage(r)
                                    .environment(\.atriumHosted, true)
                                    .background { AtriumRoomBackdrop(room: r) }
                                    .onAppear { chrome.rootShown[r] = true }
                                    .onDisappear { if (paths[r] ?? []).isEmpty, chrome.room == r { chrome.rootShown[r] = false } }
                                    .toolbar(.hidden, for: .navigationBar)
                                    .toolbarVisibility(.hidden, for: .tabBar)
                                    .navigationDestination(for: ShellPage.self) { p in
                                        shellPage(p).environment(\.atriumHosted, false).tint(nil).vkZoomPage(p).vkPage()
                                    }
                            }
                            .vkZoomScope(zoom)
                        }
                    }
                }
            }
            .overlay(alignment: .top) {
                if chromeShown {
                    AtriumHeader(onAccount: { openAccount() })
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) {
                if chromeShown {
                    ZStack(alignment: .bottom) {
                        AtriumBarFloor()
                        AtriumBar(onSelect: { select($0) }, onAsk: { open(.chat) }, onPlus: { openCapture() })
                    }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 24)))
                }
            }
            .overlay(alignment: .bottom) {
                if contrastSlider && chromeShown {
                    ATContrastSlider().padding(.horizontal, 20).padding(.bottom, AT.barRoom + 6)
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.18) : ATMotion.nav, value: chromeShown)
            .onAppear { chrome.width = geo.size.width; chrome.topInset = geo.safeAreaInsets.top }
            .onChange(of: geo.size.width) { _, w in chrome.width = w }
            .onChange(of: geo.safeAreaInsets.top) { _, t in chrome.topInset = t }
        }
        .environment(chrome)
        .onChange(of: chrome.calendarAsk) { _, _ in calendarOpen = true }
        .sheet(isPresented: $calendarOpen) {
            AtriumCalendarSheet().environment(chrome)
        }
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear {
            if let r = ATRoom(rawValue: tabRaw) { chrome.room = r }
            if let d = router?.takeDestination() { route(d) }
        }
        .onChange(of: chrome.room) { _, r in tabRaw = r.rawValue }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { route(d) } }
        .onChange(of: router?.workoutAsked) { _, asked in if asked == true { paths = [:]; select(.edzes) } }
        #if DEBUG
        .onAppear(perform: applyPreview)
        #endif
    }

    // MARK: Pages

    @ViewBuilder private func roomPage(_ r: ATRoom) -> some View {
        switch r {
        case .ma:
            AtriumMa(onScore: { k in open(.score(k)) }, onSelect: { select($0) },
                     onRoom: { open(.room($0, over: nil)) }, onChat: { open(.chat) },
                     onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
        case .etel:
            KajaRoot(onClose: { select(.ma) }, start: etelStart)
        case .naplo:
            NaploPage(onTab: { select(room(for: $0)) }, onHeted: { push(.aHeted) })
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

    /// A page pushed onto a tab's stack: exactly the baseline's pages.
    @ViewBuilder private func shellPage(_ p: ShellPage) -> some View {
        switch p {
        case .room(let entry):
            roomPageReal(entry)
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

    @ViewBuilder private func roomPageReal(_ entry: RoomEntry) -> some View {
        if entry.hue == .fuel {
            KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
        } else {
            NapView(initialRoom: entry.hue, onHome: pop)
                .environment(\.roomEntry, entry)
                .environment(\.closeRoom, pop)
        }
    }

    // MARK: Routing (as in VilagosShell)

    /// The screen one of the chat's cards points to; the server's closed list of names.
    private func openScreen(_ name: String) {
        switch name {
        case "ma": open(.tab(.ma))
        case "naplo": open(.tab(.naplo))
        case "edzes": open(.tab(.edzes))
        case "test": open(.tab(.test))
        case "etel": goEtel(nil)
        case "lista": goEtel(.list)
        case "menu": goEtel(.menu)
        case "alvas": push(.room(RoomEntry(.alvas)))
        case "suly": push(.room(RoomEntry(.suly)))
        case "testadatok": push(.testadatok(.page))
        case "a_heted": push(.aHeted)
        default: break
        }
    }

    private func goEtel(_ start: KajaRoot.Week?) {
        paths = [:]
        etelStart = start
        select(.etel)
    }

    private func select(_ r: ATRoom) {
        if reduceMotion { chrome.select(r) } else { withAnimation(ATMotion.page) { chrome.select(r) } }
    }

    private func room(for t: VKTab) -> ATRoom {
        switch t { case .ma: .ma; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }

    private func route(_ d: BoopDestination) {
        guard let place = shellPlace(for: d) else { return }
        open(place)
    }

    private func open(_ place: ShellPlace) {
        switch place {
        case .tab(let t):
            paths = [:]
            select(room(for: t))
        case .room(let e, let over):
            if e.hue == .fuel { goEtel(e.sub.flatMap(KajaRoot.Week.init(rawValue:))); return }
            let target = over.map(room(for:))
            if let target { select(target) }
            push(.room(e), on: target ?? room)
        case .score(let k): push(.score(k))
        case .chat: push(.chat)
        }
    }

    private func push(_ p: ShellPage, on target: ATRoom? = nil) {
        let t = target ?? room
        var stack = paths[t] ?? []
        guard stack.last != p else { return }
        stack.append(p)
        paths[t] = stack
    }

    private func pop() {
        guard var stack = paths[room], !stack.isEmpty else { return }
        stack.removeLast()
        paths[room] = stack
    }

    #if DEBUG
    /// The demo autopilot (`-atriumDemo YES`) for the screen recordings: the same calls a finger makes — scroll the
    /// page (the bar folds, the header settles), scroll back, walk the five tabs, pick yesterday and come back, open a
    /// score page and close it, fold the bar again and restore it with a tap on the icon.
    private func demo() async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        await wait(4)
        chrome.askScroll(560); await wait(2.6)
        chrome.askScroll(0); await wait(2.2)
        for r in [ATRoom.etel, .naplo, .edzes, .test] { select(r); await wait(2.6) }
        if let y = Calendar.current.date(byAdding: .day, value: -1, to: Date()) {
            withAnimation(ATMotion.nav) { chrome.pick(y) }; await wait(2.6)
            withAnimation(ATMotion.nav) { chrome.goToday() }; await wait(2)
        }
        select(.ma); await wait(2.2)
        push(.score(.regeneracio)); await wait(3)
        pop(); await wait(2.4)
        chrome.askScroll(560); await wait(2.4)
        withAnimation(ATMotion.nav) { chrome.expandBar() }; await wait(2)
        chrome.askScroll(0); await wait(2)
    }

    /// Simulator review: `-vtab ma|etel|naplo|edzes|test`, `-previewScore …`, `-previewLayer chat`, `-previewRoom …`,
    /// `-atriumScroll 560` (scroll the page: the bar folds), `-atriumDay 2` (the shared day N days back),
    /// `-atriumCalendar YES`, `-atriumDemo YES` (the recording autopilot).
    private func applyPreview() {
        let d = UserDefaults.standard
        if let t = d.string(forKey: "vtab").flatMap(ATRoom.init(rawValue:)) { chrome.room = t }
        if let k = d.string(forKey: "previewScore").flatMap(ScoreKind.init(rawValue:)) { push(.score(k)) }
        if d.string(forKey: "previewLayer") == "chat" { push(.chat) }
        switch d.string(forKey: "previewAHeted") {
        case "page", "reward", "empty", "offline": chrome.room = .ma; push(.aHeted, on: .ma)
        case "naplo": chrome.room = .naplo
        default: break
        }
        switch d.string(forKey: "previewTestadatok") {
        case "page": chrome.room = .test; push(.testadatok(.page), on: .test)
        case "wizard": chrome.room = .test; push(.testadatok(.wizard), on: .test)
        case "het": chrome.room = .test; push(.testadatok(.het), on: .test)
        case "macard": chrome.room = .ma
        case "empty", "nudge": chrome.room = .test; if d.string(forKey: "tdOpen") == "page" { push(.testadatok(.page), on: .test) }
        default: break
        }
        if let h = d.string(forKey: "previewRoom") {
            switch h {
            case "alvas": push(.room(RoomEntry(.alvas)))
            case "suly": push(.room(RoomEntry(.suly)))
            case "sport": push(.room(RoomEntry(.sport)))
            case "etel": etelStart = d.string(forKey: "previewRoomSub").flatMap(KajaRoot.Week.init(rawValue:)); chrome.room = .etel
            default: break
            }
        }
        if d.object(forKey: "atriumScroll") != nil {
            let y = CGFloat(d.double(forKey: "atriumScroll"))
            Task { try? await Task.sleep(for: .seconds(3)); chrome.askScroll(y) }
        }
        if d.bool(forKey: "atriumDemo") { Task { await demo() } }
        if d.bool(forKey: "atriumCalendar") { Task { try? await Task.sleep(for: .seconds(3)); calendarOpen = true } }
        if d.object(forKey: "atriumDay") != nil,
           let day = Calendar.current.date(byAdding: .day, value: -abs(d.integer(forKey: "atriumDay")), to: chrome.day) {
            chrome.pick(day)
        }
    }
    #endif
}

/// What stands behind a main page: the wall and the room's window. The same wall and the same arch on every page, so
/// changing pages changes the view in the window, not the room.
struct AtriumRoomBackdrop: View {
    let room: ATRoom
    @Environment(\.colorScheme) private var scheme
    @AppStorage("atriumContrast") private var contrast: Double = 0.62

    /// Round 2 (owner: „1-1ben olyasmi kéne"): the reference's sunlit atrium as a real photograph behind every page,
    /// one view of the same place per page; the crystal tiles float in front of it. Night: the same room, dimmed.
    var body: some View {
        GeometryReader { g in
            Image("at-bg-\(room.rawValue)")
                .resizable().scaledToFill()
                .frame(width: g.size.width, height: g.size.height)
                .clipped()
                .overlay {
                    if scheme == .dark {
                        LinearGradient(colors: [Color(hex: 0x0B100E).opacity(0.62), Color(hex: 0x0B100E).opacity(0.82)],
                                       startPoint: .top, endPoint: .bottom)
                    } else {
                        ZStack {
                            LinearGradient(stops: [.init(color: .white.opacity(0.30 * (1 - 0.7 * contrast)), location: 0), .init(color: .white.opacity(0), location: 0.3),
                                                   .init(color: .white.opacity(0.08 * (1 - contrast)), location: 1)],
                                           startPoint: .top, endPoint: .bottom)
                            // round 3/b: a warm shade over the photo, so the light glass stands out (the contrast slider)
                            Color(hex: 0x6E5A3C).opacity(0.36 * contrast).blendMode(.multiply)
                        }
                    }
                }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The one calendar of the five pages: a month to pick from, and „Ma" to come back. Days after today only where the
/// page can show them (Edzés).
struct AtriumCalendarSheet: View {
    @Environment(AtriumChrome.self) private var chrome
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let future = chrome.allowsFuture[chrome.room] == true
        let today = Calendar.current.startOfDay(for: Date())
        let upper = future ? (Calendar.current.date(byAdding: .month, value: 3, to: today) ?? today) : today
        let lower = Calendar.current.date(byAdding: .year, value: -2, to: today) ?? today
        VStack(spacing: 14) {
            HStack {
                Text("ATLAS").atWordmark().foregroundStyle(AT.goldDeep).accessibilityHidden(true)
                Spacer()
                if !chrome.isToday {
                    ATButton("Vissza a mai napra", kind: .secondary, compact: true) { chrome.goToday(); dismiss() }
                }
            }
            DatePicker("Nap", selection: Binding(get: { chrome.day }, set: { chrome.pick($0); dismiss() }),
                       in: lower...upper, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .environment(\.locale, Locale(identifier: "hu_HU"))
                .tint(AT.sage)
        }
        .padding(.horizontal, AT.margin).padding(.top, 22)
        .presentationDetents([.medium, .large])
        .presentationBackground(AT.floor)
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
    }
}
