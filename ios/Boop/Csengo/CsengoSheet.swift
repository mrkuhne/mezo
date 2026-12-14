import SwiftUI
import BoopDesign

// The bell's sheet (mezo-r36n9.460; look approved in the simulator spike 2026-12-14): what waits on him, one card
// each with one button to its place; „Később" sets one aside until midnight; „Korábban" lists the handled ones.

/// The bell's sheet: what waits on him, one card each with one button to its place; „Később" sets one aside until
/// tomorrow; „Korábban" lists the handled ones of the last two weeks.
struct CsengoSheet: View {
    let model: CsengoModel
    let onGo: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VKSheetFrame(tone: .ma, eyebrow: "Értesítések", title: summary) {
            if model.cards.contains(where: \.new) {
                HStack {
                    Spacer()
                    Button("Mind olvasott") { model.markAllSeen() }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .buttonStyle(.plain)
                }
            }
            if model.cards.isEmpty {
                VKCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Nincs teendőd").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        Text("Ha elkészül a heti menü, lezárhatod a hetet, vagy mérés jön, itt szólok.")
                            .font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ForEach(model.cards) { n in
                card(n, first: n.id == model.cards.first?.id)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if !model.earlier.isEmpty {
                VKSectionTitle("Korábban")
                VKCard(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(model.earlier.enumerated()), id: \.element.id) { i, n in
                            if i > 0 { Divider().overlay(VK.hairline).padding(.leading, 62) }
                            earlierRow(n)
                        }
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.86), value: model.cards)
    }

    private var summary: String {
        switch model.count {
        case 0: "Most semmi nem vár rád"
        case 1: "Egy dolog vár rád"
        default: "\(model.count) dolog vár rád"
        }
    }

    private func card(_ n: CsengoCard, first: Bool) -> some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    VKGlyphDisc(icon: n.icon, hue: n.hue, size: 30)
                    Text(n.area).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                        .lineLimit(2)
                    Spacer(minLength: 6)
                    if n.new {
                        Circle().fill(VK.worse).frame(width: 8, height: 8).accessibilityHidden(true)
                    }
                    Text(n.when).font(.footnote).foregroundStyle(VK.ink3)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(n.title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(n.body).font(.subheadline).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Group {
                    if typeSize.isAccessibilitySize {
                        VStack(spacing: 10) { buttons(n, first: first) }
                    } else {
                        HStack(spacing: 10) { buttons(n, first: first) }
                    }
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(n.new ? "Új. " : "")\(n.area): \(n.title)")
    }

    /// The action takes the room; „Később" stays as small as its word, so the action reads on one line.
    @ViewBuilder private func buttons(_ n: CsengoCard, first: Bool) -> some View {
        VKButton(n.action, primary: first, height: 44) { model.handle(n.id); onGo(n.screen) }
        Button("Később") { model.later(n.id) }
            .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            .padding(.horizontal, 18).frame(minHeight: 44)
            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil)
            .glassEffect(.regular.interactive(), in: .capsule)
            .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
            .buttonStyle(.plain)
            .accessibilityHint("Holnapig félreteszi")
    }

    private func earlierRow(_ n: CsengoCard) -> some View {
        Button { onGo(n.screen) } label: {
            HStack(spacing: 14) {
                VKGlyphDisc(icon: n.icon, hue: n.hue, size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(n.title).font(.body.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text("\(n.area) · \(n.when)").font(.footnote).foregroundStyle(VK.ink3)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 56).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja: \(n.area)")
    }
}
