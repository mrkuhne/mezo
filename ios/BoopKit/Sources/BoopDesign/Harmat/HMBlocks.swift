import SwiftUI

// The reference's block vocabulary (round 2, 2026-12-14): capsule segments, quick-action tiles, the photo workout
// card, list rows as small cards with a round thumbnail, concentric rings with a legend, a big ring with a stat list.
// Every block is data-free: pages hand them values the app already has.

/// **Capsule segments** (Nap · Hét · Hónap, Mind · Erő · Kardió): a milk track, the picked one an emerald capsule.
public struct HMSegmented<ID: Hashable>: View {
    let options: [(id: ID, title: String)]
    @Binding var selection: ID
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(_ options: [(id: ID, title: String)], selection: Binding<ID>) {
        self.options = options; self._selection = selection
    }
    public var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.id) { opt in
                let on = opt.id == selection
                Button {
                    withAnimation(reduce ? nil : HMMotion.component) { selection = opt.id }
                } label: {
                    Text(opt.title).font(.hmCaption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(on ? HM.onFill : HM.ink2)
                        .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if on { Capsule().fill(HM.emeraldFill).matchedGeometryEffect(id: "seg", in: ns)
                                .shadow(color: HM.emerald.opacity(0.28), radius: 6, y: 3) }
                        }
                        .contentShape(Capsule())
                        .frame(minHeight: 44)
                }
                .buttonStyle(HMPress())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .background(Capsule().fill(HM.panel).overlay(Capsule().strokeBorder(HM.panelEdge, lineWidth: 1)).padding(.vertical, 3))
    }
}

/// **A quick-action tile** (the reference's 2×2 grid): a coloured icon and two short lines on a white tile.
public struct HMQuickTile: View {
    let symbol: String
    var tone: HMTone
    let title: String
    var line: String?
    let action: () -> Void
    public init(_ symbol: String, tone: HMTone = .good, title: String, line: String? = nil, action: @escaping () -> Void) {
        self.symbol = symbol; self.tone = tone; self.title = title; self.line = line; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                HMIcon(symbol, tone: tone, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.footnote.weight(.semibold)).foregroundStyle(HM.ink).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let line { Text(line).font(.caption2).foregroundStyle(HM.ink3).lineLimit(1) }
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .hmTileBackground()
        }
        .buttonStyle(HMPress())
    }
}

extension View {
    /// The white tile the reference puts inside a panel: milk a touch whiter than the panel, a light edge.
    public func hmTileBackground(radius: CGFloat = 16) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(shape.fill(HM.tile)).overlay(shape.strokeBorder(HM.panelEdge, lineWidth: 1))
            .contentShape(shape)
    }
}

/// **A round photo** (meals, a workout's face): the picture filling a circle, or an icon in its wash when there is none.
public struct HMPhoto: View {
    let image: Image?
    var symbol: String
    var tone: HMTone
    var size: CGFloat
    var round: Bool
    public init(_ image: Image?, symbol: String = "fork.knife", tone: HMTone = .warm, size: CGFloat = 46, round: Bool = true) {
        self.image = image; self.symbol = symbol; self.tone = tone; self.size = size; self.round = round
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: round ? size / 2 : size * 0.28, style: .continuous)
        Group {
            if let image {
                image.resizable().scaledToFill().frame(width: size, height: size).clipShape(shape)
                    .overlay(shape.strokeBorder(.white.opacity(0.9), lineWidth: 2))
                    .shadow(color: HM.shadow(0.8), radius: 6, y: 3)
            } else {
                HMIcon(symbol, tone: tone, size: size)
            }
        }
        .accessibilityHidden(true)
    }
}

/// **A list row as its own small card** (the reference's exercise and meal lists): thumbnail, two lines, a trailing
/// mark. Rows sit 8 pt apart, straight inside a panel or on the ground.
public struct HMCardRow<Lead: View, Trailing: View>: View {
    @ViewBuilder var lead: Lead
    let title: String
    var line: String?
    var lineTone: HMTone
    @ViewBuilder var trailing: Trailing
    public init(title: String, line: String? = nil, lineTone: HMTone = .quiet,
                @ViewBuilder lead: () -> Lead, @ViewBuilder trailing: () -> Trailing) {
        self.title = title; self.line = line; self.lineTone = lineTone; self.lead = lead(); self.trailing = trailing()
    }
    public var body: some View {
        HStack(spacing: 12) {
            lead
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink).lineLimit(2)
                if let line { Text(line).font(.caption).foregroundStyle(lineTone.text).lineLimit(2) }
            }
            Spacer(minLength: 6)
            trailing
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(minHeight: 64)
        .hmTileBackground()
    }
}

/// **The photo card** (the reference's workout card): words and a round go-button on the left, a cut-out athlete
/// standing on the card's floor on the right.
public struct HMPhotoCard<Body: View>: View {
    let kicker: String?
    let title: String
    var line: String?
    var image: Image?
    var imageHeight: CGFloat
    var tone: HMTone
    var goLabel: String
    let action: (() -> Void)?
    @ViewBuilder var extra: Body
    public init(kicker: String? = nil, title: String, line: String? = nil, image: Image?, imageHeight: CGFloat = 200,
                tone: HMTone = .good, goLabel: String = "Indítás", action: (() -> Void)? = nil,
                @ViewBuilder extra: () -> Body) {
        self.kicker = kicker; self.title = title; self.line = line; self.image = image; self.imageHeight = imageHeight
        self.tone = tone; self.goLabel = goLabel; self.action = action; self.extra = extra()
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: HM.rPanel, style: .continuous)
        HStack(alignment: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                if let kicker { Text(kicker).font(.hmCaption).foregroundStyle(HM.ink3) }
                Text(title).font(.hmTitle).foregroundStyle(HM.ink).fixedSize(horizontal: false, vertical: true)
                if let line { Text(line).font(.caption).foregroundStyle(HM.ink3).fixedSize(horizontal: false, vertical: true) }
                extra
                Spacer(minLength: 6)
                if let action {
                    Button(action: action) {
                        Image(systemName: "arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(HM.ink)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(.white.opacity(0.92)))
                            .shadow(color: HM.shadow(1), radius: 8, y: 4)
                    }
                    .buttonStyle(HMPress())
                    .accessibilityLabel(goLabel)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if let image {
                image.resizable().scaledToFit()
                    .frame(height: imageHeight)
                    .padding(.top, 8).padding(.trailing, 6)
                    .accessibilityHidden(true)
            } else {
                // the neutral fallback: no person when the profile says nothing about who is training
                Image(systemName: "dumbbell.fill").font(.system(size: imageHeight * 0.26, weight: .semibold))
                    .foregroundStyle(tone.mark.opacity(0.55))
                    .frame(width: imageHeight * 0.6, height: imageHeight * 0.7)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: imageHeight + 8)
        .background(shape.fill(LinearGradient(colors: [HM.panelSheen, .clear], startPoint: .top, endPoint: .bottom)))
        .background(shape.fill(HM.panel))
        .background(alignment: .bottomTrailing) {
            Circle().fill(tone.soft).frame(width: imageHeight * 0.9).offset(x: 20, y: imageHeight * 0.3)
                .blur(radius: 2).clipped()
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(HM.panelEdge, lineWidth: 1))
        .compositingGroup()
        .shadow(color: HM.shadow(1), radius: 22, y: 10)
    }
}

extension HMPhotoCard where Body == EmptyView {
    public init(kicker: String? = nil, title: String, line: String? = nil, image: Image?, imageHeight: CGFloat = 200,
                tone: HMTone = .good, goLabel: String = "Indítás", action: (() -> Void)? = nil) {
        self.init(kicker: kicker, title: title, line: line, image: image, imageHeight: imageHeight, tone: tone,
                  goLabel: goLabel, action: action) { EmptyView() }
    }
}

/// **Concentric rings with a legend** (the reference's activity rings): up to four values, the outer one first.
public struct HMRingStack: View {
    public struct Item: Identifiable, Sendable {
        public var id: String { label }
        public var value: Double
        public var tone: HMTone
        public var label: String
        public var detail: String
        public init(value: Double, tone: HMTone, label: String, detail: String) {
            self.value = value; self.tone = tone; self.label = label; self.detail = detail
        }
    }
    let items: [Item]
    var size: CGFloat
    public init(_ items: [Item], size: CGFloat = 116) { self.items = Array(items.prefix(4)); self.size = size }
    public var body: some View {
        HStack(spacing: 18) {
            ZStack {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                    HMRing(item.value, tone: item.tone, width: 10).frame(width: size - CGFloat(i) * 28, height: size - CGFloat(i) * 28)
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(items) { item in
                    HStack(spacing: 8) {
                        Circle().fill(item.tone.mark).frame(width: 8, height: 8)
                        Text(item.label).font(.footnote.weight(.medium)).foregroundStyle(HM.ink2)
                        Spacer(minLength: 4)
                        Text(item.detail).font(.footnote.weight(.semibold)).foregroundStyle(HM.ink).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// **A big ring with a stat list beside it** (the reference's "Today's progress").
public struct HMRingStats: View {
    public struct Stat: Identifiable, Sendable {
        public var id: String { label }
        public var symbol: String
        public var tone: HMTone
        public var label: String
        public var value: String
        public init(symbol: String, tone: HMTone, label: String, value: String) {
            self.symbol = symbol; self.tone = tone; self.label = label; self.value = value
        }
    }
    let value: Double
    let center: String
    var caption: String?
    var tone: HMTone
    let stats: [Stat]
    public init(value: Double, center: String, caption: String? = nil, tone: HMTone = .good, stats: [Stat]) {
        self.value = value; self.center = center; self.caption = caption; self.tone = tone; self.stats = stats
    }
    public var body: some View {
        HStack(spacing: 18) {
            HMRing(value, tone: tone, width: 11) {
                VStack(spacing: 0) {
                    Text(center).font(.hmNumberL).foregroundStyle(HM.ink).contentTransition(.numericText())
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if let caption { Text(caption).font(.caption2).foregroundStyle(HM.ink3).lineLimit(1) }
                }
                .padding(10)
            }
            .frame(width: 118, height: 118)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(caption ?? ""): \(center)")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(stats.enumerated()), id: \.element.id) { i, s in
                    if i > 0 { Rectangle().fill(HM.hairline).frame(height: 1) }
                    HStack(spacing: 8) {
                        Image(systemName: s.symbol).font(.caption.weight(.bold)).foregroundStyle(s.tone.text)
                            .frame(width: 18)
                        Text(s.label).font(.caption).foregroundStyle(HM.ink2).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(s.value).font(.footnote.weight(.semibold)).foregroundStyle(HM.ink).lineLimit(1)
                            .minimumScaleFactor(0.8).monospacedDigit()
                    }
                    .frame(minHeight: 30)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// A small ring with its percentage inside (the reference's macro rings).
public struct HMMiniRing: View {
    let value: Double
    var tone: HMTone
    var size: CGFloat
    public init(_ value: Double, tone: HMTone, size: CGFloat = 40) { self.value = value; self.tone = tone; self.size = size }
    public var body: some View {
        HMRing(value, tone: tone, width: 4) {
            Text("\(Int((min(9.99, max(0, value)) * 100).rounded())) %").font(.system(size: size * 0.24, weight: .semibold))
                .foregroundStyle(HM.ink2).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
