import SwiftUI

/// Atlas's face, small (Rosé, mezo-r36n9.429): the meridian coin. Was the amber orb; the type keeps its name so every
/// place that showed the companion now shows Atlas.
public struct VKBoopDot: View {
    var size: CGFloat
    public init(size: CGFloat = 28) { self.size = size }
    public var body: some View { RZAtlasCoin(size: size) }
}

/// „Boop üzenete": the coaching card — title next to Boop's face, the text fading out over its last lines, the
/// time and an arrow into the chat. The main area is one button; an optional bottom row (`row`) has its own tap.
/// A quiet row at the bottom of Boop's card („Boop a tegnapodról”, `mezo-r36n9.327`): its own tap, under a thin rule.
public struct VKBoopCardRow: Sendable {
    public let title: String
    public let subtitle: String
    public let hint: String
    public init(title: String, subtitle: String, hint: String) { self.title = title; self.subtitle = subtitle; self.hint = hint }
}

public struct VKBoopMessageCard: View {
    let title: String
    let text: String
    let time: String?
    let onOpen: () -> Void
    var lineLimit: Int
    var row: VKBoopCardRow?
    var onRow: () -> Void
    public init(title: String, text: String, time: String?, lineLimit: Int = 5, row: VKBoopCardRow? = nil,
                onRow: @escaping () -> Void = {}, onOpen: @escaping () -> Void) {
        self.title = title; self.text = text; self.time = time; self.lineLimit = lineLimit; self.onOpen = onOpen
        self.row = row; self.onRow = onRow
    }
    public var body: some View {
        VKTintCard(hue: VK.terheles, strength: 0.18, padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            VKBoopDot(size: 30)
                            Text(title).font(RZType.title).foregroundStyle(RZ.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        Text(text).font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.88))
                            .multilineTextAlignment(.leading).lineLimit(lineLimit)
                            .fixedSize(horizontal: false, vertical: true)
                            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.62),
                                                         .init(color: .black.opacity(0.35), location: 1)],
                                                 startPoint: .top, endPoint: .bottom))
                        HStack {
                            if let time { Text(time).font(.footnote).foregroundStyle(VK.ink3) }
                            Spacer()
                            Image(systemName: "arrow.right").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                                .frame(width: 44, height: 44).background(VK.fg.opacity(0.10), in: .circle)
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Atlas üzenete: \(title). \(text)")
                .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
                .accessibilityAddTraits(.isButton)

                if let row {
                    Rectangle().fill(VK.fg.opacity(0.12)).frame(height: 1).accessibilityHidden(true)
                    Button(action: onRow) {
                        HStack(spacing: 12) {
                            VKBoopDot(size: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(row.subtitle).font(.footnote).foregroundStyle(VK.ink2).lineLimit(1)
                            }
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.title). \(row.subtitle)")
                    .accessibilityHint(row.hint)
                    .accessibilityAddTraits(.isButton)
                }
            }
        }
    }
}
