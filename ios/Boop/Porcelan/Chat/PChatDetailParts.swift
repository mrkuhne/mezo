import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 3b · the detail sheet's parts (`mezo-r36n9.421.20`)
//
// The drawn pieces of the „miért / források" sheet in Porcelán: the look-up path, the topic ring, a titled part of a
// look-up, a memory read as a dialogue, the memories folded by family, an expert's face. Same content as the old
// `ChatLookupPath`, `ChatDonut`, `ChatSectionBlock`, `MemoryGistView`, `MemoryGroupsView`, `ChatExpertFace`.

/// A short line with a dot in the group's colour.
struct PChatDotLine: View {
    let text: String
    let hue: PCHue
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(hue.strong).frame(width: 7, height: 7)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
                .accessibilityHidden(true)
            Text(PChatDetailLook.capitalized(text)).font(.body).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A glyph seat with its order number on the top left (the n-th look-up).
struct PChatNumberedSeat: View {
    let symbol: String
    let hue: PCHue
    let number: Int
    var size: CGFloat = 44
    var body: some View {
        PCGlyphSeat(symbol, hue: hue, size: size)
            .overlay(alignment: .topLeading) {
                Text("\(number)").font(.caption2.weight(.bold)).monospacedDigit().foregroundStyle(hue.text)
                    .frame(minWidth: 18, minHeight: 18)
                    .background { PCRaised(radius: 9) }
                    .offset(x: -5, y: -5)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .accessibilityHidden(true)
    }
}

/// The look-ups in the order Atlas made them: numbered seats on one line joined by a hairline, their names under.
/// Read only, so it sits pressed in.
struct PChatLookupPath: View {
    let sources: [ChatSource]
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 84

    var body: some View {
        PCWell(padding: 0) {
          VStack(alignment: .leading, spacing: 0) {
            Text("Így néztem utána").font(PCFont.label).foregroundStyle(PC.ink3)
                .padding(.horizontal, 16).padding(.top, 14)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(sources.enumerated()), id: \.offset) { i, s in
                        VStack(spacing: 8) {
                            HStack(spacing: 0) {
                                Rectangle().fill(i == 0 ? .clear : PC.hairline).frame(height: 2)
                                PChatNumberedSeat(symbol: PChatDetailLook.domainSymbol(s.domain),
                                                  hue: PChatDetailLook.domainHue(s.domain), number: i + 1)
                                Rectangle().fill(i == sources.count - 1 ? .clear : PC.hairline).frame(height: 2)
                            }
                            Text(s.title).font(PCFont.label).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                                .lineLimit(3).frame(width: column - 8)
                        }
                        .frame(width: column)
                    }
                }
                .padding(.top, 10).padding(.bottom, 16).padding(.horizontal, 8)
            }
            .scrollIndicators(.hidden)
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Így néztem utána: " + sources.map(\.title).joined(separator: ", "))
    }
}

/// The share of each topic as one ring with small gaps, the total in the middle.
struct PChatRing: View {
    let parts: [(Double, PCHue)]
    let total: Int
    let unit: String
    var size: CGFloat = 112

    var body: some View {
        let sum = max(1, parts.reduce(0) { $0 + $1.0 })
        let line = size * 0.12
        let gap = parts.count > 1 ? 0.008 : 0
        ZStack {
            Circle().inset(by: line / 2).stroke(PC.well, lineWidth: line)
            ForEach(Array(parts.enumerated()), id: \.offset) { i, part in
                let start = parts.prefix(i).reduce(0) { $0 + $1.0 } / sum
                let end = start + part.0 / sum
                Circle().inset(by: line / 2).trim(from: start + gap, to: max(start + gap, end - gap))
                    .stroke(part.1.strong, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text("\(total)").font(PCFont.number(size * 0.3, .semibold)).foregroundStyle(PC.ink)
                Text(unit).font(.system(size: size * 0.11, weight: .medium, design: .rounded)).foregroundStyle(PC.ink3)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// One titled part of a look-up: its title, its lines with dots (or step numbers) under it.
struct PChatSectionBlock: View {
    let section: ChatTextSection
    let hue: PCHue
    var numbered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let t = section.title {
                Text(PChatDetailLook.capitalized(t)).font(PCFont.bodyStrong).foregroundStyle(hue.text)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(Array(section.items.enumerated()), id: \.offset) { i, item in
                if numbered {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1).").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(hue.text)
                            .frame(minWidth: 22, alignment: .trailing)
                        Text(PChatDetailLook.capitalized(item)).font(.body).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                } else {
                    PChatDotLine(text: item, hue: hue)
                }
            }
        }
    }
}

/// One memory's text. A past conversation reads as a dialogue, „Te" and „Atlas" above each turn (`MemoryGistView`).
struct PChatMemoryGist: View {
    let kind: String
    let gist: String

    var body: some View {
        let turns = ChatMemoryText.turns(ChatMemoryText.readable(kind: kind, gist))
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(turns.enumerated()), id: \.offset) { _, turn in
                let atlas = turn.speaker == .boop
                VStack(alignment: .leading, spacing: 4) {
                    if let speaker = turn.speaker {
                        HStack(spacing: 6) {
                            if atlas { PCAtlasMark(size: 14) }
                            Text(Self.name(speaker)).font(PCFont.label).foregroundStyle(atlas ? PC.actionText : PC.ink3)
                        }
                        .accessibilityHidden(true)
                    }
                    PChatRichText(text: turn.text)
                }
                .padding(.leading, atlas ? 12 : 0)
                .overlay(alignment: .leading) {
                    if atlas { Capsule().fill(PC.action.opacity(0.45)).frame(width: 2).accessibilityHidden(true) }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(turn.speaker.map { "\(Self.name($0)): " + ChatText.plain(turn.text) } ?? ChatText.plain(turn.text))
            }
        }
    }

    /// The companion's name in the new look is Atlas (the shared model still says Boop for the old screens).
    static func name(_ s: ChatMemoryText.Speaker) -> String { s == .boop ? "Atlas" : "Te" }
}

/// How close a memory was and „Nem ide illik" / „Visszahozom".
struct PChatMemoryFoot: View {
    let memory: ChatMemory
    let onHide: (ChatMemory, Bool) -> Void

    var body: some View {
        HStack(spacing: 10) {
            if memory.hidden {
                Text("Elrejtve").font(PCFont.label).foregroundStyle(PC.ink3)
            } else {
                PCBar(fraction: Double(memory.match) / 100, hue: .action, height: 6).frame(width: 64).accessibilityHidden(true)
                Text("\(memory.match)% egyezés").font(PCFont.label).foregroundStyle(PC.ink3)
            }
            Spacer(minLength: 8)
            if memory.canHide {
                PCSecondaryButton(memory.hidden ? "Visszahozom" : "Nem ide illik") { onHide(memory, memory.hidden) }
            }
        }
    }
}

/// The memories the answer built on, as a timeline: one well, a drawn rail with a dot at each memory.
struct PChatMemoryTimeline: View {
    let items: [ChatMemory]
    let onHide: (ChatMemory, Bool) -> Void

    var body: some View {
        PCWell(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, m in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            Rectangle().fill(i == 0 ? .clear : PC.action.opacity(0.35)).frame(width: 2, height: 20)
                            Circle().fill(PC.action).frame(width: 10, height: 10)
                            Rectangle().fill(i == items.count - 1 ? .clear : PC.action.opacity(0.35)).frame(width: 2)
                                .frame(maxHeight: .infinity)
                        }
                        .frame(width: 12)
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(ChatAnswerView.memoryLabel(m.kind, m.label)).font(PCFont.tile).foregroundStyle(PC.ink)
                                Spacer(minLength: 8)
                                if let day = m.occurredOn {
                                    Text(ChatAnswerView.day(day)).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink3)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            if !m.hidden { PChatMemoryGist(kind: m.kind, gist: m.gist) }
                            PChatMemoryFoot(memory: m, onHide: onHide)
                        }
                        .padding(.vertical, 14)
                    }
                    .padding(.leading, 14).padding(.trailing, 14)
                    if i < items.count - 1 { PCRule(inset: 38) }
                }
            }
        }
    }
}

/// Memories folded by family on one tray: a row per family („Korábbi beszélgetések · 12"), opened in place into
/// short lines (label, day, the first words); a line opens to the whole memory, one at a time (`MemoryGroupsView`).
struct PChatMemoryGroups<Item, Full: View>: View {
    let items: [Item]
    let id: (Item) -> String
    let kind: (Item) -> String
    let label: (Item) -> String
    let day: (Item) -> String?
    let gist: (Item) -> String
    @ViewBuilder let full: (Item) -> Full

    @State private var openGroups: Set<String> = []
    @State private var openItem: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let groups = ChatMemoryGroups.group(items, kind: kind)
        PCTray {
            ForEach(Array(groups.enumerated()), id: \.element.id) { gi, g in
                if gi > 0 { PCRule() }
                groupRow(g)
                if openGroups.contains(g.id) {
                    ForEach(Array(g.items.enumerated()), id: \.offset) { _, item in
                        PCRule(inset: 32)
                        line(item)
                    }
                }
            }
        }
    }

    private func toggle(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : PCMotion.component) { change() }
    }

    private func groupRow(_ g: ChatMemoryGroups.Group<Item>) -> some View {
        let open = openGroups.contains(g.id)
        return Button {
            toggle { if open { openGroups.remove(g.id) } else { openGroups.insert(g.id) } }
        } label: {
            HStack(spacing: 10) {
                Text(g.title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Text("\(g.items.count)").font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink3)
                Spacer(minLength: 8)
                PCSymbol("chevron.down").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    .rotationEffect(.degrees(open ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16).frame(minHeight: 56).contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityLabel("\(g.title), \(g.items.count) emlék")
        .accessibilityHint(open ? "Összecsukja" : "Kibontja")
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func line(_ item: Item) -> some View {
        let key = id(item)
        let open = openItem == key
        VStack(alignment: .leading, spacing: 8) {
            Button {
                toggle { openItem = open ? nil : key }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(label(item)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Spacer(minLength: 8)
                        if let d = day(item) {
                            Text(ChatAnswerView.day(d)).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink3)
                        }
                    }
                    if !open {
                        Text(ChatMemoryGroups.preview(kind: kind(item), gist(item)))
                            .font(PCFont.body).foregroundStyle(PC.ink2).lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, 10).contentShape(Rectangle())
            }
            .buttonStyle(PCPress(tick: false))
            .accessibilityElement(children: .combine)
            .accessibilityHint(open ? "Összecsukja" : "Megnyitja az egészet")
            if open { full(item).padding(.bottom, 12) }
        }
        .padding(.leading, 32).padding(.trailing, 16)
    }
}

/// An expert's face: the first letter in the expert's own hue, on a soft seat.
struct PChatExpertFace: View {
    let name: String
    var size: CGFloat = 44

    var body: some View {
        let hue = PChatDetailLook.expertHue(name)
        Text(String(name.prefix(1)).uppercased())
            .font(PCFont.number(size * 0.42, .semibold)).foregroundStyle(hue.text)
            .frame(width: size, height: size)
            .background(Circle().fill(hue.soft))
            .background(Circle().fill(PC.tile))
            .overlay(Circle().strokeBorder(PC.rim, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}
