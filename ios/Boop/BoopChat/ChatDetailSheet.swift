import SwiftUI
import BoopCore
import BoopDesign

/// Which of an answer's icons was opened (the fourth, „Szakértők”, decision #222).
enum ChatDetail: String, Identifiable {
    case sources, memories, facts, council
    var id: String { rawValue }
}

/// What lies behind one icon of an answer (owner 2026-12-09, mezo-r36n9.318): a nearly full-screen card over the
/// blurred chat. Since mezo-r36n9.360 (owner 2026-12-10: „nagyon béna és lista az egész”) every sheet opens on a hero
/// graphic — the topic donut, the look-up path, the experts' faces, the memory timeline — and tinted cards that show
/// a few lines each; a long group (a week's plan, a recipe) opens on its own page inside the card.
struct ChatDetailSheet: View {
    let detail: ChatDetail
    let message: ChatMessage
    let onHide: (ChatMemory, Bool) -> Void
    let onClose: () -> Void

    @State private var page: ChatDetailPage?
    /// „Ezeket is megkaptam” starts folded when there is an „Erre építettem” part above it (mezo-r36n9.371).
    @State private var showReceived = false
    @State private var openHits: Set<Int> = []
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)
            Group {
                if let page {
                    ChatDetailPageView(page: page) { go(nil) }
                        .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                } else {
                    VStack(spacing: 0) {
                        header
                        ScrollView {
                            VStack(alignment: .leading, spacing: VK.gap) {
                                Text(intro).font(.subheadline).foregroundStyle(VK.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                                switch detail {
                                case .sources: sources
                                case .memories: memories
                                case .facts: facts
                                case .council: council
                                }
                            }
                            .padding(.horizontal, 16).padding(.bottom, 24).padding(.top, 4)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
                }
            }
            .background { VKGlass(radius: 32) }
            .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 12)
        }
    }

    private func go(_ p: ChatDetailPage?) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.32)) { page = p }
    }

    // MARK: - Head

    private var header: some View {
        HStack(spacing: 12) {
            Image("kaja-ikon-" + icon).resizable().scaledToFit().frame(width: 40, height: 40).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                Text(countLine).font(.footnote).foregroundStyle(VK.ink3)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button(action: onClose) {
                Text("Kész").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 16).frame(minHeight: 44).background(Capsule().fill(VK.track))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Bezárja ezt a lapot")
        }
        .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 12)
    }

    private var icon: String {
        switch detail { case .sources: "search"; case .memories: "memory"; case .facts: "facts"; case .council: "experts" }
    }

    private var title: String {
        switch detail { case .sources: "Utánanézett"; case .memories: "Emlékek"; case .facts: "Tudom rólad"; case .council: "Szakértők" }
    }

    private var countLine: String {
        switch detail {
        case .sources: "\(message.sources.count) forrás"
        case .memories: message.isAttributed ? "\(message.builtOnMemories.count) emlékre építettem"
            : "\(message.visibleMemories.count) emlék"
        case .facts: "\(message.facts.count) tény"
        case .council: "\(message.council.count) vélemény"
        }
    }

    private var intro: String {
        switch detail {
        case .sources: "Ezeknek néztem utána, mielőtt válaszoltam."
        case .memories:
            if message.isLegacy {
                "Ezek jutottak eszembe a kérdésedről. Ami nem ide illik, azt elrejtheted."
            } else if message.isAttributed {
                message.builtOnMemories.isEmpty ? "Most egyik emlékre sem építettem a választ."
                    : "Ezekre az emlékekre építettem a választ."
            } else {
                "Ezeket kaptam meg a kérdésedhez. Ami nem ide illik, azt elrejtheted."
            }
        case .facts: message.isLegacy ? "Ezt tudom rólad, és ezt vettem figyelembe a válasznál."
            : "Ezeket vettem figyelembe a válasznál."
        case .council: "A szakértőim ezt gondolják rólad. Ezt is figyelembe vettem a válasznál."
        }
    }

    // MARK: - Shared pieces

    /// „Mind a 20 sor →”: opens a long group on its own page.
    private func moreButton(_ label: String, hue: Color, _ p: ChatDetailPage) -> some View {
        Button { go(p) } label: {
            HStack(spacing: 6) {
                Text(label).font(.subheadline.weight(.semibold))
                Image(systemName: "arrow.right").font(.footnote.weight(.bold))
            }
            .foregroundStyle(VK.ink)
            .padding(.horizontal, 16).frame(minHeight: 44)
            .background(Capsule().fill(hue.opacity(0.28)))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Külön oldalon mutatja az egészet")
    }

    /// A short line with a dot in the group's colour.
    private func dotLine(_ text: String, hue: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(hue).frame(width: 7, height: 7).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
            Text(text.prefix(1).uppercased() + text.dropFirst()).font(.body).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Facts: the topic donut, then one tinted card per topic

    private var factGroups: [ChatDetailGroup] { ChatDetailGroups.facts(message) }

    @ViewBuilder private var facts: some View {
        let groups = factGroups
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                                                  : AnyLayout(HStackLayout(spacing: 20))
        VKCard(padding: 18) {
            layout {
                ChatDonut(parts: groups.map { (Double($0.items.count), Self.topicHue($0.id)) },
                          total: message.facts.count, unit: "tény", size: 116)
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(groups) { g in
                        HStack(spacing: 8) {
                            Circle().fill(Self.topicHue(g.id)).frame(width: 9, height: 9)
                            Text(g.title).font(.subheadline).foregroundStyle(VK.ink2).lineLimit(1)
                            Spacer(minLength: 4)
                            Text("\(g.items.count)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(message.facts.count) tény: " + groups.map { "\($0.title) \($0.items.count)" }.joined(separator: ", "))
        ForEach(groups) { g in topicCard(g) }
    }

    private func topicCard(_ g: ChatDetailGroup) -> some View {
        let hue = Self.topicHue(g.id)
        let shown = g.items.count <= 4 ? g.items.count : 3   // one hidden line is not worth a page
        return VKTintCard(hue: hue, at: .topTrailing, strength: 0.42) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    VKGlyphDisc(icon: Self.topicIcon(g.id), hue: hue, size: 46)
                    Text(g.title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    Spacer(minLength: 8)
                    Text("\(g.items.count)").font(.system(.title, design: .rounded).weight(.bold)).monospacedDigit()
                        .foregroundStyle(hue)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(g.items.prefix(shown).enumerated()), id: \.offset) { _, f in dotLine(f, hue: hue) }
                }
                if g.items.count > shown {
                    moreButton("Mind a \(g.items.count) tény", hue: hue,
                               ChatDetailPage(id: g.id, icon: Self.topicIcon(g.id), hue: hue, title: g.title,
                                              subtitle: "\(g.items.count) tény", sections: [ChatTextSection(title: nil, items: g.items)],
                                              dots: true))
                }
            }
        }
    }

    static func topicIcon(_ key: String) -> String {
        switch key {
        case "health": "heart.fill"; case "train": "dumbbell.fill"; case "fuel": "fork.knife"; case "life": "leaf.fill"
        default: "sparkles"
        }
    }

    static func topicHue(_ key: String) -> Color {
        switch key {
        case "health": VK.worse; case "train": VK.terheles; case "fuel": VKHue.kaja.strong; case "life": VK.regen
        default: VK.alvas2
        }
    }

    // MARK: - Sources: the look-up path, then one tinted card per look-up

    @ViewBuilder private var sources: some View {
        ChatLookupPath(steps: message.sources.map { (icon: ChatAnswerView.symbol($0.domain), hue: ChatAnswerView.hue($0.domain), title: $0.title) })
        ForEach(Array(message.sources.enumerated()), id: \.offset) { i, s in sourceCard(i, s) }
    }

    private func sourceCard(_ i: Int, _ s: ChatSource) -> some View {
        let hue = ChatAnswerView.hue(s.domain)
        let sections = ChatText.sections(s.got)
        let long = ChatDetailGroups.isLong(sections)
        let p = ChatDetailPage(id: "src-\(i)", icon: ChatAnswerView.symbol(s.domain), hue: hue, title: s.title,
                               subtitle: s.why, sections: sections, dots: false)
        return VKTintCard(hue: hue, at: .topTrailing, strength: 0.38) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack(alignment: .topLeading) {
                        VKGlyphDisc(icon: ChatAnswerView.symbol(s.domain), hue: hue, size: 46)
                        Text("\(i + 1)").font(.caption2.weight(.bold)).monospacedDigit().foregroundStyle(VK.ink)
                            .padding(4).frame(minWidth: 18, minHeight: 18).background(Circle().fill(hue)).offset(x: -4, y: -4)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.title).font(.headline).foregroundStyle(VK.ink)
                        if !s.why.isEmpty {
                            Text(s.why).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                if s.failed {
                    Text("Most nem sikerült elérni").font(.subheadline).foregroundStyle(VK.ink2)
                } else if let hits = ChatMemoryText.searchHits(s.got) {
                    memoryHits(hits, index: i)
                } else if long {
                    // a week's plan or a recipe: what is in it, its first lines, and its own page
                    let titled = sections.compactMap(\.title)
                    if !titled.isEmpty { ChatChipRow(chips: titled, hue: hue) }
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(sections.flatMap(\.items).prefix(3).enumerated()), id: \.offset) { _, line in
                            dotLine(line, hue: hue)
                        }
                    }
                    moreButton("Mind a \(ChatDetailGroups.lineCount(sections)) sor", hue: hue, p)
                } else if sections.count == 1, sections[0].title == nil, sections[0].items.count == 1 {
                    // one finding („Tegnap 5 ó 40 p, a heti átlag 7 ó 05 p”): the card's big line
                    Text(sections[0].items[0].prefix(1).uppercased() + sections[0].items[0].dropFirst())
                        .font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                        ChatSectionBlock(section: section, hue: hue)
                    }
                }
            }
        }
    }

    /// mezo-r36n9.379: what the memory search found, as dated memories — the first three, the rest on a tap.
    @ViewBuilder private func memoryHits(_ hits: [ChatMemoryText.Hit], index: Int) -> some View {
        let open = openHits.contains(index)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array((open ? hits : Array(hits.prefix(3))).enumerated()), id: \.offset) { _, hit in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(ChatMemoryText.label(hit.kind, hit.kind)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        Spacer()
                        Text(ChatAnswerView.day(hit.day)).font(.footnote.weight(.semibold)).foregroundStyle(VK.alvas2)
                    }
                    .accessibilityElement(children: .combine)
                    MemoryGistView(kind: hit.kind, gist: hit.text)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.track.opacity(0.6)))
            }
            if hits.count > 3 {
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                        if open { openHits.remove(index) } else { openHits.insert(index) }
                    }
                } label: {
                    Text(open ? "Kevesebb" : "Mind a \(hits.count) emlék")
                        .font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                        .padding(.horizontal, 14).frame(minHeight: 40).background(Capsule().fill(VK.track))
                }
                .buttonStyle(.plain)
                .accessibilityHint(open ? "Összecsukja" : "Kibontja")
            }
        }
    }

    // MARK: - Memories: a timeline

    /// mezo-r36n9.371: once the server's check is done, „Erre építettem” (what the answer built on) comes first and
    /// „Ezeket is megkaptam” (offered, not used) folds below it; otherwise one timeline as before.
    @ViewBuilder private var memories: some View {
        if message.isAttributed {
            let built = message.memories.filter { $0.used == true && !$0.hidden }
            let rest = message.memories.filter { !($0.used == true && !$0.hidden) }
            if !built.isEmpty { memoryTimeline(built) }
            if !rest.isEmpty {
                if built.isEmpty {
                    memorySectionTitle("Ezeket is megkaptam")
                    memoryTimeline(rest)
                } else {
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { showReceived.toggle() }
                    } label: {
                        HStack(spacing: 8) {
                            Text("Ezeket is megkaptam").font(.headline).foregroundStyle(VK.ink)
                            Text("\(rest.count)").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink3)
                            Spacer()
                            Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                                .rotationEffect(.degrees(showReceived ? 180 : 0))
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ezeket is megkaptam, \(rest.count) emlék")
                    .accessibilityHint(showReceived ? "Összecsukja" : "Kibontja")
                    .accessibilityAddTraits(.isHeader)
                    if showReceived { memoryTimeline(rest) }
                }
            }
        } else {
            if !message.isLegacy { memorySectionTitle("Ezeket is megkaptam") }
            memoryTimeline(message.memories)
        }
    }

    private func memorySectionTitle(_ title: String) -> some View {
        Text(title).font(.headline).foregroundStyle(VK.ink).frame(minHeight: 44, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private func memoryTimeline(_ items: [ChatMemory]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, m in
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        Circle().fill(VK.alvas2).frame(width: 12, height: 12).padding(.top, 22)
                        if i < items.count - 1 {
                            Rectangle().fill(VK.alvas2.opacity(0.35)).frame(width: 2).frame(maxHeight: .infinity)
                        }
                    }
                    .frame(width: 14)
                    memoryCard(m).padding(.bottom, VK.gap)
                }
            }
        }
    }

    private func memoryCard(_ m: ChatMemory) -> some View {
        VKTintCard(hue: VK.alvas, at: .topTrailing, strength: 0.3, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(ChatAnswerView.memoryLabel(m.kind, m.label)).font(.headline).foregroundStyle(VK.ink)
                    Spacer()
                    if let day = m.occurredOn {
                        Text(ChatAnswerView.day(day)).font(.footnote.weight(.semibold)).foregroundStyle(VK.alvas2)
                    }
                }
                if !m.hidden { MemoryGistView(kind: m.kind, gist: m.gist) }
                HStack(spacing: 10) {
                    if m.hidden {
                        Text("Elrejtve").font(.caption.weight(.medium)).foregroundStyle(VK.ink3)
                    } else {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(VK.track)
                                Capsule().fill(VK.alvas2).frame(width: geo.size.width * CGFloat(m.match) / 100)
                            }
                        }
                        .frame(width: 64, height: 6)
                        .accessibilityHidden(true)
                        Text("\(m.match)% egyezés").font(.caption.weight(.medium)).foregroundStyle(VK.ink3)
                    }
                    Spacer()
                    if m.canHide {
                        Button { onHide(m, m.hidden) } label: {
                            Text(m.hidden ? "Visszahozom" : "Nem ide illik").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                                .padding(.horizontal, 12).frame(minHeight: 36).background(Capsule().fill(VK.track))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Council: the experts' faces, then one quote card per expert (decision #222)

    private var councilGroups: [ChatDetailGroup] { ChatDetailGroups.council(message) }

    @ViewBuilder private var council: some View {
        let groups = councilGroups
        HStack(spacing: -12) {
            ForEach(groups) { g in ChatExpertFace(name: g.title, size: 52) }
        }
        .padding(.leading, 4)
        .accessibilityHidden(true)
        ForEach(groups) { g in
            let hue = ChatExpertFace.hue(g.title)
            VKTintCard(hue: hue, at: .topTrailing, strength: 0.38) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        ChatExpertFace(name: g.title, size: 44)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(g.title).font(.headline).foregroundStyle(VK.ink)
                            Text("\(g.items.count) vélemény").font(.footnote).foregroundStyle(VK.ink3)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    ForEach(Array(g.items.enumerated()), id: \.offset) { _, verdict in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\u{201C}").font(.system(size: 40, weight: .bold, design: .serif)).foregroundStyle(hue)
                                .frame(height: 24, alignment: .top).offset(y: -2).accessibilityHidden(true)
                            Text(verdict).font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.track))
                    }
                }
            }
        }
    }
}

// MARK: - Pieces

/// What a long group's own page shows: its head and every section.
struct ChatDetailPage: Equatable {
    let id: String
    let icon: String
    let hue: Color
    let title: String
    let subtitle: String
    let sections: [ChatTextSection]
    /// Facts: one tile per line. Look-ups: one card per section (a carousel for a week's days).
    let dots: Bool
}

/// A long group on its own page inside the detail card: a tinted hero, then a week's days as a carousel, a recipe's
/// parts as cards, a topic's facts as tiles. *Vissza* returns.
struct ChatDetailPageView: View {
    let page: ChatDetailPage
    let onBack: () -> Void

    private var lines: Int { ChatDetailGroups.lineCount(page.sections) }
    private var titled: [ChatTextSection] { page.sections.filter { $0.title != nil } }
    /// Three or more short titled parts (a week's days) swipe; anything else stacks.
    private var carousel: Bool { titled.count >= 3 && titled.allSatisfy { $0.items.count <= 8 } }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onBack) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left").font(.subheadline.weight(.semibold))
                        Text("Vissza").font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(VK.ink)
                    .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.track))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Vissza a csoportokhoz")
                Spacer()
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: VK.gap) {
                    hero
                    if page.dots {
                        ForEach(Array(page.sections.flatMap(\.items).enumerated()), id: \.offset) { i, line in
                            factTile(i + 1, line)
                        }
                    } else if carousel {
                        let untitled = page.sections.filter { $0.title == nil }
                        ForEach(Array(untitled.enumerated()), id: \.offset) { _, s in sectionCard(s) }
                        Text("\(titled.count) rész · lapozd").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                        VKSceneCarousel(items: titled.enumerated().map { ChatIndexed(id: $0.offset, section: $0.element) },
                                        widthFraction: 0.86) { item in
                            sectionCard(item.section, fill: true)
                        }
                    } else {
                        ForEach(Array(page.sections.enumerated()), id: \.offset) { _, s in sectionCard(s) }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var hero: some View {
        VKTintCard(hue: page.hue, at: .topTrailing, strength: 0.5) {
            HStack(spacing: 14) {
                VKGlyphDisc(icon: page.icon, hue: page.hue, size: 60)
                VStack(alignment: .leading, spacing: 3) {
                    Text(page.title).font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    if !page.subtitle.isEmpty {
                        Text(page.subtitle).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    if !page.dots {
                        Text(titled.isEmpty ? "\(lines) sor" : "\(titled.count) rész · \(lines) sor")
                            .font(.caption.weight(.semibold)).foregroundStyle(page.hue).padding(.top, 2)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func factTile(_ n: Int, _ line: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").font(.footnote.weight(.bold)).monospacedDigit().foregroundStyle(VK.ink)
                .frame(width: 26, height: 26).background(Circle().fill(page.hue.opacity(0.35)))
            Text(line.prefix(1).uppercased() + line.dropFirst()).font(.body).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.track))
    }

    private func sectionCard(_ s: ChatTextSection, fill: Bool = false) -> some View {
        VKCard(padding: 16) { ChatSectionBlock(section: s, hue: page.hue, numbered: s.title.map(Self.isSteps) ?? false) }
            .frame(maxHeight: fill ? .infinity : nil, alignment: .top)
    }

    /// „Elkészítés”, „Lépések”: the lines are steps, numbered.
    static func isSteps(_ title: String) -> Bool {
        let t = title.lowercased()
        return t.contains("elkészítés") || t.contains("lépés")
    }
}

private struct ChatIndexed: Identifiable {
    let id: Int
    let section: ChatTextSection
}

/// One titled part of a look-up: the title in the hue, the lines with dots (or step numbers) under it.
struct ChatSectionBlock: View {
    let section: ChatTextSection
    let hue: Color
    var numbered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let t = section.title {
                Text(t.prefix(1).uppercased() + t.dropFirst()).font(.subheadline.weight(.bold)).foregroundStyle(hue)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(Array(section.items.enumerated()), id: \.offset) { i, item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    if numbered {
                        Text("\(i + 1).").font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(hue)
                            .frame(minWidth: 20, alignment: .trailing)
                    } else {
                        Circle().fill(hue).frame(width: 6, height: 6)
                            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
                    }
                    Text(item.prefix(1).uppercased() + item.dropFirst()).font(.body).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// The share of each topic as one ring with small gaps, the total in the middle.
struct ChatDonut: View {
    let parts: [(Double, Color)]
    let total: Int
    let unit: String
    let size: CGFloat

    var body: some View {
        let sum = max(1, parts.reduce(0) { $0 + $1.0 })
        let line = size * 0.13
        let gap = parts.count > 1 ? 0.008 : 0
        ZStack {
            Circle().inset(by: line / 2).stroke(VK.track, lineWidth: line)
            ForEach(Array(parts.enumerated()), id: \.offset) { i, part in
                let start = parts.prefix(i).reduce(0) { $0 + $1.0 } / sum
                let end = start + part.0 / sum
                Circle().inset(by: line / 2).trim(from: start + gap, to: max(start + gap, end - gap))
                    .stroke(part.1, style: StrokeStyle(lineWidth: line, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text("\(total)").font(.system(size: size * 0.3, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(VK.ink)
                Text(unit).font(.system(size: size * 0.11)).foregroundStyle(VK.ink3)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The look-ups in the order Boop made them: numbered drawn icons on one line, their names under.
struct ChatLookupPath: View {
    let steps: [(icon: String, hue: Color, title: String)]
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 80

    var body: some View {
        VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Így néztem utána").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                            VStack(spacing: 8) {
                                HStack(spacing: 0) {
                                    Rectangle().fill(i == 0 ? .clear : VK.hairline).frame(height: 2)
                                    VKGlyphDisc(icon: step.icon, hue: step.hue, size: 44)
                                    Rectangle().fill(i == steps.count - 1 ? .clear : VK.hairline).frame(height: 2)
                                }
                                Text(step.title).font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                                    .lineLimit(3).frame(width: column - 8)
                            }
                            .frame(width: column)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Így néztem utána: " + steps.map(\.title).joined(separator: ", "))
    }
}

/// The parts of a long look-up as small capsules („Hétfő (felsőtest)”, „Kedd”, …).
struct ChatChipRow: View {
    let chips: [String]
    let hue: Color

    var body: some View {
        ChatFlow(spacing: 6) {
            ForEach(Array((chips.prefix(8) + (chips.count > 8 ? ["+\(chips.count - 8)"] : [])).enumerated()), id: \.offset) { _, c in
                Text(c.prefix(1).uppercased() + c.dropFirst()).font(.caption.weight(.semibold)).foregroundStyle(VK.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(hue.opacity(0.22)))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Lays its children left to right and wraps them.
struct ChatFlow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal.width ?? .infinity, subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0,
                      height: rows.reduce(0) { $0 + $1.height } + CGFloat(max(0, rows.count - 1)) * spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(bounds.width, subviews) {
            var x = bounds.minX
            for i in row.items {
                let s = Self.measure(subviews[i], bounds.width)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: s.width, height: nil))
                x += s.width + spacing
            }
            y += row.height + spacing
        }
    }

    /// A chip wider than the row is offered the row's width, so its own line limit truncates it.
    static func measure(_ v: LayoutSubview, _ width: CGFloat) -> CGSize {
        let natural = v.sizeThatFits(.unspecified)
        guard width.isFinite, natural.width > width else { return natural }
        return v.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> [(items: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [Int], width: CGFloat, height: CGFloat)] = []
        var current: (items: [Int], width: CGFloat, height: CGFloat) = ([], 0, 0)
        for i in subviews.indices {
            let s = Self.measure(subviews[i], width)
            let w = s.width
            if !current.items.isEmpty && current.width + spacing + w > width {
                rows.append(current); current = ([], 0, 0)
            }
            current.width += (current.items.isEmpty ? 0 : spacing) + w
            current.height = max(current.height, s.height)
            current.items.append(i)
        }
        if !current.items.isEmpty { rows.append(current) }
        return rows
    }
}

/// An expert's face: the first letter on the expert's own colour, picked from the name so it stays the same.
struct ChatExpertFace: View {
    let name: String
    let size: CGFloat

    static func hue(_ name: String) -> Color {
        let palette = [VK.terheles, VK.alvas2, VK.regen, VK.worse, VKHue.kaja.strong, VK.terheles2]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[sum % palette.count]
    }

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.42, weight: .bold, design: .rounded)).foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(LinearGradient(colors: [Self.hue(name), Self.hue(name).opacity(0.65)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}
