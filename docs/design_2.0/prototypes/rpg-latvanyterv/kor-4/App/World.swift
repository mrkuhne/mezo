import SwiftUI

// MARK: - 1. The valley

struct Village: View {
    @Environment(Nav.self) private var nav
    var body: some View {
        ScenePage(scene: "s_volgy", head: 400 * S, depth: 420 * S, pinned: true, solid: 0.9, title: "Völgy", root: true) { k in
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 3) {
                    Cap("Kedd · 17:20", .white.opacity(0.8))
                    Text("Völgy").title(40).accessibilityAddTraits(.isHeader)
                }
                .padding(.leading, 22).padding(.top, 31 * k)
                ForEach(Place.allCases.filter { $0.sign != nil }) { p in
                    Button { open(p) } label: { Color.clear.contentShape(Rectangle()) }
                        .frame(width: p.body.width * k, height: p.body.height * k)
                        .position(x: p.body.midX * k, y: p.body.midY * k).accessibilityHidden(true)
                }
                ForEach(Place.allCases.filter { $0.sign != nil }) { p in
                    Button { open(p) } label: {
                        HStack(spacing: 6) {
                            if p == .vaskoho { Circle().fill(C.amber).frame(width: 7, height: 7) }
                            Text(p.name).ty(12.5, .medium, cap: 1.15).lineLimit(1).fixedSize()
                        }
                        .foregroundStyle(.white).padding(.horizontal, 11).padding(.vertical, 6)
                        .glassEffect(.regular.tint(C.ground.opacity(0.55)).interactive(), in: .capsule)
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain).position(x: p.sign!.x * k, y: p.sign!.y * k)
                    .accessibilityLabel(p == .vaskoho ? "\(p.name), itt van a mai dolgod" : p.name)
                }
                Button { nav.go(.chat(.boop, nil)) } label: {
                    HStack(spacing: 2) {
                        FloatingBoop(size: 26 * k)
                        Text("Vilma vár a Vaskohóban").ty(13, .medium, cap: 1.15).foregroundStyle(.white)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 13).padding(.vertical, 9).frame(width: max(132, 58 * k), alignment: .leading).glass(20, dark: 0.5)
                    }
                }
                .buttonStyle(.plain).position(x: min(157 * k, 220 * k - max(132, 58 * k) / 2 - 28), y: 186 * k)
                .accessibilityLabel("Boop: Vilma vár a Vaskohóban. Beszélek Booppal")
            }
        } content: {
            VStack(spacing: 30) {
                Section(title: "Ma a völgyben") {
                    Cards(items: today) { t in
                        Button { t.act(nav) } label: {
                            HStack(spacing: 16) {
                                Pixel(t.art).frame(width: 64, height: 64)
                                VStack(alignment: .leading, spacing: 4) {
                                    Cap(t.cap)
                                    Text(t.title).ty(18, .medium).foregroundStyle(.white)
                                    Text(t.sub).ty(14).foregroundStyle(C.soft)
                                }
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
                            .card()
                        }
                        .pressable()
                    }
                }
                Section(title: "A tér lámpásai") { Lanterns() }
                Section(title: "Tábortűz") {
                    Button { nav.go(.place(.tabor)) } label: {
                        ZStack(alignment: .bottomLeading) {
                            Pixel("s_tabor").scaledToFill().frame(height: 170).offset(y: 20).clipped()
                            LinearGradient(colors: [.clear, C.ground.opacity(0.9)], startPoint: .center, endPoint: .bottom)
                            Text("A napot este a tűznél zárod le").ty(16, .medium).foregroundStyle(.white).padding(18)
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
    private func open(_ p: Place) { nav.go(.place(p)) }

    struct Today: Identifiable { let id: Int, art: String, cap: String, title: String, sub: String; let act: @MainActor (Nav) -> Void }
    private var today: [Today] {
        [Today(id: 0, art: "i_bb", cap: "Vaskohó · ma", title: "Mell és tricepsz", sub: "5 gyakorlat, nagyjából 55 perc") { $0.go(.place(.vaskoho)) },
         Today(id: 1, art: "i_chick", cap: "Kantin · 19:00", title: "Vacsora", sub: "Még 780 kcal fér a mai keretbe") { $0.go(.place(.kantin)) },
         Today(id: 2, art: "bloom_2", cap: "Kert · fél perc", title: "Délutáni check-in", sub: "Derű kíváncsi, hogy vagy") { $0.cover = .checkin }]
    }
}

/// Finished quests light the square's lanterns. An unlit one is only a place for the next, never a loss.
struct Lanterns: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom) {
                ForEach(0..<7, id: \.self) { i in
                    Pixel(i < 4 ? "lamp_on" : "lamp_off").frame(width: 34, height: 72)
                        .shadow(color: i < 4 ? C.amber.opacity(0.7) : .clear, radius: 14)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            Text("Négy lámpás ég ebben az évadban").ty(17, .medium).foregroundStyle(.white)
            Text("Minden teljesített küldetés meggyújt egyet. Ami egyszer ég, nem alszik ki.").ty(14.5).foregroundStyle(C.soft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(tint: C.amber)
    }
}

// MARK: - 2. The cast

struct CastGallery: View {
    @Environment(Nav.self) private var nav
    var body: some View {
        ScenePage(scene: "s_tabor", lift: 70, head: 376, depth: 420, title: "Társak", root: true) { _ in
            VStack(alignment: .leading, spacing: 3) {
                Spacer()
                Cap("Nyolcan vannak a völgyben", .white.opacity(0.85))
                Text("Társak").title(40).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 22).padding(.bottom, 16).frame(height: 376)
        } content: {
            VStack(spacing: 14) {
                let boop = Who.of(.boop)
                Button { nav.go(.profile(.boop)) } label: {
                    HStack(spacing: 16) {
                        Portrait(who: boop, size: 84)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(boop.name).ty(22, .regular).foregroundStyle(.white)
                            Text("Veled tart, és az egész napodat látja").ty(14.5).foregroundStyle(C.soft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .multilineTextAlignment(.leading).card(tint: C.amber)
                }
                .pressable()
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    ForEach(Who.all.filter { $0.id != .boop }) { w in
                        Button { nav.go(.profile(w.id)) } label: { CastCard(who: w) }.pressable()
                    }
                }
            }
        }
    }
}

struct CastCard: View {
    let who: Who
    private let topics: [WhoID: String] = [.beni: "étkezés", .vilma: "edzőterem", .mocor: "sport és heti terhelés", .szunya: "alvás",
                                           .deru: "közérzet és napló", .ambrus: "évad és cél", .szkept: "állítások próbája"]
    var body: some View {
        VStack(spacing: 10) {
            Portrait(who: who, size: 96)
            VStack(spacing: 3) {
                Text(who.name).ty(17, .medium, cap: 1.4).foregroundStyle(.white)
                Text(topics[who.id] ?? "").ty(14, cap: 1.5).foregroundStyle(C.soft)
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 158).card(28, pad: 14, tint: who.color)
    }
}

// MARK: - 3. Profile

struct Profile: View {
    let who: Who
    @Environment(Nav.self) private var nav
    var body: some View {
        ScenePage(scene: who.scene, lift: who.lift, head: 400, depth: 410, solid: 0.5, glow: [who.color, C.plum], title: who.name) { _ in
            VStack(spacing: 6) {
                Spacer()
                Bust(who: who, height: 176)
                Text(who.name).title(36).accessibilityAddTraits(.isHeader)
                Text("\(who.role) · \(who.place)").ty(14.5).foregroundStyle(C.soft)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24).padding(.bottom, 14).frame(maxWidth: .infinity).frame(height: 400)
        } content: {
            VStack(spacing: 28) {
                MainPill(label: "Beszélek vele", glyph: .chat) { nav.go(.chat(who.id, nil)) }
                VStack(alignment: .leading, spacing: 14) {
                    Text(who.job).ty(19, .light).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
                    Text(who.voice).ty(15).foregroundStyle(C.soft).fixedSize(horizontal: false, vertical: true)
                }
                .card(tint: who.color)
                Section(title: "Ezt látja rólad") {
                    Flow { ForEach(who.sees, id: \.self) { s in
                        Text(s).ty(14.5).foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 10)
                            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.2)))
                    } }
                    if who.id != .boop {
                        Text("Mást nem lát. Ami nem az övé, azzal a megfelelő társhoz küld.").ty(14).foregroundStyle(C.faint)
                            .fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
                    }
                }
                Section(title: "Ilyeneket kérdezhetsz") {
                    VStack(spacing: 10) { ForEach(who.qa) { qa in
                        Button { nav.go(.chat(who.id, qa.q)) } label: {
                            HStack {
                                Text(qa.q).ty(16).foregroundStyle(.white).multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .medium)).foregroundStyle(C.faint)
                            }
                            .card(24, pad: 16)
                        }
                        .pressable()
                    } }
                }
                if let q = who.quest { Section(title: "Küldetés") { QuestCard(quest: q, who: who) } }
                else if who.id == .boop { Section(title: "Amit elvállaltál") { AcceptedQuests() } }
                else {
                    Text(who.id == .szkept ? "A Szkeptikus nem ad küldetést. Akkor van itt, ha kérdésed van."
                                           : "Ambrus most nem kér tőled semmit. A következő állomásnál lesz új küldetése.")
                        .ty(15).foregroundStyle(C.soft).fixedSize(horizontal: false, vertical: true).card()
                }
            }
        }
    }
}

/// A quest is offered, never assigned. „Most nem" costs nothing.
struct QuestCard: View {
    let quest: Quest, who: Who
    @Environment(Nav.self) private var nav
    private var taken: Bool { nav.accepted.contains(quest.id) }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Pixel(quest.art).frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(quest.title).ty(19, .medium).foregroundStyle(.white)
                    Text(quest.why).ty(15).foregroundStyle(C.soft)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top, spacing: 10) {
                Icon(.flag, 18, C.amber)
                Text(quest.gives).ty(14.5).foregroundStyle(C.cream).fixedSize(horizontal: false, vertical: true)
            }
            if taken {
                HStack(spacing: 10) {
                    Icon(.check, 18, C.good)
                    Text("Elvállaltad · \(quest.until)").ty(15, .medium).foregroundStyle(.white)
                    Spacer(minLength: 0)
                    Button("Elengedem") { nav.accepted.remove(quest.id); nav.say("Elengedted. Semmi nem vész el.") }
                        .ty(14.5).foregroundStyle(C.soft).frame(minHeight: 44).pressable()
                }
            } else if nav.declined.contains(quest.id) {
                Text("Rendben, most nem. Magától elcsendesedik, nem marad nyoma.").ty(14.5).foregroundStyle(C.soft)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 10) {
                    QuietPill(label: "Most nem") { nav.declined.insert(quest.id) }
                    QuietPill(label: "Elvállalom", glyph: .check) { nav.accepted.insert(quest.id); nav.say("Elvállaltad: \(quest.title)") }
                }
            }
        }
        .card(tint: who.color)
    }
}

struct AcceptedQuests: View {
    @Environment(Nav.self) private var nav
    var body: some View {
        let taken = Who.all.filter { $0.quest.map { nav.accepted.contains($0.id) } ?? false }
        if taken.isEmpty {
            Text("Most nincs elvállalt küldetésed, és ez így is rendben van.").ty(15).foregroundStyle(C.soft)
                .fixedSize(horizontal: false, vertical: true).card()
        }
        VStack(spacing: 10) { ForEach(taken) { w in
            Button { nav.go(.profile(w.id)) } label: {
                HStack(spacing: 14) {
                    Pixel(w.quest!.art).frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.quest!.title).ty(16.5, .medium).foregroundStyle(.white)
                        Text("\(w.name) · \(w.quest!.until)").ty(14).foregroundStyle(C.soft)
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .card(24, pad: 14, tint: w.color)
            }
            .pressable()
        } }
    }
}

// MARK: - 4. Conversation

struct Chat: View {
    let who: Who
    let ask: String?
    @Environment(Nav.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var lines: [Line] = []
    @State private var text = ""
    @FocusState private var typing: Bool

    struct Line: Identifiable { let id = UUID(); let mine: Bool, text: String; var from: String? = nil; var claim = false }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Ground(glow: [who.color, C.plum])
                Pixel(who.scene).scaledToFill().frame(width: geo.size.width).fixedSize(horizontal: false, vertical: true)
                    .offset(y: -who.lift * S).frame(width: geo.size.width, height: 380, alignment: .top).clipped()
                    .blur(radius: lines.count > 1 ? 7 : 0)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.45), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .animation(still ? nil : .smooth, value: lines.count)
                    .accessibilityHidden(true)
                VStack(spacing: 0) {
                    HStack {
                        RoundButton(glyph: nil, label: "Vissza") { nav.back() }
                        Spacer()
                        Text(who.name).ty(17, .medium, cap: 1.3).foregroundStyle(.white)
                            .padding(.horizontal, 18).padding(.vertical, 11).glass(23, dark: 0.5)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Color.clear.frame(width: 46, height: 46)
                    }
                    .padding(.horizontal, 16).padding(.top, geo.safeAreaInsets.top + 4)
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                Bust(who: who, height: who.id == .boop ? 110 : 150).frame(maxWidth: .infinity).padding(.top, 34)
                                ForEach(lines) { bubble($0) }
                                Color.clear.frame(height: 1).id("end")
                            }
                            .padding(.horizontal, 16)
                        }
                        .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.06)], startPoint: .top, endPoint: .bottom))
                        .onChange(of: lines.count) { withAnimation(still ? nil : .smooth) { proxy.scrollTo("end") } }
                    }
                    composer.padding(.bottom, max(12, typing ? 12 : geo.safeAreaInsets.bottom))
                }
            }
            .ignoresSafeArea(.container)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            guard lines.isEmpty else { return }
            lines = [Line(mine: false, text: who.hello)]
            if let ask { send(ask) }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(who.qa) { qa in Chip(text: qa.q) { send(qa.q) } } }.padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            HStack(spacing: 8) {
                TextField("", text: $text, prompt: Text("Kérdezz vagy mesélj…").foregroundStyle(C.faint), axis: .vertical)
                    .ty(16.5).lineLimit(1...4).foregroundStyle(.white).focused($typing).padding(.leading, 18).padding(.vertical, 14)
                Button { let t = text; text = ""; send(t) } label: {
                    Image(systemName: "arrow.up").font(.system(size: 17, weight: .semibold)).foregroundStyle(C.ground)
                        .frame(width: 44, height: 44).background(Circle().fill(C.cream.opacity(text.isEmpty ? 0.4 : 1)))
                }
                .pressable().disabled(text.isEmpty).accessibilityLabel("Elküldöm").padding(.trailing, 6)
            }
            .glass(28, dark: 0.5).padding(.horizontal, 16)
        }
        .padding(.top, 8)
    }

    @ViewBuilder private func bubble(_ l: Line) -> some View {
        if l.mine {
            Text(l.text).ty(16.5).foregroundStyle(C.ground).padding(.horizontal, 17).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(C.cream))
                .frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 60)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text(l.text).ty(17).foregroundStyle(.white).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                if let from = l.from {
                    VStack(alignment: .leading, spacing: 2) {
                        Cap("Ebből dolgoztam")
                        Text(from).ty(14).foregroundStyle(C.soft).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if l.claim, who.id != .szkept {
                    Chip(text: "Mit mond a Szkeptikus?", glyph: .scope) { nav.go(.chat(.szkept, "Mi más magyarázhatja?")) }
                }
            }
            .padding(18).glass(26, dark: 0.6).padding(.trailing, 36)
        }
    }

    private func send(_ t: String) {
        let q = t.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        lines.append(Line(mine: true, text: q))
        if let hit = who.qa.first(where: { $0.q == q }) {
            lines.append(Line(mine: false, text: hit.a, from: hit.from, claim: who.id == .szunya && hit.id == who.qa[0].id))
        } else {
            lines.append(Line(mine: false, text: "Ez még csak próba: egyelőre a két mintakérdésre tudok válaszolni."))
        }
    }
}

// MARK: - The other places: the scene, its keeper, and the door to what they look after

struct PlacePage: View {
    let place: Place
    @Environment(Nav.self) private var nav
    private var who: Who { .of(place.who) }
    var body: some View {
        ScenePage(scene: "s_\(place.rawValue)", head: 560, depth: 640, glow: [who.color, C.plum], title: place.name) { _ in
            VStack(alignment: .leading, spacing: 3) {
                Spacer()
                Cap(sub, .white.opacity(0.85))
                Text(place.name).title(38).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 22).padding(.bottom, 16).frame(height: 560)
        } content: {
            VStack(spacing: 14) {
                Button { nav.go(.profile(who.id)) } label: {
                    HStack(spacing: 14) {
                        Portrait(who: who, size: 62)
                        Text(line).ty(16.5).foregroundStyle(.white).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .card(tint: who.color)
                }
                .pressable()
                if let door { MainPill(label: door.0, glyph: door.1) { door.2(nav) } }
                QuietPill(label: who.id == .boop ? "Beszélek Booppal" : "Beszélek vele", glyph: .chat) { nav.go(.chat(who.id, nil)) }
            }
        }
    }
    private var sub: String {
        switch place {
        case .csillag: "Itt egy állítást lehet próbára tenni"
        case .torony: "Innen látszik az egész út"
        case .otthon: "Pihenés"
        case .piac: "Béni itt vásárol be"
        case .kert: "Egy csendes pad"
        case .palya: "Röpi és minden más sport"
        case .tabor: "A nap vége"
        default: "" }
    }
    private var line: String {
        switch place {
        case .piac: "A heti menühöz kilenc dolog kell. Átnézzük a listát?"
        case .tabor: "Ha mindennel megvagy, itt zárjuk le a napot."
        default: who.hello }
    }
    private var door: (String, Glyph, @MainActor (Nav) -> Void)? {
        switch place {
        case .torony: ("Megnézem az utat", .flag, { $0.go(.season) })
        case .otthon: ("Megnézem az éjszakát", .moon, { $0.go(.sleep) })
        case .kert: ("Check-in · fél perc", .spark, { $0.cover = .checkin })
        case .palya: ("Sport rögzítése", .ball, { $0.say("A sport lapja a próbában nincs megrajzolva") })
        case .piac: ("Bevásárlólista", .check, { $0.say("A bevásárlólista a próbában nincs megrajzolva") })
        case .tabor: ("Lezárom a napot", .moon, { $0.say("A napzárás a próbában nincs megrajzolva") })
        default: nil }
    }
}
