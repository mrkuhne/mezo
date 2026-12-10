#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY SPIKE round 2 (mezo-r36n9.319) — the shelf direction: topics break into small colourful groups on
// bare carousels; a group opens as a deck of big fact cards. Invented data.
// Launch: `-previewTudas polc|deck|polcPerson` (+ `-appearance light`).

private struct PFact: Identifiable, Hashable { let id = UUID(); let text: String; let source: String; let date: String }
private struct PGroup: Identifiable, Hashable {
    let id = UUID(); let name: String; let art: String; let hue: VKHue; let facts: [PFact]
    static func == (a: PGroup, b: PGroup) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}
private struct PTopic: Identifiable { let id: String; let name: String; let hue: VKHue; let groups: [PGroup]
    var count: Int { groups.reduce(0) { $0 + $1.facts.count } } }
private struct PPerson: Identifiable { let id = UUID(); let initial: String; let name: String; let rel: String; let facts: [PFact]; let hue: Color }

private func f(_ t: String, _ s: String = "beszélgetésből", _ d: String = "nov. 18.") -> PFact { PFact(text: t, source: s, date: d) }

private enum P {
    static let health = VKHue.regeneracio, train = VKHue.terheles, fuel = VKHue.kaja, life = VKHue.alvas
    static let topics: [PTopic] = [
        PTopic(id: "health", name: "Egészség", hue: health, groups: [
            PGroup(name: "Gyomor", art: "meal-breakfast", hue: health, facts: [
                f("Reggelente érzékeny a gyomrod, ezért 9 előtt nem eszel sokat."),
                f("Laktózérzékeny vagy, a tejet növényire cseréled.", "te írtad", "szept. 30."),
                f("A csípős étel este megfekszi a gyomrod.", "beszélgetésből", "okt. 4.")]),
            PGroup(name: "Térd", art: "ikon-hike", hue: VKHue.terheles, facts: [
                f("A bal térded hosszú futás után fáj, ezért 8 km fölé nem mész.", "beszélgetésből", "nov. 3."),
                f("Lépcsőzés után jegeled a térded.", "beszélgetésből", "okt. 21."),
                f("Guggolásnál térdszalagot használsz.", "heti átnézésből", "okt. 13."),
                f("A gyógytornász heti két erősítést javasolt.", "beszélgetésből", "szept. 28.")]),
            PGroup(name: "Alvás", art: "ikon-sleep", hue: VKHue.alvas, facts: [
                f("Kevés alvás után délután elfáradsz, és több édességet kívánsz.", "egy észrevételből", "okt. 27."),
                f("A kávét délután 2 után már nem iszod.", "heti átnézésből", "okt. 13.")]),
            PGroup(name: "Allergia", art: "ikon-supplements", hue: VKHue.kaja, facts: [
                f("Tavasszal pollenallergiád van.", "egy kérdésre válaszoltad", "szept. 22.")]),
        ]),
        PTopic(id: "train", name: "Edzés", hue: train, groups: [
            PGroup(name: "Heti rend", art: "edzes-dumbbell", hue: train, facts: [
                f("Hetente háromszor edzel, hétfőn, szerdán és pénteken.", "beszélgetésből", "nov. 20."),
                f("Reggel edzel, munka előtt.", "beszélgetésből", "nov. 9.")]),
            PGroup(name: "Kedvencek", art: "ikon-target", hue: VKHue.regeneracio, facts: [
                f("A guggolás a kedvenc gyakorlatod.", "beszélgetésből", "nov. 1."),
                f("A futópadot unod, inkább kint futsz.", "beszélgetésből", "okt. 12.")]),
            PGroup(name: "Szabadban", art: "ikon-hike", hue: VKHue.kaja, facts: [
                f("Hétvégén szívesen kirándulsz.", "heti átnézésből", "okt. 20.")]),
        ]),
        PTopic(id: "fuel", name: "Étkezés", hue: fuel, groups: [
            PGroup(name: "Célok", art: "meal-main", hue: fuel, facts: [
                f("Napi 140 g fehérjét célzol meg.", "te írtad", "nov. 10.")]),
            PGroup(name: "Szokások", art: "meal-snack", hue: VKHue.terheles, facts: [
                f("Hétköznap ebédre előre főzött ételt viszel.", "beszélgetésből", "okt. 29."),
                f("Szombatonként Annával főztök.", "beszélgetésből", "okt. 18.")]),
        ]),
        PTopic(id: "life", name: "Életmód", hue: life, groups: [
            PGroup(name: "Reggel", art: "ikon-morning", hue: VKHue.terheles, facts: [
                f("Korán kelő vagy, hétköznap 6:15-kor kelsz.", "beszélgetésből", "nov. 15.")]),
            PGroup(name: "Este", art: "ikon-evening", hue: life, facts: [
                f("Este olvasással vezeted le a napot.", "beszélgetésből", "nov. 2."),
                f("10 után már nem nézel képernyőt.", "te írtad", "okt. 6.")]),
            PGroup(name: "Munka", art: "ikon-file", hue: VKHue.regeneracio, facts: [
                f("Kedden és csütörtökön otthonról dolgozol.", "te írtad", "okt. 8.")]),
        ]),
    ]
    static var all: [PGroup] { topics.flatMap(\.groups) }
    static let fresh: [(PFact, PGroup)] = [
        (all[4].facts[0], all[4]), (all[1].facts[0], all[1]), (all[0].facts[0], all[0]), (all[10].facts[1], all[10])]
    static let people: [PPerson] = [
        PPerson(initial: "A", name: "Anna", rel: "párod", facts: [f("Vegetáriánus."), f("Szombatonként együtt főztök."), f("Tavasszal félmaratont fut.")], hue: VK.protein),
        PPerson(initial: "B", name: "Bence", rel: "barátod", facts: [f("Vele jársz kirándulni."), f("Ő ajánlotta a konditermet.")], hue: VK.fat),
        PPerson(initial: "É", name: "Éva", rel: "édesanyád", facts: [f("Vasárnap hívod."), f("Cukorbeteg.")], hue: VK.carbs),
        PPerson(initial: "G", name: "Gergő", rel: "edződ", facts: [f("Kéthetente nézi át a terved.")], hue: VK.regen),
    ]
    static let portrait = "Korán kelő vagy, aki hetente háromszor edz, és a guggolást szereti a legjobban. Figyelsz a fehérjére, a térdedet kíméled, és ha keveset alszol, délutánra elfáradsz."
}

struct TudasPolcRoot: View {
    let state: String
    @State private var deck: PGroup?
    @State private var person: PPerson?
    var body: some View {
        ZStack {
            PolcPage(openGroup: { deck = $0 }, openPerson: { person = $0 })
            if let deck { PolcDeck(group: deck, onBack: { self.deck = nil }).transition(.move(edge: .bottom)) }
            if let person {
                PolcDeck(group: PGroup(name: person.name, art: "ikon-chat", hue: VKHue.alvas, facts: person.facts),
                         subtitle: person.rel, initial: person.initial, tint: person.hue, onBack: { self.person = nil })
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.spring(duration: 0.35), value: deck)
        .onAppear {
            if state == "deck" { deck = P.topics[0].groups[1] }
            if state == "polcPerson" { person = P.people[0] }
        }
        .vkScheme()
    }
}

// MARK: - The page

private struct PolcPage: View {
    let openGroup: (PGroup) -> Void
    let openPerson: (PPerson) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                hero
                Button {} label: {
                    HStack(spacing: 14) {
                        ZStack {
                            ForEach(0..<3, id: \.self) { i in
                                RoundedRectangle(cornerRadius: 8).fill([VK.terheles, VK.regen, VK.alvas][i])
                                    .frame(width: 34, height: 44).rotationEffect(.degrees(Double(i - 1) * 12)).offset(x: CGFloat(i - 1) * 6)
                            }
                        }
                        .frame(width: 56)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Igaz még?").font(.headline).foregroundStyle(VK.ink)
                            Text("12 dolgot még csak egyszer hallottam. Nézzük át? 1 perc").font(.subheadline).foregroundStyle(VK.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(VK.ink3)
                    }
                    .padding(16).background(VKCardBackground(radius: 22))
                }
                .buttonStyle(.plain).padding(.horizontal, 16)
                shelf("Frissen tanultam", sub: "az elmúlt két hétben") {
                    VKSceneCarousel(items: P.fresh.map { FreshItem(fact: $0.0, group: $0.1) }, widthFraction: 0.78, height: 150) { it in
                        Button { openGroup(it.group) } label: { FreshCard(item: it) }.buttonStyle(.plain)
                    }
                }
                ForEach(P.topics) { t in
                    shelf(t.name, sub: "\(t.count) dolog", hue: t.hue.strong) {
                        VKSceneCarousel(items: t.groups, widthFraction: 0.42, height: 178) { g in
                            Button { openGroup(g) } label: { GroupTile(group: g) }.buttonStyle(.plain)
                        }
                    }
                }
                shelf("Akikről meséltél", sub: "\(P.people.count) ember") {
                    VKSceneCarousel(items: P.people, widthFraction: 0.34, height: 150) { p in
                        Button { openPerson(p) } label: { PersonTile(person: p) }.buttonStyle(.plain)
                    }
                }
                pauseRow.padding(.horizontal, 16)
                Color.clear.frame(height: 40)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }

    private var hero: some View {
        VStack(spacing: 0) {
            HStack {
                VKCloseButton(symbol: "chevron.left", label: "Vissza") {}
                Spacer()
            }
            .padding(.horizontal, 16).padding(.top, 8)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    VKBoopFace(size: 58)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mit tud rólam Boop").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Text("Így ismerlek").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                    }
                }
                Text(P.portrait).font(.title3).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    ForEach(P.topics) { t in
                        HStack(spacing: 5) {
                            Circle().fill(t.hue.strong).frame(width: 8, height: 8)
                            Text("\(t.count)").font(.caption.weight(.bold)).foregroundStyle(VK.ink)
                        }
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Capsule().fill(t.hue.strong.opacity(0.18)))
                    }
                    Text("· 4 ember").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("22 dolog négy témában, 4 ember")
            }
            .padding(.horizontal, 22).padding(.top, 14).padding(.bottom, 26)
        }
        .background { VKHeroPanel(tone: .alvas) }
    }

    private func shelf<C: View>(_ title: String, sub: String, hue: Color? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let hue { Circle().fill(hue).frame(width: 10, height: 10) }
                Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                Text(sub).font(.subheadline).foregroundStyle(VK.ink3)
                Spacer()
            }
            .padding(.horizontal, 16)
            content().padding(.horizontal, 16)
        }
    }

    private var pauseRow: some View {
        VKCard {
            HStack(spacing: 12) {
                VKGlossIcon(symbol: "pause.circle", hue: VK.alvas, size: 22, art: "ikon-memory")
                VStack(alignment: .leading, spacing: 3) {
                    Text("Most ne tanulj").font(.headline).foregroundStyle(VK.ink)
                    Text("Szüneteltetheted, hogy most semmit ne jegyezzek meg.").font(.footnote).foregroundStyle(VK.ink2)
                }
                Spacer()
                Toggle("", isOn: .constant(false)).labelsHidden().tint(VK.alvas)
            }
        }
    }
}

private struct FreshItem: Identifiable { let id = UUID(); let fact: PFact; let group: PGroup }

private struct FreshCard: View {
    let item: FreshItem
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 24).fill(LinearGradient(colors: [item.group.hue.strong.opacity(0.95), item.group.hue.strong.opacity(0.55)],
                                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
            VKGlossIcon(symbol: "circle", hue: .white, size: 56, art: item.group.art)
                .opacity(0.9).rotationEffect(.degrees(-10))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(10)
            VStack(alignment: .leading, spacing: 8) {
                Text("ÚJ · \(item.group.name.uppercased())").font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(.white.opacity(0.85))
                Text(item.fact.text).font(.headline).foregroundStyle(.white).lineLimit(3)
                    .frame(maxWidth: 200, alignment: .leading)
                Spacer()
                Text(item.fact.date).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
            }
            .padding(16)
        }
        .shadow(color: item.group.hue.strong.opacity(0.35), radius: 14, y: 8)
    }
}

private struct GroupTile: View {
    let group: PGroup
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                LinearGradient(colors: [group.hue.strong, group.hue.light], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(.white.opacity(0.18)).frame(width: 90).offset(x: 40, y: -30)
                VKGlossIcon(symbol: "circle", hue: .white, size: 48, art: group.art)
                Text("\(group.facts.count)").font(.system(.headline, design: .rounded).weight(.heavy)).foregroundStyle(group.hue.strong)
                    .frame(width: 30, height: 30).background(Circle().fill(.white))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(10)
            }
            .frame(height: 104)
            VStack(alignment: .leading, spacing: 3) {
                Text(group.name).font(.headline).foregroundStyle(VK.ink)
                Text(group.facts[0].text).font(.caption).foregroundStyle(VK.ink2).lineLimit(2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(VKCardBackground(radius: 22))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(group.name), \(group.facts.count) dolog").accessibilityAddTraits(.isButton)
    }
}

private struct PersonTile: View {
    let person: PPerson
    var body: some View {
        VStack(spacing: 8) {
            Text(person.initial).font(.title.weight(.bold)).foregroundStyle(.white)
                .frame(width: 70, height: 70)
                .background(Circle().fill(LinearGradient(colors: [person.hue, person.hue.opacity(0.6)], startPoint: .top, endPoint: .bottom)))
                .shadow(color: person.hue.opacity(0.4), radius: 10, y: 6)
            Text(person.name).font(.headline).foregroundStyle(VK.ink)
            Text(person.rel).font(.caption).foregroundStyle(VK.ink2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VKCardBackground(radius: 22))
    }
}

// MARK: - The deck

private struct PolcDeck: View {
    let group: PGroup
    var subtitle: String? = nil
    var initial: String? = nil
    var tint: Color? = nil
    let onBack: () -> Void
    @State private var evidenceFor: PFact.ID?
    var hue: Color { tint ?? group.hue.strong }
    var body: some View {
        ZStack {
            VK.ground.ignoresSafeArea()
            LinearGradient(colors: [hue.opacity(0.55), VK.ground], startPoint: .top, endPoint: .center).ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onBack)
                    Spacer()
                }
                .padding(.horizontal, 16).padding(.top, 8)
                HStack(spacing: 12) {
                    if let initial {
                        Text(initial).font(.title2.weight(.bold)).foregroundStyle(.white).frame(width: 52, height: 52).background(Circle().fill(hue))
                    } else {
                        VKGlossIcon(symbol: "circle", hue: hue, size: 34, art: group.art)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.name).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                        Text(subtitle.map { "\($0) · \(group.facts.count) dolog" } ?? "\(group.facts.count) dolog")
                            .font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    Spacer()
                }
                .padding(.horizontal, 22)
                VKSceneCarousel(items: group.facts, widthFraction: 0.86, height: 520) { fact in
                    FactCard(fact: fact, hue: hue, art: group.art, showEvidence: evidenceFor == fact.id) {
                        withAnimation { evidenceFor = evidenceFor == fact.id ? nil : fact.id }
                    }
                }
                .padding(.horizontal, 16)
                Spacer(minLength: 0)
            }
        }
        .vkScheme()
    }
}

private struct FactCard: View {
    let fact: PFact
    let hue: Color
    let art: String
    let showEvidence: Bool
    let toggleEvidence: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [hue, hue.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(.white.opacity(0.14)).frame(width: 200).offset(x: 170, y: -90)
                VKGlossIcon(symbol: "circle", hue: .white, size: 64, art: art)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(18)
                VStack(alignment: .leading, spacing: 8) {
                    Text(fact.text).font(.title2.weight(.bold)).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true).minimumScaleFactor(0.8)
                    Text("\(fact.source) · \(fact.date)").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                }
                .padding(20)
            }
            .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 10) {
                if showEvidence {
                    Text("Honnan tudom").font(.headline).foregroundStyle(VK.ink)
                    Text("nov. 18. · beszélgetés").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                    Text("„Reggel nem bírok enni, a gyomrom csak 9 után áll helyre.”").font(.subheadline).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    action("pencil", "Javítom") {}
                    action("questionmark.circle", "Honnan") { toggleEvidence() }
                    action("pause.circle", "Ne használd") {}
                    action("trash", "Felejtsd") {}
                }
            }
            .padding(16)
            .frame(height: showEvidence ? 240 : 92, alignment: .top)
        }
        .background(VKCardBackground(radius: 28))
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .shadow(color: hue.opacity(0.3), radius: 16, y: 10)
    }
    private func action(_ icon: String, _ title: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title3).foregroundStyle(VK.ink)
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(RoundedRectangle(cornerRadius: 16).fill(VK.track))
        }
        .buttonStyle(.plain)
    }
}
#endif
