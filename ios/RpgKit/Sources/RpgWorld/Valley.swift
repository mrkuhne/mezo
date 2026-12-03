// The valley and its places (mezo-r36n9.247.2, spec §4.1; kor-4 spike `World.swift` §1 and `PlacePage`).
import SwiftUI

enum Route: Hashable { case place(Place) }

/// The world's own navigation: the valley, then one place. Everything that leaves the world goes through `open`.
@MainActor @Observable final class Nav {
    var path: [Route] = []
    /// A sheet or cover is up over the world: the scenes pause and the world goes out of focus.
    var covering = false
    let world: LivingState
    @ObservationIgnored var onDoor: @MainActor (WorldDoor) -> Void
    @ObservationIgnored var onSettings: (@MainActor () -> Void)?

    init(world: LivingState, onDoor: @escaping @MainActor (WorldDoor) -> Void, onSettings: (@MainActor () -> Void)? = nil) {
        self.world = world; self.onDoor = onDoor; self.onSettings = onSettings
    }

    func go(_ r: Route) { path.append(r) }
    func back() { if !path.isEmpty { path.removeLast() } }
    func open(_ door: WorldDoor) { onDoor(door) }
    /// A tap on a place: its scene, or straight to the Boop line when it has none.
    func visit(_ p: Place) { p.hasScene ? go(.place(p)) : open(p.door) }
}

/// The RPG app's home (spec §4.1): the living valley; a place opens its scene, a character its area, Boop the chat.
public struct WorldHome: View {
    @State private var nav: Nav
    private let covering: Bool

    /// - Parameters:
    ///   - world: the one time of day and weather every place shares (the app feeds the sun and the weather).
    ///   - covering: true while one of the app's rooms or sheets is over the world, so the scenes stop.
    ///   - onDoor: opens what the world asks for; the world never knows a room.
    ///   - onSettings: the valley's settings button (city, notifications, account).
    public init(world: LivingState, covering: Bool = false, onSettings: (@MainActor () -> Void)? = nil,
                onDoor: @escaping @MainActor (WorldDoor) -> Void) {
        _nav = State(initialValue: Nav(world: world, onDoor: onDoor, onSettings: onSettings))
        self.covering = covering
    }

    public var body: some View {
        @Bindable var nav = nav
        NavigationStack(path: $nav.path) {
            Valley().navigationDestination(for: Route.self) { r in
                switch r { case .place(let p): PlacePage(place: p) }
            }
        }
        .environment(nav)
        .preferredColorScheme(.dark).tint(C.amber)
        .onAppear { nav.covering = covering }
        .onChange(of: covering) { _, c in nav.covering = c }
    }
}

// MARK: - The valley

struct Valley: View {
    @Environment(Nav.self) private var nav
    var body: some View {
        ScenePage(scene: "s_volgy", head: 400 * S, depth: 420 * S, pinned: true, solid: 0.9, title: "Völgy", root: true) { k in
            ZStack(alignment: .topLeading) {
                LivingTouch(state: nav.world, id: .volgy, scale: k, height: 400 * k)
                VStack(alignment: .leading, spacing: 3) {
                    TimelineView(.everyMinute) { t in Cap(Self.stamp(t.date), .white.opacity(0.8)) }
                    Text("Völgy").title(40).accessibilityAddTraits(.isHeader)
                }
                // A 40 pt heading on the painted hill: any larger and it covers the Csillagvizsgáló.
                .dynamicTypeSize(...DynamicTypeSize.large)
                .padding(.leading, 22).padding(.top, 31 * k)
                if let settings = nav.onSettings {
                    RoundButton(glyph: .me, label: "Beállítások") { settings() }
                        .position(x: 220 * k - 39, y: 31 * k + 23)
                }
                ForEach(Place.allCases.filter { $0.sign != nil }) { p in
                    Button { nav.visit(p) } label: { Color.clear.contentShape(Rectangle()) }
                        .frame(width: p.body.width * k, height: p.body.height * k)
                        .position(x: p.body.midX * k, y: p.body.midY * k).accessibilityHidden(true)
                }
                Pixel("i_scope").frame(width: 15 * k, height: 15 * k).position(x: Place.csillag.body.midX * k, y: Place.csillag.body.midY * k)
                    .shadow(color: Color(0x5C93B8).opacity(0.8), radius: 10).accessibilityHidden(true).allowsHitTesting(false)
                ForEach(Place.allCases.filter { $0.sign != nil }) { p in
                    Button { nav.visit(p) } label: {
                        Text(p.name).ty(12.5, .medium, cap: 1.15).lineLimit(1).fixedSize()
                            .foregroundStyle(.white).padding(.horizontal, 11).padding(.vertical, 6)
                            .glassEffect(.regular.tint(C.ground.opacity(0.55)).interactive(), in: .capsule)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain).position(x: p.sign!.x * k, y: p.sign!.y * k)
                    .accessibilityLabel(p.name).accessibilityHint(Self.hint(p))
                }
                Button { nav.open(.chat) } label: {
                    HStack(spacing: 2) {
                        FloatingBoop(size: 26 * k)
                        Text("Itt vagyok, ha kérdeznél").ty(13, .medium, cap: 1.15).foregroundStyle(.white)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 13).padding(.vertical, 9).frame(width: max(132, 58 * k), alignment: .leading).glass(20, dark: 0.5)
                    }
                }
                .buttonStyle(.plain).position(x: min(157 * k, 220 * k - max(132, 58 * k) / 2 - 28), y: 186 * k)
                .accessibilityLabel("Boop. Beszélek Booppal")
            }
        } content: {
            VStack(spacing: 30) {
                Section(title: "A völgy lakói") {
                    VStack(spacing: 10) {
                        ForEach(Self.keepers, id: \.0) { row in
                            let who = Who.of(row.1)
                            Button { nav.open(who.door) } label: {
                                HStack(spacing: 14) {
                                    Portrait(who: who, size: 52)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(row.0).ty(17, .medium).foregroundStyle(.white)
                                        Text("\(who.name) · \(row.2.name)").ty(14).foregroundStyle(C.soft)
                                    }
                                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(C.faint)
                                }
                                .card(22, pad: 14, tint: who.color)
                            }
                            .pressable().accessibilityElement(children: .combine).accessibilityHint("Megnyitja: \(row.0)")
                        }
                    }
                }
                Section(title: "Tábortűz") {
                    Button { nav.go(.place(.tabor)) } label: {
                        ZStack(alignment: .bottomLeading) {
                            Pixel("s_tabor").scaledToFill().frame(height: 170).offset(y: 20).clipped()
                            LinearGradient(colors: [.clear, C.ground.opacity(0.9)], startPoint: .center, endPoint: .bottom)
                            Text("Boop a tűznél vár, ha beszélgetnél").ty(16, .medium).foregroundStyle(.white).padding(18)
                        }
                        .frame(height: 170).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.18)))
                    }
                    .pressable()
                }
            }
            .padding(.top, 6)
        }
    }

    /// The six areas in the order of the plan, each with its keeper and place.
    static let keepers: [(String, WhoID, Place)] = [
        ("Edzés", .vilma, .vaskoho), ("Étel", .beni, .kantin), ("Sport", .mocor, .palya),
        ("Súly", .ambrus, .torony), ("Alvás", .szunya, .otthon), ("Energia", .deru, .kert),
    ]

    static func hint(_ p: Place) -> String {
        switch p.door {
        case .area(let a): "Itt lakik \(Who.of(p.who).name). \(areaName(a))"
        case .chat: "Boop"
        case .inBoop: "Ez a rész a Boop appban van"
        case .naplo: "Napló"
        }
    }

    static func areaName(_ a: WorldArea) -> String {
        switch a {
        case .edzes: "Edzés"; case .etel: "Étel"; case .sport: "Sport"; case .suly: "Súly"; case .alvas: "Alvás"; case .energia: "Energia"
        }
    }

    /// „Kedd · 17:20"
    static func stamp(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "EEEE · H:mm"
        let s = f.string(from: d)
        return s.prefix(1).uppercased() + s.dropFirst()
    }
}

// MARK: - A place: the scene, its keeper, and the door to what they look after

struct PlacePage: View {
    let place: Place
    @Environment(Nav.self) private var nav
    private var who: Who { .of(place.who) }
    var body: some View {
        ScenePage(scene: "s_\(place.rawValue)", head: 560, depth: 640, glow: [who.color, C.plum], title: place.name) { k in
            ZStack(alignment: .bottomLeading) {
                if let id = LivingID(place: place) { LivingTouch(state: nav.world, id: id, scale: k, height: 560) }
                VStack(alignment: .leading, spacing: 3) {
                    Cap(sub, .white.opacity(0.85))
                    Text(place.name).title(38).accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, 22).padding(.bottom, 16).allowsHitTesting(false)
            }
            .frame(height: 560)
        } content: {
            VStack(spacing: 14) {
                Button { nav.open(who.door) } label: {
                    HStack(spacing: 14) {
                        Portrait(who: who, size: 62)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(who.name).ty(13, .medium).foregroundStyle(C.soft)
                            Text(who.hello).ty(16.5).foregroundStyle(.white)
                        }
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .card(tint: who.color)
                }
                .pressable().accessibilityElement(children: .combine).accessibilityHint(door.0)
                MainPill(label: door.0, glyph: door.1, tint: who.color) { nav.open(place.door) }
                if place == .kert { naploDoor }
            }
        }
    }
    /// The Kert also holds the Napló's catch-up (spec §4.5): a missed check-in or workout of the last days.
    private var naploDoor: some View {
        Button { nav.open(.naplo) } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Napló").ty(13, .medium).foregroundStyle(C.soft)
                    Text("Elmaradt check-in vagy edzés pótlása").ty(16.5).foregroundStyle(.white)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(C.faint)
            }
            .card(tint: who.color)
        }
        .pressable().accessibilityElement(children: .combine).accessibilityHint("Megnyitja a Napló pótlását")
    }

    private var sub: String {
        switch place {
        case .torony: "Innen látszik minden mérés"
        case .otthon: "Pihenés"
        case .piac: "Béni itt vásárol be"
        case .kert: "Egy csendes pad"
        case .palya: "Röpi és minden más sport"
        case .tabor: "A nap vége"
        case .kantin: "Ételek és receptek"
        case .vaskoho: "Súlyok és szettek"
        case .csillag: ""
        }
    }
    private var door: (String, Glyph) {
        switch place {
        case .vaskoho: ("Edzés megnyitása", .flag)
        case .kantin, .piac: ("Étel megnyitása", .check)
        case .palya: ("Sport megnyitása", .ball)
        case .torony: ("Súly megnyitása", .flag)
        case .otthon: ("Alvás megnyitása", .moon)
        case .kert: ("Energia megnyitása", .spark)
        case .tabor: ("Beszélek Booppal", .chat)
        case .csillag: ("", .chat)
        }
    }
}

/// Points per art pixel at full width (the spike's `S`).
@MainActor var S: CGFloat { UIScreen.main.bounds.width / 220 }
