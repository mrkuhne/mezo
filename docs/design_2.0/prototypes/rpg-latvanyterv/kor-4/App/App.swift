// Throwaway prototype (mezo-r36n9.247.1), simulator only. Launch argument -screen 1…19 opens one screen directly.
import SwiftUI

let S = UIScreen.main.bounds.width / 220      // points per art pixel at full width

@main struct RpgWorld: App {
    @State private var nav = Nav()
    var body: some Scene {
        WindowGroup { Root().environment(nav).preferredColorScheme(.dark).tint(C.amber) }
    }
}

struct Root: View {
    @Environment(Nav.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var ready = false

    var body: some View {
        @Bindable var nav = nav
        ZStack(alignment: .bottom) {
            C.ground.ignoresSafeArea()
            ForEach(0..<4, id: \.self) { i in
                if nav.tab == i {
                    NavigationStack(path: $nav.paths[i]) {
                        root(i).navigationDestination(for: Route.self) { page($0) }
                    }
                    .transition(.opacity)
                }
            }
            if !inChat { TabBar().transition(.opacity) }
            if let toast = nav.toast { Toast(text: toast).padding(.bottom, 96) }
        }
        .blur(radius: nav.covering ? 14 : 0)
        .scaleEffect(nav.covering && !still ? 1.02 : 1)
        .animation(still ? nil : .smooth(duration: 0.35), value: nav.covering)
        .animation(still ? nil : .smooth(duration: 0.25), value: nav.toast)
        .animation(still ? nil : .smooth(duration: 0.25), value: nav.tab)
        .sheet(item: $nav.sheet) { kind in
            switch kind {
            case .quick: QuickLog().presentationDetents([.large])
            case .food: FoodSheet()
            }
        }
        .onChange(of: nav.sheet) { _, s in nav.covering = s != nil }
        .fullScreenCover(item: $nav.cover) { kind in
            switch kind {
            case .workout: Player()
            case .checkin: CheckIn()
            }
        }
        .onAppear { if !ready { ready = true; open(UserDefaults.standard.integer(forKey: "screen")) } }
    }

    private var inChat: Bool { if case .chat = nav.paths[nav.tab].last { true } else { false } }

    @ViewBuilder private func root(_ i: Int) -> some View {
        switch i {
        case 0: Village()
        case 1: CastGallery()
        case 2: Journal()
        default: Character()
        }
    }

    @ViewBuilder private func page(_ r: Route) -> some View {
        switch r {
        case .place(.vaskoho): GymRoom()
        case .place(.kantin): Canteen()
        case .place(let p): PlacePage(place: p)
        case .profile(let w): Profile(who: .of(w))
        case .chat(let w, let q): Chat(who: .of(w), ask: q)
        case .sleep: SleepPage()
        case .stats: Stats()
        case .season: Season()
        }
    }

    private func open(_ n: Int) {
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) {
            switch n {
            case 2: nav.tab = 1
            case 3: nav.tab = 1; nav.paths[1] = [.profile(.vilma)]
            case 4: nav.tab = 1; nav.paths[1] = [.chat(.szunya, "Mitől aludtam jobban?")]
            case 5: nav.paths[0] = [.place(.vaskoho)]
            case 6, 7, 8, 9: nav.paths[0] = [.place(.vaskoho)]; nav.cover = .workout
            case 10: nav.paths[0] = [.place(.kantin)]
            case 11, 12: nav.paths[0] = [.place(.kantin)]; nav.sheet = .food
            case 13: nav.sheet = .quick
            case 14: nav.cover = .checkin
            case 15: nav.paths[0] = [.sleep]
            case 16: nav.tab = 3; nav.paths[3] = [.stats]
            case 17: nav.paths[0] = [.season]
            case 18: nav.tab = 2
            case 19: nav.tab = 3
            case 20...28: nav.paths[0] = [.place(Place.allCases[n - 20])]
            default: break
            }
        }
    }
}

struct Toast: View {
    let text: String
    var body: some View {
        Text(text).ty(14.5, .medium).foregroundStyle(.white).multilineTextAlignment(.center)
            .padding(.horizontal, 20).padding(.vertical, 13).glass(24, dark: 0.6).padding(.horizontal, 28)
            .transition(.opacity).accessibilityAddTraits(.updatesFrequently)
    }
}

/// Four places in a floating glass capsule, and the „+" on its own.
struct TabBar: View {
    @Environment(Nav.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var ns
    private let items: [(Glyph, String)] = [(.valley, "Völgy"), (.people, "Társak"), (.book, "Napló"), (.me, "Te")]

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(items.indices, id: \.self) { i in
                    Button {
                        if nav.tab == i { nav.paths[i] = [] }
                        withAnimation(still ? nil : .snappy(duration: 0.32)) { nav.tab = i }
                    } label: {
                        VStack(spacing: 3) {
                            Icon(items[i].0, 22, .white.opacity(nav.tab == i ? 1 : 0.7))
                            Text(items[i].1).ty(11, .medium, cap: 1.2).lineLimit(1).minimumScaleFactor(0.8)
                                .foregroundStyle(.white.opacity(nav.tab == i ? 1 : 0.75))
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background { if nav.tab == i { Capsule().fill(.black.opacity(0.5)).matchedGeometryEffect(id: "tab", in: ns) } }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain).accessibilityLabel(items[i].1).accessibilityAddTraits(nav.tab == i ? .isSelected : [])
                }
            }
            .padding(5).glass(34, dark: 0.35)
            Button { nav.sheet = .quick } label: { Icon(.plus, 25).frame(width: 64, height: 64) }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(C.ember.opacity(0.75)).interactive(), in: .circle)
                .accessibilityLabel("Rögzítés")
        }
        .padding(.horizontal, 16).padding(.top, 30).padding(.bottom, 2)
        .background(alignment: .bottom) {
            Rectangle().fill(.ultraThinMaterial)
                .mask(LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .top, endPoint: .bottom))
                .ignoresSafeArea().allowsHitTesting(false)
        }
    }
}
