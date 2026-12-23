import SwiftUI
import BoopCore
import BoopDesign

// The deck (mezo-r36n9.319, spike round 3): one full-screen page per fact, paged sideways. Each page: the coloured
// head with the group's drawing, source + date chips, certainty with „Igaz, megerősítem”, where it was used (bars and
// „Legutóbb ehhez kellett”), „Honnan tudom”, and the three round actions.

struct TudasDeck: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    let target: TudasDeckTarget
    let onClose: () -> Void
    let onForget: (TudasForgotten) -> Void
    @State private var page: String?

    private var group: TudasGroup? { store?.page?.group(target.groupID) }

    var body: some View {
        ZStack(alignment: .top) {
            VK.ground.ignoresSafeArea()
            if let group, !group.facts.isEmpty {
                let hue = TudasLook.groupHue(store?.page, group.id)
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(Array(group.facts.enumerated()), id: \.element.id) { i, f in
                            TudasFactPage(fact: f, groupName: group.name, art: group.art, hue: hue, index: i,
                                          count: group.facts.count, onForget: { forget(f) },
                                          onForgetEarlier: { forgetEarlier(f, $0) })
                                .containerRelativeFrame(.horizontal)
                                .id(f.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $page)
                .scrollIndicators(.hidden)
                .ignoresSafeArea(edges: .top)
                topBar(group)
            }
        }
        .onAppear { page = target.startFactID ?? group?.facts.first?.id }
        .onChange(of: group?.facts.isEmpty ?? true) { _, empty in if empty { onClose() } }
    }

    private func topBar(_ group: TudasGroup) -> some View {
        let index = group.facts.firstIndex { $0.id == page } ?? 0
        return HStack {
            VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onClose)
            Spacer()
            Group {
                switch TudasShelves.deckIndicator(count: group.facts.count, index: index) {
                case .dots(let count, let i):
                    HStack(spacing: 6) {
                        ForEach(0..<count, id: \.self) { d in
                            Capsule().fill(d == i ? Color.white : Color.white.opacity(0.4)).frame(width: d == i ? 18 : 6, height: 6)
                        }
                    }
                case .text(let s):
                    Text(s).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10).background(Capsule().fill(.black.opacity(0.18)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(index + 1). a \(group.facts.count)-ből")
        }
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private func forget(_ f: TudasFact) {
        guard let store, store.canWrite else { return }
        // Step to a neighbour first, so the deck does not jump to the start.
        if let facts = group?.facts, let i = facts.firstIndex(where: { $0.id == f.id }), facts.count > 1 {
            page = facts[i + 1 < facts.count ? i + 1 : i - 1].id
        }
        store.forget(factID: f.id, personID: f.personID)
        onForget(.fact(f.id))
    }

    private func forgetEarlier(_ f: TudasFact, _ e: TudasEarlier) {
        guard let store, store.canWrite else { return }
        store.forgetWording(factID: f.id, text: e.text)
        onForget(.wording(factID: f.id, text: e.text))
    }
}

struct TudasFactPage: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    let fact: TudasFact
    let groupName: String
    let art: String
    let hue: VKHue
    let index: Int
    let count: Int
    let onForget: () -> Void
    let onForgetEarlier: (TudasEarlier) -> Void
    @State private var editing = false
    @State private var busy = false
    @State private var note: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme

    private var isPerson: Bool { fact.personID != nil }
    private var canWrite: Bool { store?.canWrite ?? false }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                head
                chips.padding(.horizontal, 20)
                if let line = fact.endedLine { endedNote(line).padding(.horizontal, 16) }
                else if fact.muted { mutedLine.padding(.horizontal, 16) }
                if !isPerson, !fact.ended { certaintyCard.padding(.horizontal, 16) }
                if !fact.earlier.isEmpty { earlierCard.padding(.horizontal, 16) }
                if !isPerson, !fact.ended, store?.page?.hasUsage == true { usageCard.padding(.horizontal, 16) }
                if !isPerson { TudasEvidenceCard(factID: fact.id, hue: hue).padding(.horizontal, 16) }
                if let note { Text(note).font(.footnote.weight(.semibold)).foregroundStyle(VK.worse).padding(.horizontal, 20) }
                actions.padding(.horizontal, 16).padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
        .sheet(isPresented: $editing) { TudasEditSheet(fact: fact) }
    }

    // MARK: Head

    private var head: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [hue.strong, hue.strong.opacity(0.75), hue.strong.opacity(scheme == .light ? 0.55 : 0.0)], startPoint: .top, endPoint: .bottom)
            Circle().fill(.white.opacity(0.16)).frame(width: 260).offset(x: 190, y: -150).accessibilityHidden(true)
            Circle().fill(.white.opacity(0.10)).frame(width: 140).offset(x: -40, y: -40).accessibilityHidden(true)
            if !typeSize.isAccessibilitySize {
                VKGlossIcon(symbol: "circle", hue: .white, size: 110, art: art)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 90).padding(.trailing, 26)
                    .opacity(fact.muted ? 0.5 : 1)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("\(groupName.uppercased()) · \(index + 1) / \(count)").font(.caption.weight(.heavy)).tracking(1.2)
                    .foregroundStyle(.white.opacity(0.85)).accessibilityHidden(true)
                Text(fact.text).font(.title.weight(.bold)).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 22).padding(.bottom, 8)
            .padding(.top, 120)   // clear of the close button: a long text grows the head downwards
        }
        .frame(minHeight: 380)
    }

    private var chips: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { sourceChip; dateChip }
            VStack(alignment: .leading, spacing: 8) { sourceChip; dateChip }
        }
        .accessibilityElement(children: .combine)
    }

    private var sourceChip: some View { chip(art: fact.sourceArt, text: fact.sourceWord) }

    @ViewBuilder private var dateChip: some View {
        if let d = TudasShelves.shortDate(fact.createdAt) { chip(symbol: "calendar", text: d) }
    }

    private func chip(art: String? = nil, symbol: String? = nil, text: String) -> some View {
        HStack(spacing: 6) {
            if let art { VKGlossIcon(symbol: "circle", hue: VK.ink, size: 16, art: art) }
            if let symbol { PCSymbol(symbol).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2).accessibilityHidden(true) }
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Capsule().fill(VK.track))
    }

    private var mutedLine: some View {
        HStack(spacing: 10) {
            Image(systemName: "pause.fill").foregroundStyle(VK.alvas).accessibilityHidden(true)
            Text("Most nem használom. Megvan, de egyik üzenetemben sem veszem elő.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(VK.track))
    }

    // MARK: History (Atlas 3.3)

    /// A fact whose validity is over: grey, never the certainty card.
    private func endedNote(_ line: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            PCSymbol("clock.arrow.circlepath").foregroundStyle(VK.ink2).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(TudasShelves.endedName).font(.headline).foregroundStyle(VK.ink)
                Text("\(line). Megőrzöm, de nem használom úgy, mintha most is igaz volna.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(VK.track))
        .accessibilityElement(children: .combine)
    }

    /// The earlier versions: a dated caption and the old wording under it.
    private var earlierCard: some View {
        VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Korábban").font(.headline).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                ForEach(fact.earlier) { e in
                    HStack(alignment: .top, spacing: 10) {
                        RoundedRectangle(cornerRadius: 2).fill(hue.strong.opacity(0.45)).frame(width: 3).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.whenText).font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(e.text).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(e.spoken)
                        Spacer(minLength: 0)
                        Button { onForgetEarlier(e) } label: {
                            PCSymbol("trash").font(.subheadline.weight(.semibold)).foregroundStyle(VK.worse)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).disabled(!canWrite).opacity(canWrite ? 1 : 0.5)
                        .accessibilityLabel("Felejtsd el ezt a korábbi mondatot: \(e.text)")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Certainty

    private var certaintyCard: some View {
        let c = fact.certainty
        let mine = fact.ownerConfirmed
        return VKTintCard(hue: hue.strong, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 3).fill(i < c.bars ? hue.strong : VK.track).frame(width: 22, height: 10)
                        }
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.word.prefix(1).uppercased() + c.word.dropFirst()).font(.headline).foregroundStyle(VK.ink)
                        Text(fact.confirmations == 0 ? "Még egyszer sem erősítetted meg" : "\(fact.confirmations)× megerősítve\(mine ? " · te is" : "")")
                            .font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    Spacer()
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Bizonyosság: \(c.word). \(fact.confirmations) megerősítés.")
                Button {
                    busy = true; note = nil
                    Task {
                        if await store?.confirm(factID: fact.id) == false { note = "Nem sikerült megerősíteni, próbáld újra." }
                        busy = false
                    }
                } label: {
                    HStack(spacing: 8) {
                        PCSymbol(mine ? "checkmark.circle.fill" : "hand.thumbsup.fill").accessibilityHidden(true)
                        Text(mine ? "Megerősítetted" : "Igaz, megerősítem")
                    }
                    .font(.headline).foregroundStyle(mine ? VK.ink : VK.onHue)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Capsule().fill(mine ? AnyShapeStyle(VK.track)
                                               : AnyShapeStyle(LinearGradient(colors: [hue.strong, hue.strong.opacity(0.8)], startPoint: .top, endPoint: .bottom))))
                }
                .buttonStyle(.plain)
                .disabled(mine || busy || !canWrite)
                .opacity(canWrite || mine ? 1 : 0.5)
            }
        }
    }

    // MARK: Use

    private var usageCard: some View {
        let use = fact.use
        let total = use?.total ?? 0
        return VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(total == 0 ? "Az elmúlt hónapban nem használtam" : "Az elmúlt hónapban \(total)-szor használtam")
                    .font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                if let use, total > 0 {
                    ForEach(use.rows) { u in useRow(u, total: total) }
                    if !use.recent.isEmpty { recent(use.recent) }
                    if let last = TudasShelves.relativeDay(use.lastUsedAt, now: Date()) {
                        Text("utoljára: \(last)").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                } else {
                    Text(fact.muted ? "Most nem használom, mert szüneteltetted."
                                    : "Megvan, de még egyik üzenetemhez sem kellett. Ha már nem igaz, nyugodtan felejtsd el.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func useRow(_ u: TudasUseRow, total: Int) -> some View {
        HStack(spacing: 10) {
            VKGlossIcon(symbol: "circle", hue: hue.strong, size: 22, art: u.art).frame(width: 30)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(u.label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Spacer()
                    Text("\(u.count)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(VK.track)
                        Capsule().fill(LinearGradient(colors: [hue.strong, hue.light], startPoint: .leading, endPoint: .trailing))
                            .frame(width: g.size.width * CGFloat(u.count) / CGFloat(max(total, 1)))
                    }
                }
                .frame(height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(u.label): \(u.count)-szor")
    }

    private func recent(_ lines: [TudasRecentLine]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Legutóbb ehhez kellett").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink).padding(.top, 4)
            ForEach(lines) { r in
                HStack(alignment: .top, spacing: 10) {
                    RoundedRectangle(cornerRadius: 2).fill(hue.strong).frame(width: 3).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(r.dateText) · \(r.label)").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                        if let q = r.question {
                            Text("„\(q)”").font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Actions

    private var actions: some View {
        HStack(spacing: 12) {
            action("pencil", "Javítom", "Javítom", VK.fat) { editing = true }
            if !isPerson, !fact.ended {
                if fact.muted {
                    action("play.fill", "Használd\nújra", "Használd újra", VK.better) { setUse(true) }
                } else {
                    action("pause.fill", "Most ne\nhasználd", "Most ne használd", VK.alvas) { setUse(false) }
                }
            }
            action("trash.fill", "Felejtsd el", "Felejtsd el", VK.worse, run: onForget)
        }
        .disabled(!canWrite || busy)
        .opacity(canWrite ? 1 : 0.5)
    }

    private func setUse(_ use: Bool) {
        busy = true; note = nil
        Task {
            if await store?.setUse(factID: fact.id, use) == false { note = "Nem sikerült, próbáld újra." }
            busy = false
        }
    }

    private func action(_ symbol: String, _ title: String, _ a11y: String, _ tint: Color, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 8) {
                PCSymbol(symbol).font(.title3.weight(.semibold)).foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(Circle().fill(LinearGradient(colors: [tint, tint.opacity(0.7)], startPoint: .top, endPoint: .bottom)))
                    .shadow(color: tint.opacity(0.45), radius: 10, y: 6)
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(VKCardBackground(radius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
        .accessibilityAddTraits(.isButton)
    }
}
