import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 3b · Beszélgetés · a „miért / források" lap (`mezo-r36n9.421.20`)
//
// What lies behind one mark of an answer, in Atlas · Porcelán: what Atlas looked up, the memories, what it knows about
// him, what the experts said. The canon's sheet (title, one scene, round close), neutral (#274): white trays and
// pressed-in wells on the shared ground; a look-up or a topic wears the hue of its area on its mark only. A long group
// (a week's plan, a recipe, a topic's every fact) opens on its own page inside the sheet. Same content and actions as
// `ChatDetailSheet`, one to one.

struct PChatDetailSheet: View {
    let detail: ChatDetail
    let message: ChatMessage
    let onHide: (ChatMemory, Bool) -> Void
    let onClose: () -> Void

    @State private var page: PChatDetailPage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let page {
                PChatDetailPageView(page: page) { go(nil) }
                    .accessibilityAction(.escape) { go(nil) }
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
            } else {
                PCSheetPage(PChatDetailLook.title(detail), scene: PChatDetailLook.scene(detail), onClose: onClose) {
                    if PChatDetailLook.showsCount(detail) {
                        Text(PChatDetailLook.count(detail, message)).font(PCFont.label).foregroundStyle(PC.ink3)
                            .accessibilityHidden(true)
                    }
                    Text(PChatDetailLook.intro(detail, message)).font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(PChatDetailLook.count(detail, message) + ". " + PChatDetailLook.intro(detail, message))
                    switch detail {
                    case .sources: sources
                    case .memories: memories
                    case .facts: facts
                    case .council: council
                    }
                }
                .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
            }
        }
        .background { PCGround(lean: .pale).ignoresSafeArea() }
        #if DEBUG
        .task {   // stills: `-pcDetailPage YES` opens the first long look-up's own page (sources sheet)
            guard UserDefaults.standard.bool(forKey: "pcDetailPage"), case .sources = detail else { return }
            if let i = message.sources.firstIndex(where: { if case .long = PChatDetailLook.shape($0) { true } else { false } }) {
                let s = message.sources[i]
                page = PChatDetailPage(id: "src-\(i)", symbol: PChatDetailLook.domainSymbol(s.domain), hue: PChatDetailLook.domainHue(s.domain),
                                       title: s.title, subtitle: s.why, sections: ChatText.sections(s.got), numbered: false)
            }
        }
        #endif
    }

    private func go(_ p: PChatDetailPage?) {
        withAnimation(reduceMotion ? nil : PCMotion.navigate) { page = p }
    }

    // MARK: - Shared pieces

    /// A group's head: its seat, its title, a quiet line under it, a number on the right.
    private func head(_ seat: some View, _ title: String, line: String? = nil, count: Int? = nil, hue: PCHue = .neutral) -> some View {
        HStack(alignment: .center, spacing: 12) {
            seat
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if let line, !line.isEmpty {
                    Text(line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            if let count {
                Text("\(count)").font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(hue.text)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// „Mind a 20 sor": opens a long group on its own page.
    private func more(_ label: String, _ p: PChatDetailPage) -> some View {
        PCSecondaryButton(label, symbol: "arrow.right") { go(p) }
            .accessibilityHint("Külön oldalon mutatja az egészet")
    }

    // MARK: - Sources: the look-up path, then each look-up under its own head

    @ViewBuilder private var sources: some View {
        PChatLookupPath(sources: message.sources)
        ForEach(Array(message.sources.enumerated()), id: \.offset) { i, s in source(i, s) }
    }

    private func source(_ i: Int, _ s: ChatSource) -> some View {
        let hue = PChatDetailLook.domainHue(s.domain)
        let symbol = PChatDetailLook.domainSymbol(s.domain)
        return VStack(alignment: .leading, spacing: 12) {
            head(PChatNumberedSeat(symbol: symbol, hue: hue, number: i + 1), s.title, line: s.why)
            switch PChatDetailLook.shape(s) {
            case .failed:
                PCWell { Text("Most nem sikerült elérni").font(PCFont.body).foregroundStyle(PC.ink2) }
            case .memoryHits(let hits):
                let rows = Array(hits.enumerated())
                PChatMemoryGroups(items: rows, id: { "hit-\(i)-\($0.offset)" }, kind: { $0.element.kind },
                                  label: { ChatMemoryText.label($0.element.kind, $0.element.kind) },
                                  day: { $0.element.day.isEmpty ? nil : $0.element.day }, gist: { $0.element.text }) { row in
                    PChatMemoryGist(kind: row.element.kind, gist: row.element.text)
                }
            case .long(let parts, let first, let lines):
                // a week's plan or a recipe: what is in it and its first lines, raised, because it opens its own page
                let p = PChatDetailPage(id: "src-\(i)", symbol: symbol, hue: hue, title: s.title, subtitle: s.why,
                                        sections: ChatText.sections(s.got), numbered: false)
                Button { go(p) } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        if !parts.isEmpty { PChatPartChips(parts: parts, hue: hue) }
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(first.enumerated()), id: \.offset) { _, line in PChatDotLine(text: line, hue: hue) }
                        }
                        HStack(spacing: 6) {
                            Text("Mind a \(lines) sor").font(.system(.subheadline, design: .rounded).weight(.semibold))
                            PCSymbol("arrow.right").font(.footnote.weight(.bold)).accessibilityHidden(true)
                        }
                        .foregroundStyle(PC.actionText)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .padding(PC.tilePadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { PCRaised() }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Külön oldalon mutatja az egészet")
            case .single(let line):
                PCWell {
                    Text(PChatDetailLook.capitalized(line)).font(PCFont.display(20, .semibold, relativeTo: .title3))
                        .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            case .sections(let sections):
                PCWell {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                            PChatSectionBlock(section: section, hue: hue)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.top, 6)
    }

    // MARK: - Memories: what the answer built on as a timeline, the rest folded by family

    @ViewBuilder private var memories: some View {
        let split = PChatDetailLook.memories(message)
        if !split.timeline.isEmpty { PChatMemoryTimeline(items: split.timeline, onHide: onHide) }
        if let title = split.restTitle {
            Text(title).font(PCFont.group).foregroundStyle(PC.ink).frame(minHeight: 44, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        }
        if !split.rest.isEmpty {
            PChatMemoryGroups(items: split.rest, id: \.id, kind: \.kind, label: { ChatAnswerView.memoryLabel($0.kind, $0.label) },
                              day: \.occurredOn, gist: \.gist) { m in
                VStack(alignment: .leading, spacing: 10) {
                    if !m.hidden { PChatMemoryGist(kind: m.kind, gist: m.gist) }
                    PChatMemoryFoot(memory: m, onHide: onHide)
                }
            }
        }
    }

    // MARK: - Facts: the topic ring, then each topic under its own head

    @ViewBuilder private var facts: some View {
        let groups = ChatDetailGroups.facts(message)
        PCWell(padding: 18) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 20) { ring(groups); legend(groups) }
                VStack(alignment: .leading, spacing: 16) { ring(groups); legend(groups) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(message.facts.count) tény: " + groups.map { "\($0.title) \($0.items.count)" }.joined(separator: ", "))
        ForEach(groups) { g in topic(g) }
    }

    private func ring(_ groups: [ChatDetailGroup]) -> some View {
        PChatRing(parts: groups.map { (Double($0.items.count), PChatDetailLook.topicHue($0.id)) },
                  total: message.facts.count, unit: "tény")
    }

    private func legend(_ groups: [ChatDetailGroup]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(groups) { g in
                HStack(spacing: 8) {
                    Circle().fill(PChatDetailLook.topicHue(g.id).strong).frame(width: 9, height: 9)
                    Text(g.title).font(PCFont.body).foregroundStyle(PC.ink2).lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(g.items.count)").font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                }
            }
        }
    }

    private func topic(_ g: ChatDetailGroup) -> some View {
        let hue = PChatDetailLook.topicHue(g.id)
        let symbol = PChatDetailLook.topicSymbol(g.id)
        let shown = g.items.count <= 4 ? g.items.count : 3   // one hidden line is not worth a page
        return VStack(alignment: .leading, spacing: 12) {
            head(PCGlyphSeat(symbol, hue: hue, size: 44), g.title, count: g.items.count, hue: hue)
            PCWell {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(g.items.prefix(shown).enumerated()), id: \.offset) { _, f in PChatDotLine(text: f, hue: hue) }
                }
            }
            if g.items.count > shown {
                more("Mind a \(g.items.count) tény",
                     PChatDetailPage(id: g.id, symbol: symbol, hue: hue, title: g.title, subtitle: "\(g.items.count) tény",
                                     sections: [ChatTextSection(title: nil, items: g.items)], numbered: true))
            }
        }
        .padding(.top, 6)
    }

    // MARK: - Council: the experts' faces, then each expert's words (decision #222)

    @ViewBuilder private var council: some View {
        let groups = ChatDetailGroups.council(message)
        HStack(spacing: -12) {
            ForEach(groups) { g in PChatExpertFace(name: g.title, size: 52) }
        }
        .padding(.leading, 4)
        .accessibilityHidden(true)
        ForEach(groups) { g in
            let hue = PChatDetailLook.expertHue(g.title)
            VStack(alignment: .leading, spacing: 12) {
                head(PChatExpertFace(name: g.title), g.title, line: "\(g.items.count) vélemény")
                PCWell(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(g.items.enumerated()), id: \.offset) { i, verdict in
                            if i > 0 { PCRule() }
                            HStack(alignment: .top, spacing: 8) {
                                Text("\u{201C}").font(.system(size: 36, weight: .bold, design: .serif)).foregroundStyle(hue.strong)
                                    .frame(height: 22, alignment: .top).offset(y: -2).accessibilityHidden(true)
                                Text(verdict).font(.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .padding(.top, 6)
        }
    }
}

/// The parts of a long look-up as small capsules („Hétfő (felsőtest)", „Kedd", …), at most eight and a „+n".
struct PChatPartChips: View {
    let parts: [String]
    let hue: PCHue
    var body: some View {
        ChatFlow(spacing: 6) {
            ForEach(Array((parts.prefix(8) + (parts.count > 8 ? ["+\(parts.count - 8)"] : [])).enumerated()), id: \.offset) { _, c in
                Text(PChatDetailLook.capitalized(c)).font(PCFont.label).foregroundStyle(hue.text).lineLimit(1)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(hue.soft))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - A long group's own page

/// A long group on its own page inside the sheet: a round back, its head, then a week's days as a free carousel, a
/// recipe's parts each in a well, a topic's facts as numbered rows. Same as `ChatDetailPageView`.
struct PChatDetailPageView: View {
    let page: PChatDetailPage
    let onBack: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var lines: Int { ChatDetailGroups.lineCount(page.sections) }
    private var titled: [ChatTextSection] { page.sections.filter { $0.title != nil } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                        .accessibilityHint("Vissza a csoportokhoz")
                    Spacer()
                }
                hero
                if page.numbered {
                    PCWell(padding: 0) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(page.sections.flatMap(\.items).enumerated()), id: \.offset) { i, line in
                                if i > 0 { PCRule(inset: 52) }
                                numberedRow(i + 1, line)
                            }
                        }
                    }
                } else if PChatDetailLook.swipes(page.sections) {
                    ForEach(Array(page.sections.filter { $0.title == nil }.enumerated()), id: \.offset) { _, s in well(s) }
                    PCCarousel(items: titled.enumerated().map { PChatIndexedSection(id: $0.offset, section: $0.element) }) { item in
                        well(item.section).frame(maxHeight: .infinity, alignment: .top)
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(typeSize.isAccessibilitySize ? "\(titled.count) rész" : "\(titled.count) rész, lapozható")
                } else {
                    ForEach(Array(page.sections.enumerated()), id: \.offset) { _, s in well(s) }
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
    }

    private var hero: some View {
        HStack(alignment: .center, spacing: 14) {
            PCGlyphSeat(page.symbol, hue: page.hue, size: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(page.title).font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !page.subtitle.isEmpty {
                    Text(page.subtitle).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if !page.numbered {
                    Text(titled.isEmpty ? "\(lines) sor" : "\(titled.count) rész · \(lines) sor")
                        .font(PCFont.label).foregroundStyle(page.hue.text).padding(.top, 2)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func numberedRow(_ n: Int, _ line: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").font(PCFont.number(14, .semibold, relativeTo: .footnote)).foregroundStyle(page.hue.text)
                .padding(4).frame(minWidth: 26, minHeight: 26).background(Circle().fill(page.hue.soft))
            Text(PChatDetailLook.capitalized(line)).font(.body).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func well(_ s: ChatTextSection) -> some View {
        PCWell(padding: 16) {
            PChatSectionBlock(section: s, hue: page.hue, numbered: s.title.map(ChatDetailPageView.isSteps) ?? false)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct PChatIndexedSection: Identifiable {
    let id: Int
    let section: ChatTextSection
}
