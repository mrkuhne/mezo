import SwiftUI
import RpgCore
import RpgDesign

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

/// The RPG frame's home (replaces Boop's ring, `KezdolapView`). Build step 1 holds the routing; build step 2 puts the
/// living valley in front of it.
struct RpgHome: View {
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.openCapture) private var openCapture
    @Environment(\.setRoomOpen) private var setRoomOpen
    @State private var route: KezdolapRoute?

    var body: some View {
        ZStack {
            home.allowsHitTesting(route == nil).accessibilityHidden(route != nil)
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

    /// Build step 1's stand-in for the valley: one row per area and the chat.
    private var home: some View {
        NKSkyScreen(hue: .alvas, onBack: nil) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Boop RPG").nkFont(32, design: .serif).foregroundStyle(.white).padding(.top, 40)
                ForEach(Self.rows, id: \.0) { row in
                    NKPill(row.0, primary: false) { go(row.1) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    static let rows: [(String, BoopDestination)] = [
        ("Edzés", .room(RoomEntry(.mozgas))), ("Étel", .room(RoomEntry(.fuel))), ("Sport", .room(RoomEntry(.sport))),
        ("Súly", .room(RoomEntry(.suly))), ("Alvás", .room(RoomEntry(.alvas))), ("Energia", .room(RoomEntry(.pulzus))),
        ("Napló", .nap(.napok)), ("Boop", .chat),
    ]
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
