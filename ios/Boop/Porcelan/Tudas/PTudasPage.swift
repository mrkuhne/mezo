import SwiftUI
import BoopCore
import BoopDesign

/// **„Mit tud rólam Atlas" in Porcelán** (row 6, `mezo-r36n9.421.35`): the portrait
/// („Így ismerlek"), the counts by topic, the pause strip, „Igaz még?", the fresh, most-used and resting facts, the
/// topics with their groups, the people and „Most ne tanulj" — over the same `TudasStore`. A fact opens its deck, the
/// review opens full-screen, a forget waits for its undo exactly as before. Neutral (#274): white trays on the shared
/// ground, a topic's mark in its area's hue. `TudasScreen` is the door.
struct PTudasScreen: View {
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
    @State private var reopenCount = 0
    var initialDeck: TudasDeckTarget?

    var body: some View {
        ZStack {
            PTudasShelfPage(onClose: { dismiss() }, openDeck: { deck = $0 }, startReview: { reviewing = true })
                .accessibilityHidden(deck != nil)  // VoiceOver reads only the open deck, not the page beneath it
            if let deck {
                PTudasDeck(target: deck, onClose: { self.deck = nil }, onForget: forgot, onReopened: reopened)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: deck)
        .vkToast($toast, action: lastForgotten.isEmpty ? nil : "Visszavonom") {
            for last in lastForgotten { store?.undo(last) }
            lastForgotten = []
        }
        .onChange(of: toast) { _, new in
            if new == nil { commit() }
        }
        .onChange(of: phase) { _, p in if p != .active { commit() } }
        .onDisappear { commit() }
        .fullScreenCover(isPresented: $reviewing) { PTudasReview(queue: store?.page?.reviewQueue ?? []).pcNarrow() }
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

    private func reopened(_ muted: Bool) {
        commit()   // an open undo window closes first: the toast's „Visszavonom” belongs to a forget
        reopenCount += 1   // and a different text each time, as in `forgot`: a second one must show again
        toast = (muted ? "Megint igaz. Továbbra sem használom." : "Megint igaz, visszatettem.")
            + (reopenCount.isMultiple(of: 2) ? "\u{200B}" : "")
    }

    private func commit() {
        lastForgotten = []
        guard let store, store.hasPendingForgets else { return }
        Task { await store.commitPendingForgets() }
    }
}

// MARK: - The page

private struct PTudasShelfPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?
    let onClose: () -> Void
    let openDeck: (TudasDeckTarget) -> Void
    let startReview: () -> Void
    @State private var under = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                lead
                PTudasPauseStrip()
                if let page = store?.page {
                    if store?.state == .offline { offlineLine }
                    if page.isEmpty { empty } else { shelves(page) }
                } else if store?.state == .failed || store?.state == .offline {
                    failed
                } else {
                    loading
                }
                PTudasPauseRow()
            }
            .padding(.horizontal, PC.margin)
            .padding(.top, 6)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .pcWidePage()
        #if DEBUG
        .defaultScrollAnchor(UserDefaults.standard.object(forKey: "pcScrollY") == nil ? nil
                             : UnitPoint(x: 0.5, y: UserDefaults.standard.double(forKey: "pcScrollY")))
        #endif
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 6 } action: { _, u in under = u }
        .background { PCGround(lean: .pale).ignoresSafeArea() }
        .refreshable { await store?.load(force: true); await pause?.load() }
        .task { await pause?.load() }
    }

    /// The one-row head: the round close on the left, nothing else (the title is the lead's).
    private var header: some View {
        HStack {
            PCRoundButton("chevron.down", label: "Bezárom", size: 40, weight: .regular, action: onClose)
            Spacer()
        }
        .padding(.horizontal, PC.margin - 4).padding(.bottom, 4)
        .frame(height: 52)
        .background(alignment: .bottom) {
            PCHeadFloor().opacity(under ? 1 : 0).allowsHitTesting(under).ignoresSafeArea(edges: .top)
        }
    }

    // MARK: Lead — the portrait, in Atlas's own words

    private var lead: some View {
        let page = store?.page
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCPageLead("Így ismerlek", scene: "profil", height: 150, gap: PC.gap)
            if let text = page?.portrait {
                PCAtlasNote(text: text)
            } else if let page, !page.isEmpty {
                PCAtlasNote(text: "A képet rólad még most rakom össze. Addig itt van minden, amit tudok.")
            }
            if let page, !page.isEmpty { counts(page) }
        }
    }

    /// The facts by topic: a mark in the topic's hue with its count; the people after a dot. Spoken as one sentence.
    private func counts(_ page: TudasPage) -> some View {
        let people = page.people.count
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { countChips(page); if people > 0 { peopleCount(people) } }
            VStack(alignment: .leading, spacing: 8) { HStack(spacing: 8) { countChips(page) }; if people > 0 { peopleCount(people) } }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(PTudasLook.countLabel(page))
    }

    @ViewBuilder private func countChips(_ page: TudasPage) -> some View {
        ForEach(page.topics) { t in
            let hue = PTudasLook.topicHue(t.key)
            HStack(spacing: 6) {
                PCSymbol(PTudasLook.topicSymbol(t.key), size: 15).foregroundStyle(hue.text)
                Text("\(t.count)").font(.system(.footnote, design: .rounded).weight(.bold)).monospacedDigit().foregroundStyle(PC.ink)
            }
            .padding(.horizontal, 10).frame(minHeight: 32)
            .background { PCPressed(radius: 16) }
        }
    }

    private func peopleCount(_ n: Int) -> some View {
        Text("· \(n) ember").font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink2)
    }

    // MARK: Shelves

    @ViewBuilder private func shelves(_ page: TudasPage) -> some View {
        if !page.reviewQueue.isEmpty { reviewEntry(page.reviewQueue.count) }
        if !page.fresh.isEmpty {
            group("Frissen tanultam", line: "az elmúlt két hétben") {
                PCCarousel(items: page.fresh, pageWidthFraction: 0.78) { ref in
                    factCard(ref, page: page, foot: PTudasLook.freshFoot(ref))
                }
            }
        }
        if !page.mostUsed.isEmpty {
            group("Legtöbbet használom", line: "az elmúlt hónapban") {
                PCCarousel(items: page.mostUsed, pageWidthFraction: 0.78) { ref in
                    factCard(ref, page: page, count: PTudasLook.usedCount(ref), foot: PTudasLook.usedFoot(ref))
                }
            }
        }
        ForEach(page.topics) { t in
            PCCalmCard(t.name, icon: "book.pages.fill", hue: PTudasLook.topicHue(t.key), status: "\(t.count) dolog") {
                Group {
                    ForEach(Array(t.groups.enumerated()), id: \.element.id) { i, g in
                        if i > 0 { PCRule(inset: 56) }
                        Button { openDeck(.init(groupID: g.id, startFactID: nil)) } label: {
                            PCShelfRow(symbol: PTudasLook.groupSymbol(g), hue: PTudasLook.topicHue(t.key), title: g.name,
                                       line: g.facts.first?.text, opens: true) {
                                Text("\(g.facts.count)").font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
                                    .foregroundStyle(PC.ink2)
                            }
                        }
                        .buttonStyle(PCPress())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(g.name), \(g.facts.count) dolog")
                        .accessibilityAddTraits(.isButton)
                    }
                }
            }
        }
        if !page.unused.isEmpty {
            group("Még nem kellett", line: "Az elmúlt hónapban egyszer sem. Ha már nem igaz, felejtsd el.") {
                PCCarousel(items: page.unused, pageWidthFraction: 0.78) { ref in
                    factCard(ref, page: page, resting: true, foot: "Ha már nem igaz, felejtsd el")
                }
            }
        }
        if !page.endedRefs.isEmpty {
            group(TudasShelves.endedName, line: "\(page.endedRefs.count) dolog") {
                PCCarousel(items: page.endedRefs, pageWidthFraction: 0.78) { ref in
                    factCard(ref, page: page, badge: ref.fact.personName ?? "Korábban", resting: true, foot: ref.fact.endedLine ?? "")
                }
            }
        }
        if !page.people.isEmpty {
            PCCalmCard("Akikről meséltél", icon: "person.fill", hue: .recovery, status: "\(page.people.count) ember") {
                Group {
                    ForEach(Array(page.people.enumerated()), id: \.element.id) { i, p in
                        if i > 0 { PCRule(inset: 66) }
                        Button { openDeck(.init(groupID: p.group.id, startFactID: nil)) } label: {
                            PTudasPersonRow(person: p)
                        }
                        .buttonStyle(PCPress())
                        .disabled(p.facts.isEmpty)
                    }
                }
            }
        }
    }

    private func group<C: View>(_ title: String, line: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead(title, line: line)
            content()
        }
    }

    /// A fact on its own card: the group's clay icon in its topic's hue, the fact, the foot line. Raised: it opens.
    /// An ended fact (`badge`) is neutral and dimmed like a resting one, but says its foot („nov. 28-ig · lejárt”).
    private func factCard(_ ref: TudasFactRef, page: TudasPage, count: String? = nil, badge: String? = nil,
                          resting: Bool = false, foot: String) -> some View {
        let hue: PCHue = resting ? .neutral : PTudasLook.groupHue(page, ref.groupID)
        let symbol = page.group(ref.groupID).map(PTudasLook.groupSymbol) ?? PTudasLook.symbol(art: "ikon-facts")
        return Button { openDeck(.init(groupID: ref.groupID, startFactID: ref.id)) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    PCGlyphSeat(symbol, hue: hue, size: 40)
                    Spacer(minLength: 8)
                    if let count = count ?? badge {
                        Text(count).font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
                            .foregroundStyle(hue.text)
                            .padding(.horizontal, 10).frame(minHeight: 28)
                            .background(Capsule().fill(hue.soft))
                    }
                }
                Text(ref.fact.text).font(PCFont.tile).foregroundStyle(resting ? PC.ink2 : PC.ink)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                if !foot.isEmpty && (!resting || badge != nil) {
                    // a one-line foot would lose the „why” at the largest text
                    Text(foot).font(PCFont.label).foregroundStyle(PC.ink3).lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(PC.tilePadding)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .pcCard { PCRaised().contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)) }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(badge != nil ? PTudasLook.spokenEnded(ref)
                            : PTudasLook.spoken([ref.fact.text, count.map { _ in PTudasLook.spokenUse(ref) }, foot]))
        .accessibilityAddTraits(.isButton)
    }

    private func reviewEntry(_ n: Int) -> some View {
        Button(action: startReview) {
            PCShelfRow(symbol: "checklist", hue: .action, title: "Igaz még?",
                       line: "\(n) dolgot még csak egyszer hallottam. Nézzük át? 1 perc", opens: true)
                .padding(.vertical, 6)
                .pcCard(padding: 16) { PCRaised() }
        }
        .buttonStyle(PCPress())
    }

    // MARK: States

    private var loading: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCBone(width: 160, height: 18)
            PCBone(height: 150, radius: PC.tileRadius)
            PCBone(height: 150, radius: PC.tileRadius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm, amit tudok rólad")
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Text("Még keveset tudok rólad").font(PCFont.group).foregroundStyle(PC.ink).multilineTextAlignment(.center)
            Text("Mesélj magadról a beszélgetésben: amit megjegyzek, itt megjelenik, és bármikor kijavíthatod.")
                .font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .accessibilityElement(children: .combine)
    }

    private var failed: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                Text("Most nem érem el, mit tudok rólad").font(PCFont.tile).foregroundStyle(PC.ink)
                Text("Nincs kapcsolat, vagy a szerver nem válaszol. Próbáld újra kicsit később.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await store?.load(force: true) } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var offlineLine: some View {
        HStack(spacing: 10) {
            Circle().fill(PC.worse).frame(width: 8, height: 8).accessibilityHidden(true)
            Text("Nincs kapcsolat: ezt láttam legutóbb. Most nem tudsz rajta változtatni.")
                .font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background { PCPressed(radius: 18) }
        .accessibilityElement(children: .combine)
    }
}

/// A person he told about: the initial on a neutral seat, the name, the relationship or the count.
private struct PTudasPersonRow: View {
    let person: TudasPerson
    var body: some View {
        HStack(spacing: 12) {
            Text(person.initial).font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(PC.ink2)
                .frame(width: 38, height: 38).background(Circle().fill(PC.well))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(person.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(person.relationship ?? "\(person.facts.count) dolog").font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
            Spacer(minLength: 8)
            if !person.facts.isEmpty {
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(person.name)\(person.relationship.map { ", \($0)" } ?? ""), \(person.facts.count) dolog")
        .accessibilityAddTraits(.isButton)
    }
}
