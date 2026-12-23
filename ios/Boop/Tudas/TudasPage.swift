import SwiftUI
import BoopCore
import BoopDesign

// „Mit tud rólam Boop” (mezo-r36n9.319) — the shelves page: „Így ismerlek”, the „Igaz még?” review entry, fresh / most
// used shelves, one shelf of group tiles per topic, „Még nem kellett” and the people. Look = spike rounds 2–3.

enum TudasLook {
    static func topicHue(_ key: String) -> VKHue {
        switch key {
        case "health": .regeneracio
        case "train": .terheles
        case "fuel": .kaja
        default: .alvas
        }
    }

    static let cycle: [VKHue] = [.regeneracio, .terheles, .kaja, .alvas]

    /// Group tiles cycle the four hues by index from their topic's hue, so neighbours differ.
    static func groupHue(_ page: TudasPage?, _ groupID: String) -> VKHue {
        if groupID.hasPrefix("person|") { return .alvas }
        if groupID == TudasShelves.endedGroupID { return .neutral }
        guard let page else { return .alvas }
        for t in page.topics {
            if let i = t.groups.firstIndex(where: { $0.id == groupID }) {
                let start = cycle.firstIndex(of: topicHue(t.key)) ?? 0
                return cycle[(start + i) % cycle.count]
            }
        }
        return .alvas
    }

    static let personTints: [Color] = [VK.protein, VK.fat, VK.carbs, VK.regen]
}

/// The row in the account sheet and the chat settings that opens the page full-screen.
struct TudasEntryRow: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @State private var open = false

    var body: some View {
        if store != nil {
            Button { open = true } label: {
                HStack(spacing: 12) {
                    VKGlossIcon(symbol: "brain", hue: VK.alvas, size: 22, art: "ikon-memory")
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mit tud rólam Boop").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                        Text("Amit megjegyeztem rólad, és hol használom").font(.footnote).foregroundStyle(VK.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink3)
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
                .background { VKCardBackground(radius: 20) }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fullScreenCover(isPresented: $open) { TudasScreen() }
        }
    }
}

/// Which group the deck shows, and on which fact it opens.
struct TudasDeckTarget: Equatable {
    let groupID: String
    let startFactID: String?
}

struct TudasScreen: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var deck: TudasDeckTarget?
    @State private var reviewing = false
    @State private var toast: String?
    /// Everything forgotten in the open undo window: „Visszavonom” takes all of it back (a double tap may hit two rows).
    @State private var lastForgotten: [TudasForgotten] = []
    @State private var forgetCount = 0
    var initialDeck: TudasDeckTarget?

    /// The door of the area (Átépítés 6, `mezo-r36n9.421.35`): every entry opens `TudasScreen`, so with the new look on
    /// each of them lands on the Porcelán page; off, this screen as it always was.
    var body: some View {
        if PCLook.on { PTudasScreen(initialDeck: initialDeck) } else { classic }
    }

    private var classic: some View {
        ZStack {
            TudasShelfPage(onClose: { dismiss() }, openDeck: { deck = $0 }, startReview: { reviewing = true })
            if let deck {
                TudasDeck(target: deck, onClose: { self.deck = nil }, onForget: forgot)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.35), value: deck)
        .vkToast($toast, action: lastForgotten.isEmpty ? nil : "Visszavonom") {
            for last in lastForgotten { store?.undo(last) }
            lastForgotten = []
        }
        .onChange(of: toast) { _, new in
            if new == nil { commit() }
        }
        .onChange(of: phase) { _, p in if p != .active { commit() } }
        .onDisappear { commit() }
        .fullScreenCover(isPresented: $reviewing) { TudasReview(queue: store?.page?.reviewQueue ?? []) }
        .task { await store?.load() }
        .onAppear { if deck == nil, let initialDeck { deck = initialDeck } }
        .vkScheme()
    }

    private func forgot(_ what: TudasForgotten) {
        lastForgotten.append(what)
        forgetCount += 1
        // a different text each time restarts the toast's timer, so a second forget gets its full undo window
        toast = "Elfelejtettem." + (forgetCount.isMultiple(of: 2) ? "\u{200B}" : "")
    }

    private func commit() {
        lastForgotten = []
        guard let store, store.hasPendingForgets else { return }
        Task { await store.commitPendingForgets() }
    }
}

// MARK: - The page

private struct TudasShelfPage: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(\.pcFigureSex) private var figureSex
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?
    let onClose: () -> Void
    let openDeck: (TudasDeckTarget) -> Void
    let startReview: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                hero
                TudasPauseStrip().padding(.horizontal, 16)
                if let page = store?.page {
                    if store?.state == .offline { offlineLine.padding(.horizontal, 16) }
                    if page.isEmpty { empty } else { shelves(page) }
                } else if store?.state == .failed || store?.state == .offline {
                    failed.padding(.horizontal, 16)
                } else {
                    VKSkeletonList("Töltöm, amit tudok rólad", heights: [170, 170, 120]).padding(.horizontal, 16)
                }
                TudasPauseRow().padding(.horizontal, 16)
                Color.clear.frame(height: 40)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .refreshable { await store?.load(force: true); await pause?.load() }
        .task { await pause?.load() }
    }

    // MARK: Hero

    private var hero: some View {
        let page = store?.page
        return VStack(spacing: 0) {
            HStack {
                VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onClose)
                Spacer()
            }
            .padding(.horizontal, 16).padding(.top, 8)
            VStack(alignment: .leading, spacing: 12) {
                let figure = PCFigure.shows("profil", sex: figureSex, typeSize: typeSize)
                HStack(alignment: figure ? .bottom : .center, spacing: 14) {
                    if !figure { VKBoopFace(size: 58) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mit tud rólam Boop").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Text("Így ismerlek").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .frame(maxWidth: figure ? .infinity : nil, alignment: .leading)
                    PCHeadFigure("profil", height: 138, maxWidth: 130, melts: true).padding(.top, -44)
                }
                if let text = page?.portrait {
                    Text(text).font(.title3).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                } else if let page, !page.isEmpty {
                    Text("A képet rólad még most rakom össze. Addig itt van minden, amit tudok.")
                        .font(.title3).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if let page, !page.isEmpty { counts(page) }
            }
            .padding(.horizontal, 22).padding(.top, 14).padding(.bottom, 26)
        }
        .background { VKHeroPanel(tone: .alvas) }
    }

    private func counts(_ page: TudasPage) -> some View {
        let people = page.people.count
        let label = "\(page.factCount) dolog \(page.topics.count) témában" + (people > 0 ? ", \(people) ember" : "")
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { countChips(page); if people > 0 { peopleCount(people) } }
            VStack(alignment: .leading, spacing: 8) { HStack(spacing: 8) { countChips(page) }; if people > 0 { peopleCount(people) } }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }

    @ViewBuilder private func countChips(_ page: TudasPage) -> some View {
        ForEach(page.topics) { t in
            HStack(spacing: 5) {
                Circle().fill(TudasLook.topicHue(t.key).strong).frame(width: 8, height: 8)
                Text("\(t.count)").font(.caption.weight(.bold)).foregroundStyle(VK.ink)
            }
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(Capsule().fill(TudasLook.topicHue(t.key).strong.opacity(0.18)))
        }
    }

    private func peopleCount(_ n: Int) -> some View {
        Text("· \(n) ember").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
    }

    // MARK: Shelves

    @ViewBuilder private func shelves(_ page: TudasPage) -> some View {
        if !page.reviewQueue.isEmpty { reviewEntry(page.reviewQueue.count).padding(.horizontal, 16) }
        if !page.fresh.isEmpty {
            shelf("Frissen tanultam", sub: "az elmúlt két hétben") {
                VKSceneCarousel(items: page.fresh, widthFraction: 0.78, height: 150) { ref in
                    Button { openDeck(.init(groupID: ref.groupID, startFactID: ref.id)) } label: {
                        TudasRefCard(ref: ref, eyebrow: "ÚJ", hue: TudasLook.groupHue(page, ref.groupID),
                                     art: page.group(ref.groupID)?.art ?? "ikon-facts",
                                     foot: TudasShelves.shortDate(ref.fact.createdAt) ?? ref.fact.sourceWord)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        if !page.mostUsed.isEmpty {
            shelf("Legtöbbet használom", sub: "az elmúlt hónapban") {
                VKSceneCarousel(items: page.mostUsed, widthFraction: 0.78, height: 150) { ref in
                    Button { openDeck(.init(groupID: ref.groupID, startFactID: ref.id)) } label: {
                        TudasRefCard(ref: ref, eyebrow: "\(ref.fact.use?.total ?? 0)×", hue: TudasLook.groupHue(page, ref.groupID),
                                     art: page.group(ref.groupID)?.art ?? "ikon-facts",
                                     foot: ref.fact.use?.rows.first.map { "leginkább: \($0.label)" } ?? "")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        ForEach(page.topics) { t in
            shelf(t.name, sub: "\(t.count) dolog", hue: TudasLook.topicHue(t.key).strong) {
                VKSceneCarousel(items: t.groups, widthFraction: 0.42, height: 178) { g in
                    Button { openDeck(.init(groupID: g.id, startFactID: nil)) } label: {
                        TudasGroupTile(group: g, hue: TudasLook.groupHue(page, g.id))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        if !page.unused.isEmpty {
            shelf("Még nem kellett", sub: "az elmúlt hónapban egyszer sem") {
                VKSceneCarousel(items: page.unused, widthFraction: 0.78, height: 150) { ref in
                    Button { openDeck(.init(groupID: ref.groupID, startFactID: ref.id)) } label: {
                        TudasRefCard(ref: ref, eyebrow: "PIHEN", hue: .neutral,
                                     art: page.group(ref.groupID)?.art ?? "ikon-facts",
                                     foot: "Ha már nem igaz, felejtsd el")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        if !page.endedRefs.isEmpty {
            shelf(TudasShelves.endedName, sub: "\(page.endedRefs.count) dolog") {
                VKSceneCarousel(items: page.endedRefs, widthFraction: 0.78, height: 150) { ref in
                    Button { openDeck(.init(groupID: ref.groupID, startFactID: ref.id)) } label: {
                        TudasRefCard(ref: ref, eyebrow: "KORÁBBAN", hue: .neutral, art: "ikon-facts", foot: ref.fact.endedLine ?? "",
                                     spoken: "Korábban, \(ref.fact.endedLine ?? TudasShelves.howWord(nil)): \(ref.fact.text)")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        if !page.people.isEmpty {
            shelf("Akikről meséltél", sub: "\(page.people.count) ember") {
                VKSceneCarousel(items: page.people, widthFraction: 0.34, height: 150) { p in
                    Button { openDeck(.init(groupID: p.group.id, startFactID: nil)) } label: {
                        TudasPersonTile(person: p, tint: tint(for: p, in: page))
                    }
                    .buttonStyle(.plain)
                    .disabled(p.facts.isEmpty)
                }
            }
        }
    }

    private func tint(for p: TudasPerson, in page: TudasPage) -> Color {
        let i = page.people.firstIndex(of: p) ?? 0
        return TudasLook.personTints[i % TudasLook.personTints.count]
    }

    private func reviewEntry(_ n: Int) -> some View {
        Button(action: startReview) {
            HStack(spacing: 14) {
                ZStack {
                    ForEach(0..<3, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 8).fill([VK.terheles, VK.regen, VK.alvas][i])
                            .frame(width: 34, height: 44).rotationEffect(.degrees(Double(i - 1) * 12)).offset(x: CGFloat(i - 1) * 6)
                    }
                }
                .frame(width: 56).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Igaz még?").font(.headline).foregroundStyle(VK.ink)
                    Text("\(n) dolgot még csak egyszer hallottam. Nézzük át? 1 perc").font(.subheadline).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(VK.ink3)
            }
            .padding(16).background(VKCardBackground(radius: 22))
        }
        .buttonStyle(.plain)
    }

    private func shelf<C: View>(_ title: String, sub: String, hue: Color? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) { shelfTitle(title, hue); Text(sub).font(.subheadline).foregroundStyle(VK.ink3); Spacer() }
                VStack(alignment: .leading, spacing: 2) { shelfTitle(title, hue); Text(sub).font(.subheadline).foregroundStyle(VK.ink3) }
            }
            .padding(.horizontal, 16)
            content().padding(.horizontal, 16)
        }
    }

    private func shelfTitle(_ title: String, _ hue: Color?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let hue { Circle().fill(hue).frame(width: 10, height: 10).accessibilityHidden(true) }
            Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: States

    private var empty: some View {
        VStack(spacing: 14) {
            VKBoopFace(size: 90).padding(.top, 20)
            Text("Még keveset tudok rólad").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
            Text("Mesélj magadról a beszélgetésben: amit megjegyzek, itt megjelenik, és bármikor kijavíthatod.")
                .font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center).padding(.horizontal, 30)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var failed: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Most nem érem el, mit tudok rólad").font(.headline).foregroundStyle(VK.ink)
                Text("Nincs kapcsolat, vagy a szerver nem válaszol. Próbáld újra kicsit később.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Újra") { Task { await store?.load(force: true) } }
            }
        }
    }

    private var offlineLine: some View {
        HStack(spacing: 10) {
            Circle().fill(VK.worse).frame(width: 8, height: 8).accessibilityHidden(true)
            Text("Nincs kapcsolat: ezt láttam legutóbb. Most nem tudsz rajta változtatni.")
                .font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Capsule().fill(VK.track))
    }
}

// MARK: - Shelf pieces

private struct TudasRefCard: View {
    let ref: TudasFactRef
    let eyebrow: String
    let hue: VKHue
    let art: String
    let foot: String
    /// What VoiceOver says instead of „text. foot” (the ended shelf: the eyebrow carries the meaning).
    var spoken: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 24).fill(LinearGradient(colors: [hue.strong.opacity(0.95), hue.strong.opacity(0.55)],
                                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
            VKGlossIcon(symbol: "circle", hue: .white, size: 56, art: art)
                .opacity(0.9).rotationEffect(.degrees(-10))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(10)
            VStack(alignment: .leading, spacing: 8) {
                Text(eyebrow).font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(.white.opacity(0.85))
                Text(ref.fact.text).font(.headline).foregroundStyle(.white).lineLimit(3)
                    .frame(maxWidth: 210, alignment: .leading)
                Spacer(minLength: 0)
                Text(foot).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85)).lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            }
            .padding(16)
        }
        .shadow(color: hue.strong.opacity(0.3), radius: 12, y: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? "\(ref.fact.text). \(foot)")
        .accessibilityAddTraits(.isButton)
    }
}

private struct TudasGroupTile: View {
    let group: TudasGroup
    let hue: VKHue

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                LinearGradient(colors: [hue.strong, hue.light], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(.white.opacity(0.18)).frame(width: 90).offset(x: 40, y: -30)
                VKGlossIcon(symbol: "circle", hue: .white, size: 48, art: group.art)
                Text("\(group.facts.count)").font(.system(.headline, design: .rounded).weight(.heavy)).foregroundStyle(hue.strong)
                    .frame(minWidth: 30, minHeight: 30).padding(.horizontal, 2).background(Capsule().fill(.white))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(10)
            }
            .frame(height: 104)
            VStack(alignment: .leading, spacing: 3) {
                Text(group.name).font(.headline).foregroundStyle(VK.ink).lineLimit(1)
                Text(group.facts.first?.text ?? "").font(.caption).foregroundStyle(VK.ink2).lineLimit(2)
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

private struct TudasPersonTile: View {
    let person: TudasPerson
    let tint: Color

    var body: some View {
        VStack(spacing: 8) {
            Text(person.initial).font(.title.weight(.bold)).foregroundStyle(.white)
                .frame(width: 70, height: 70)
                .background(Circle().fill(LinearGradient(colors: [tint, tint.opacity(0.6)], startPoint: .top, endPoint: .bottom)))
                .shadow(color: tint.opacity(0.4), radius: 10, y: 6)
            Text(person.name).font(.headline).foregroundStyle(VK.ink).lineLimit(1)
            Text(person.relationship ?? "\(person.facts.count) dolog").font(.caption).foregroundStyle(VK.ink2).lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VKCardBackground(radius: 22))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(person.name)\(person.relationship.map { ", \($0)" } ?? ""), \(person.facts.count) dolog")
        .accessibilityAddTraits(.isButton)
    }
}
