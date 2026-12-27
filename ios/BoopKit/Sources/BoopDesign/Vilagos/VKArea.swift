import SwiftUI

/// The rooms' pieces in the new look (S6 `mezo-r36n9.288.10`): inner tabs, a week of bars, the night's stages, a row
/// of three numbers, one card of icon buttons, the "ask Boop" row and a list of days. Compositions of §11 tokens —
/// the `NKArea*` blocks' behaviour in the dark kit's dress.

/// One number of a stat row.
public struct VKStat: Identifiable {
    public let id = UUID()
    let value: String?, unit: String, label: String, trend: Int, hot: Bool, upIsGood: Bool?
    /// `trend`: 1 up, −1 down, 0 none — the arrow's colour is neutral unless `upIsGood` says which way is better.
    /// `hot`: the row's main number, in the hue.
    public init(value: String?, unit: String = "", label: String, trend: Int = 0, hot: Bool = false, upIsGood: Bool? = nil) {
        self.value = value; self.unit = unit; self.label = label; self.trend = trend; self.hot = hot; self.upIsGood = upIsGood
    }
    var arrowColor: Color {
        guard let upIsGood else { return VK.ink2 }
        return (trend > 0) == upIsGood ? VK.better : VK.worse
    }
}

/// A kit card with the §12.2 tint: a soft wash of the card's own hue from one corner (22 % top-leading by default).
/// The tinted counterpart of `VKCard` for every card that belongs to an area or a factor (mezo-r36n9.288.25).
public struct VKTintCard<Content: View>: View {
    let hue: Color
    var corner: UnitPoint
    var strength: Double
    var padding: CGFloat
    @ViewBuilder var content: Content
    public init(hue: Color, at corner: UnitPoint = .topLeading, strength: Double = 0.22, padding: CGFloat = 18,
                @ViewBuilder content: () -> Content) {
        self.hue = hue; self.corner = corner; self.strength = strength; self.padding = padding; self.content = content()
    }
    public var body: some View {
        VKCard(padding: padding) { content }.vkTint(hue, at: corner, strength: strength)
    }
}

/// Up to three numbers side by side in one card, thin rules between them.
public struct VKStatRow: View {
    let stats: [VKStat]
    let hue: Color
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ stats: [VKStat], hue: Color) { self.stats = stats; self.hue = hue }
    public var body: some View {
        VKTintCard(hue: hue, strength: 0.18, padding: 16) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                      : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            layout {
                ForEach(Array(stats.enumerated()), id: \.element.id) { k, s in
                    if k > 0 && !typeSize.isAccessibilitySize {
                        Rectangle().fill(VK.hairline).frame(width: 1, height: 44).padding(.horizontal, 10)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(s.value ?? "–").font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                                .foregroundStyle(s.value == nil ? VK.ink3 : (s.hot ? hue : VK.ink))
                                .lineLimit(1).minimumScaleFactor(0.6)
                            if !s.unit.isEmpty { Text(s.unit).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3) }
                            if s.trend != 0 {
                                PCSymbol(s.trend > 0 ? "arrow.up" : "arrow.down").font(.caption.weight(.bold))
                                    .foregroundStyle(s.arrowColor)
                            }
                        }
                        Text(s.label).font(.caption).foregroundStyle(VK.ink2).lineLimit(2).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(s.label): \(s.value.map { "\($0) \(s.unit)" } ?? "nincs adat")"
                                        + (s.trend > 0 ? ", emelkedik" : s.trend < 0 ? ", csökken" : ""))
                }
            }
        }
    }
}

