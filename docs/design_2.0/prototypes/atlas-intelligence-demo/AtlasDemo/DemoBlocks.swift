import SwiftUI
import BoopDesign

// The typed answer blocks (generative UI, contract §3.1) drawn with the kit. The server sends the numbers; the model
// only picks the block kinds — so every number here sits in a data block, and text blocks repeat only those numbers.

/// A block's frame: title, optional certainty chip, content.
struct BlockCard<Content: View>: View {
    let title: String
    var icon: String = "square.grid.2x2"
    var uncertainty: DemoUncertainty? = nil
    @ViewBuilder let content: () -> Content
    var body: some View {
        VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        Image(systemName: icon).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if let uncertainty { UncertaintyChip(level: uncertainty) }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: icon).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let uncertainty { UncertaintyChip(level: uncertainty) }
                    }
                }
                content()
            }
        }
    }
}

struct MetricItem: Identifiable {
    let id = UUID()
    let label: String
    let value: String
    let unit: String
    var delta: String? = nil
    var good: Bool? = nil
}

/// `metric` / `metric_group`: up to six numbers in two columns.
struct MetricGroupBlock: View {
    let items: [MetricItem]
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                  alignment: .leading, spacing: 14) {
            ForEach(items) { m in
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.label).font(.caption).foregroundStyle(VK.ink2)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(m.value).font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                        Text(m.unit).font(.caption).foregroundStyle(VK.ink2)
                    }
                    if let d = m.delta {
                        Text(d).font(.caption.weight(.semibold))
                            .foregroundStyle(m.good == nil ? VK.ink2 : (m.good! ? VK.better : VK.worse))
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// `time_series`: one glowing line over the usual band, first and last day under it.
struct SeriesBlock: View {
    let values: [Double?]
    var band: ClosedRange<Double>? = nil
    let hue: Color
    let from: String
    let to: String
    var caption: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VKGlowLine(values: values, band: band, hue: hue).frame(height: 110)
                .accessibilityLabel("Grafikon, \(from) és \(to) között")
            HStack {
                Text(from); Spacer(); Text(to)
            }
            .font(.caption2).foregroundStyle(VK.ink3)
            if let caption { Text(caption).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

struct CompareRow: Identifiable {
    let id = UUID()
    let label: String
    let a: String
    let b: String
    let delta: String
    var good: Bool? = nil
}

/// `comparison`: two periods side by side, the change in the last column.
struct ComparisonBlock: View {
    let left: String
    let right: String
    let rows: [CompareRow]
    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                Text("").gridColumnAlignment(.leading)
                Text(left).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                Text(right).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                Text("Változás").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            }
            ForEach(rows) { r in
                GridRow {
                    Text(r.label).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Text(r.a).font(.subheadline.monospacedDigit()).foregroundStyle(VK.ink2)
                    Text(r.b).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(VK.ink)
                    Text(r.delta).font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(r.good == nil ? VK.ink2 : (r.good! ? VK.better : VK.worse))
                }
            }
        }
    }
}

/// `evidence`: an association with its strength, the days behind it, and the „not a cause" statement.
struct EvidenceBlock: View {
    let statement: String
    let strength: String
    let days: Int
    var note: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(statement).font(.body.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    DemoTag(strength, color: VK.alvas2)
                    DemoTag("\(days) nap alapján", color: VK.ink2)
                }
                VStack(alignment: .leading, spacing: 8) {
                    DemoTag(strength, color: VK.alvas2)
                    DemoTag("\(days) nap alapján", color: VK.ink2)
                }
            }
            DemoFinePrint(text: "Együtt jár, de ez nem bizonyítja, hogy az egyik okozza a másikat.", icon: "arrow.left.arrow.right")
            if let note { Text(note).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

/// `source_list`: where the numbers came from, folded.
struct SourcesBlock: View {
    let items: [String]
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation(.smooth(duration: 0.25)) { open.toggle() } } label: {
                HStack {
                    Image(systemName: "doc.text.magnifyingglass")
                    Text("Honnan tudom?").font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: open ? "chevron.up" : "chevron.down").font(.footnote.weight(.bold))
                }
                .foregroundStyle(VK.ink2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                ForEach(items, id: \.self) { s in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Circle().fill(VK.ink3).frame(width: 5, height: 5)
                        Text(s).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

/// `choice`: a question with options; a tap sends the option as the owner's message.
struct ChoiceBlock: View {
    let question: String
    let options: [String]
    @State private var picked: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question).font(.body.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            FlowChips(options: options, picked: $picked)
            if let picked {
                Text("Elküldve: „\(picked)”").font(.footnote).foregroundStyle(VK.ink2)
            }
        }
    }
}

struct FlowChips: View {
    let options: [String]
    @Binding var picked: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(options, id: \.self) { o in
                VKChip(o, on: picked == o) { picked = o }
            }
        }
    }
}

/// `insight` / `recommendation` / `question`: short text, only with numbers that a data block of the same answer shows.
struct TextBlock: View {
    enum Kind { case insight, recommendation, question }
    let kind: Kind
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(color).frame(width: 22)
            Text(text).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
    private var icon: String {
        switch kind {
        case .insight: "lightbulb"
        case .recommendation: "arrow.turn.down.right"
        case .question: "questionmark.bubble"
        }
    }
    private var color: Color {
        switch kind {
        case .insight: VK.terheles2
        case .recommendation: VK.regen2
        case .question: VK.alvas2
        }
    }
}

struct TimelineEntry: Identifiable {
    let id = UUID()
    let time: String
    let title: String
    let detail: String
    let icon: String
    let color: Color
}

/// `timeline`: what happened, in order.
struct TimelineBlock: View {
    let rows: [TimelineEntry]
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                VKTimelineRow(time: r.time, title: r.title, detail: r.detail, color: r.color, icon: r.icon,
                              last: i == rows.count - 1)
            }
        }
    }
}

/// `data_table`: plain rows.
struct TableBlock: View {
    let columns: [String]
    let rows: [[String]]
    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                ForEach(columns, id: \.self) { c in Text(c).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2) }
            }
            Divider().overlay(VK.hairline)
            ForEach(rows.indices, id: \.self) { i in
                GridRow {
                    ForEach(rows[i].indices, id: \.self) { j in
                        Text(rows[i][j]).font(.subheadline.monospacedDigit()).foregroundStyle(j == 0 ? VK.ink2 : VK.ink)
                    }
                }
            }
        }
    }
}

/// A block the server refused and left out — said in the answer instead of shown wrong.
struct RemovedBlockNote: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "minus.circle").foregroundStyle(VK.ink3)
            Text(text).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { RoundedRectangle(cornerRadius: 16).fill(VK.track) }
    }
}

// MARK: - Chat pieces

/// The owner's message.
struct ChatUserBubble: View {
    let text: String
    var body: some View {
        HStack {
            Spacer(minLength: 48)
            Text(text).font(.body).foregroundStyle(VK.ink)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background { RoundedRectangle(cornerRadius: 20).fill(VK.track) }
        }
    }
}

/// Atlas's answer: the face, the text, then the typed blocks.
struct ChatAtlasAnswer<Blocks: View>: View {
    let text: String
    var thinking = false
    @ViewBuilder let blocks: () -> Blocks
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                VKBoopFace(size: 30, thinking: thinking)
                Text(text).font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
            blocks()
        }
    }
}

extension ChatAtlasAnswer where Blocks == EmptyView {
    init(text: String, thinking: Bool = false) { self.init(text: text, thinking: thinking) { EmptyView() } }
}
