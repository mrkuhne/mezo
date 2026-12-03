import SwiftUI
import RpgCore
import RpgDesign
import RpgWorld

/// What a room route opens in the RPG frame (mezo-r36n9.247.2, spec §4.6). The six areas open straight away: no
/// morning brief, no Health and no network is asked for first (`.261`, KER-077 under #183). Everything outside the six
/// areas shows the one line that the part is in Boop (#182).
enum RpgRoomPage: Equatable {
    case edzes, etel, sport, suly
    /// Alvás and Energia are Boop's generic area room, fed by the morning brief (spec §4.6).
    case brief(Hue)
    case napok
    case chat
    case inBoop(String)

    /// The page for a destination. Pure, so the frame's routing is tested without a view.
    static func page(for route: KezdolapRoute) -> RpgRoomPage {
        switch route {
        case .chat: return .chat
        case .inBoop(let what): return .inBoop(what)
        case .nap(.napok): return .napok
        case .nap: return .inBoop("A Nap oldal")
        case .room(let entry):
            switch entry.hue {
            case .mozgas: return .edzes
            case .fuel: return .etel
            case .sport: return .sport
            case .suly: return .suly
            case .alvas, .pulzus: return .brief(entry.hue)
            case .evad: return .inBoop("Az Évad")
            case .forma: return .inBoop("A Forma")
            case .penz: return .inBoop("A Pénz")
            case .level: return .inBoop("A Levél")
            }
        }
    }
}

/// The RPG frame's home (replaces Boop's ring, `KezdolapView`): the living valley (spec §4.1). A place opens its scene,
/// a character its area, Boop the chat; the rooms open over it and close back to it.
struct RpgHome: View {
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(WeatherStore.self) private var weather: WeatherStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.openAccount) private var openAccount
    @Environment(\.setRoomOpen) private var setRoomOpen
    @Environment(\.scenePhase) private var phase
    @State private var route: KezdolapRoute?
    @State private var world = LivingState()

    var body: some View {
        ZStack {
            WorldHome(world: world, covering: route != nil, onSettings: { openAccount() }) { door in go(RpgWorldDoors.destination(for: door)) }
                .allowsHitTesting(route == nil).accessibilityHidden(route != nil)
            if let route {
                page(RpgRoomPage.page(for: route), entry: route)
                    .environment(\.nkFloatingPlus, route != .chat)
                    .transition(.opacity)
            }
            if route != .chat {
                NKFloatingPlus(raised: route != nil) { openCapture() }
            }
        }
        .background { if let morning { MorningTriggers(store: morning) } }
        .onAppear { if let d = router?.takeDestination() { go(d) } }
        .onChange(of: router?.destination) { _, d in if d != nil, let d = router?.takeDestination() { go(d) } }
        .task(id: phase) {
            guard phase == .active else { return }
            while !Task.isCancelled {
                await weather?.refresh()
                feedSky()
                try? await Task.sleep(for: .seconds(15 * 60))
            }
        }
        .onChange(of: weather?.city) { _, _ in feedSky(); Task { await weather?.refresh(); feedSky() } }
    }

    /// The sky follows his city: real sunrise and sunset, and the weather; nothing without a city.
    private func feedSky() {
        world.weather = weather?.current ?? .clear
        world.sun = weather?.coord.flatMap { SunTimes.hours(for: Date(), at: $0) }
    }

    private var back: @MainActor @Sendable () -> Void { { withAnimation(.easeInOut(duration: 0.3)) { route = nil }; setRoomOpen(false) } }

    private func go(_ d: BoopDestination) {
        withAnimation(.easeInOut(duration: 0.3)) { route = KezdolapRoute(d) }
    }

    @ViewBuilder private func page(_ page: RpgRoomPage, entry: KezdolapRoute) -> some View {
        let roomEntry: RoomEntry? = if case .room(let e) = entry { e } else { nil }
        switch page {
        case .edzes: EdzesRoom().environment(\.closeRoom, back).environment(\.roomEntry, roomEntry)
        case .etel: EtelRoom().environment(\.closeRoom, back).environment(\.roomEntry, roomEntry)
        case .sport: SportRoom().environment(\.closeRoom, back).environment(\.roomEntry, roomEntry)
        case .suly: SulyRoom().environment(\.closeRoom, back).environment(\.roomEntry, roomEntry)
        case .brief(let hue): NapView(initialRoom: hue, onHome: back).environment(\.roomEntry, roomEntry)
        case .napok: NapokOnlyRoom(brief: morning?.brief, onBack: back, onMa: back)
        case .chat: BoopTabView(onBack: back)
        case .inBoop(let what): InBoopPage(what: what, onBack: back)
        }
    }
}

/// The world's doors onto the frame's rooms. Pure, so the table is tested without a view.
enum RpgWorldDoors {
    static let allAreas = WorldArea.allCases
    static func destination(for door: WorldDoor) -> BoopDestination {
        switch door {
        case .chat: .chat
        case .inBoop(let what): .inBoop(what)
        case .naplo: .nap(.napok)
        case .area(let a):
            switch a {
            case .edzes: .room(RoomEntry(.mozgas))
            case .etel: .room(RoomEntry(.fuel))
            case .sport: .room(RoomEntry(.sport))
            case .suly: .room(RoomEntry(.suly))
            case .alvas: .room(RoomEntry(.alvas))
            case .energia: .room(RoomEntry(.pulzus))
            }
        }
    }
}

/// A door that leaves the six areas (#182): one line, no jump (Boop registers no URL scheme).
struct InBoopPage: View {
    let what: String
    let onBack: @MainActor @Sendable () -> Void
    var body: some View {
        NKSkyScreen(hue: .forma, onBack: onBack) {
            VStack(spacing: 12) {
                Spacer(minLength: 200)
                Text("\(what) a Boop appban van.").nkFont(24, design: .serif).foregroundStyle(.white).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
