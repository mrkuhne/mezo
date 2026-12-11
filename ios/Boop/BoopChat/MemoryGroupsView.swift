import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.383: memories folded by family — one row each („Korábbi beszélgetések · 12”), opened on a tap into
/// short lines (label, day, the first words); a line opens to the whole memory, one at a time, so the page never
/// grows past what he chose to read.
struct MemoryGroupsView<Item, Full: View>: View {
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
        VStack(alignment: .leading, spacing: 10) {
            ForEach(groups) { g in
                VStack(alignment: .leading, spacing: 0) {
                    groupRow(g)
                    if openGroups.contains(g.id) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(g.items.enumerated()), id: \.offset) { i, item in
                                if i > 0 { Divider().overlay(VK.ink3.opacity(0.25)) }
                                line(item)
                            }
                        }
                        .padding(.horizontal, 14).padding(.bottom, 8)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.track.opacity(0.6)))
            }
        }
    }

    private func toggle(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { change() }
    }

    private func groupRow(_ g: ChatMemoryGroups.Group<Item>) -> some View {
        let open = openGroups.contains(g.id)
        return Button {
            toggle { if open { openGroups.remove(g.id) } else { openGroups.insert(g.id) } }
        } label: {
            HStack(spacing: 10) {
                Text(g.title).font(.headline).foregroundStyle(VK.ink)
                Text("\(g.items.count)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink3)
                Spacer(minLength: 8)
                Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    .rotationEffect(.degrees(open ? 180 : 0))
            }
            .padding(.horizontal, 14).frame(minHeight: 52).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
                    HStack(spacing: 8) {
                        Text(label(item)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        Spacer(minLength: 8)
                        if let d = day(item) {
                            Text(ChatAnswerView.day(d)).font(.footnote.weight(.semibold)).foregroundStyle(VK.alvas2)
                        }
                    }
                    if !open {
                        Text(ChatMemoryGroups.preview(kind: kind(item), gist(item)))
                            .font(.subheadline).foregroundStyle(VK.ink2).lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, 10).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(open ? "Összecsukja" : "Megnyitja az egészet")
            if open { full(item).padding(.bottom, 10) }
        }
    }
}
