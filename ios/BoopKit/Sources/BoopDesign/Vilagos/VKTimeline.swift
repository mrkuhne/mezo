import SwiftUI

/// One row of a day's timeline: the time, a lit disc with the glyph and a rail fading from the hue, the title and
/// the detail. `planned` draws a dashed empty disc.
public struct VKTimelineRow: View {
    let time: String
    let title: String
    let detail: String
    let color: Color
    let icon: String
    var planned: Bool
    var last: Bool
    public init(time: String, title: String, detail: String, color: Color, icon: String, planned: Bool = false, last: Bool = false) {
        self.time = time; self.title = title; self.detail = detail; self.color = color; self.icon = icon
        self.planned = planned; self.last = last
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(time).font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(VK.ink3)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: 52, alignment: .trailing).padding(.top, 10)
            VStack(spacing: 0) {
                ZStack {
                    if planned {
                        Circle().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    } else {
                        Circle().fill(color.opacity(0.25))
                        Circle().fill(color).frame(width: 30, height: 30).blur(radius: 10).opacity(0.5)
                    }
                    Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(planned ? VK.ink3 : color)
                }
                .frame(width: 34, height: 34)
                if !last {
                    Rectangle().fill(LinearGradient(colors: [color.opacity(0.35), VK.hairline], startPoint: .top, endPoint: .bottom))
                        .frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(planned ? VK.ink2 : VK.ink)
                if !detail.isEmpty {
                    Text(detail).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 6).padding(.bottom, last ? 8 : 18)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.top, 6)
        .accessibilityElement(children: .combine)
    }
}

/// One item of a day's timeline in the Kaja-minta look (spec §12.4, `mezo-r36n9.288.24`): the time in a quiet column,
/// then the item on glass (radius 16) washed in its hue from the leading edge, the glossy 3D icon, the name, a detail
/// line (or the macro chips of a meal) and, when the item has one, its mini score on the trailing edge. No hour grid
/// (owner decision): the items simply follow each other. `planned` (not happened yet) dims the glass, wash and icon.
public struct VKTimelineItem: View {
    let time: String
    let title: String
    let detail: String
    let hue: Color
    let symbol: String
    var art: String?
    var planned: Bool
    var macros: [(VKMacro, Double)]
    var score: Int?
    var scoreHue: Color?
    /// How the row is drawn: in its own glass box, bare (inside one module), or as a station on a continuous line.
    public enum Chrome: Sendable { case glass, bare, station }
    var chrome: Chrome = .glass
    /// A station's place on the line: the line starts at the first and ends at the last station.
    var first = false, last = false

    public init(time: String, title: String, detail: String, hue: Color, symbol: String, art: String? = nil,
                planned: Bool = false, macros: [(VKMacro, Double)] = [], score: Int? = nil, scoreHue: Color? = nil,
                chrome: Chrome, first: Bool = false, last: Bool = false) {
        self.init(time: time, title: title, detail: detail, hue: hue, symbol: symbol, art: art, planned: planned,
                  macros: macros, score: score, scoreHue: scoreHue)
        self.chrome = chrome; self.first = first; self.last = last
    }

    public init(time: String, title: String, detail: String, hue: Color, symbol: String, art: String? = nil,
                planned: Bool = false, macros: [(VKMacro, Double)] = [], score: Int? = nil, scoreHue: Color? = nil) {
        self.time = time; self.title = title; self.detail = detail; self.hue = hue; self.symbol = symbol; self.art = art
        self.planned = planned; self.macros = macros; self.score = score; self.scoreHue = scoreHue
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    public var body: some View {
        // the time sits above the item at the accessibility text sizes, where the 40 pt column would cut it
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        layout {
            Text(time).font(chrome == .station ? .caption.weight(.semibold) : .caption).monospacedDigit().foregroundStyle(chrome == .station ? VK.ink2 : VK.ink3)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: typeSize.isAccessibilitySize ? nil : 40, alignment: .leading)
            if chrome == .station, !typeSize.isAccessibilitySize { rail }
            item
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }

    private var item: some View {
        HStack(spacing: 10) {
            VKGlossIcon(symbol: symbol, hue: hue, size: 17, art: art).frame(width: 32, height: 32)
                .saturation(planned ? 0.3 : 1).opacity(planned ? 0.7 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(planned ? VK.ink2 : VK.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
                if !macros.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 7) { chips }
                        VStack(alignment: .leading, spacing: 2) { chips }
                    }
                } else if !detail.isEmpty {
                    Text(detail).font(.caption2.weight(.medium)).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            if let score { VKMiniScore(score: score, hue: scoreHue ?? hue) }
        }
        .padding(.horizontal, chrome == .glass ? 10 : 0).padding(.vertical, 8)
        .frame(minHeight: chrome == .station ? 56 : 48)
        .modifier(Box(on: chrome == .glass, planned: planned, hue: hue))
    }

    /// The row's own glass box with its tint (the shipped form), or nothing.
    private struct Box: ViewModifier {
        let on: Bool, planned: Bool, hue: Color
        func body(content: Content) -> some View {
            if on {
                content.background { VKGlass(radius: 16).opacity(planned ? 0.6 : 1) }
                    .vkTint(hue, at: .leading, strength: planned ? 0.07 : 0.14, radius: 16)
            } else { content }
        }
    }

    /// The station's piece of the continuous line: the line itself and this moment's dot (hollow while only planned).
    private var rail: some View {
        ZStack {
            VStack(spacing: 0) {
                Rectangle().fill(first ? Color.clear : VK.ink3.opacity(0.45)).frame(width: 1.5)
                Rectangle().fill(last ? Color.clear : VK.ink3.opacity(0.45)).frame(width: 1.5)
            }
            Circle().fill(planned ? VK.ground : hue).frame(width: 11, height: 11)
                .overlay(Circle().strokeBorder(planned ? VK.ink3 : VK.ground, lineWidth: planned ? 1.5 : 2))
        }
        .frame(width: 14)
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder private var chips: some View {
        ForEach(macros.indices, id: \.self) { i in
            VKMacroChip(macro: macros[i].0, amount: macros[i].1, iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
        }
    }

    private var accessibility: String {
        var parts = [time, title]
        if !macros.isEmpty {
            parts.append(macros.map { "\($0.0.word) \(Int($0.1.rounded())) \($0.0.spokenUnit)" }.joined(separator: ", "))
        } else if !detail.isEmpty { parts.append(detail) }
        if planned { parts.append("tervezett") }
        if let score { parts.append("pontszám \(score)") }
        return parts.joined(separator: ", ")
    }
}

/// A card head in the Kaja-minta look (spec §12, `mezo-r36n9.288.24`): the area's glossy 3D icon instead of the quiet
/// glyph, the title, an optional trailing note and the arrow when the card opens something.
public struct VKGlossCardHead: View {
    let symbol: String
    var art: String?
    let hue: Color
    let title: String
    var trailing: String?
    var arrow: Bool
    public init(symbol: String, art: String? = nil, hue: Color, title: String, trailing: String? = nil, arrow: Bool = true) {
        self.symbol = symbol; self.art = art; self.hue = hue; self.title = title; self.trailing = trailing; self.arrow = arrow
    }
    public var body: some View {
        HStack(spacing: 8) {
            VKGlossIcon(symbol: symbol, hue: hue, size: 15, art: art).frame(width: 28, height: 28)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.footnote.weight(.medium)).foregroundStyle(VK.ink3) }
            if arrow {
                Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3)
                    .accessibilityHidden(true)
            }
        }
    }
}
