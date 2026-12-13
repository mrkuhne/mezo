import SwiftUI
import BoopDesign

// The Atrium's controls. A thing you can press always looks pressable: a filled or outlined capsule, or a row with a
// chevron. Text alone is never a button.

struct ATButton: View {
    enum Kind { case primary, secondary, quiet }
    let title: String
    var symbol: String?
    var kind: Kind = .primary
    var compact = false
    var wide = false
    let action: () -> Void

    init(_ title: String, symbol: String? = nil, kind: Kind = .primary, compact: Bool = false, wide: Bool = false,
         action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.kind = kind; self.compact = compact; self.wide = wide; self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).font(.system(size: compact ? 13 : 15, weight: .medium)) }
                Text(title).font(compact ? .footnote.weight(.semibold) : .subheadline.weight(.semibold)).lineLimit(1)
                if kind == .quiet { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)) }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, kind == .quiet ? 2 : (compact ? 14 : 20))
            .frame(maxWidth: wide ? .infinity : nil)
            .frame(height: compact ? 36 : 48)
            .background {
                switch kind {
                case .primary:
                    Capsule(style: .continuous).fill(AT.sage)
                        .overlay { Capsule(style: .continuous).strokeBorder(.white.opacity(0.28), lineWidth: 1) }
                        .shadow(color: AT.shade.opacity(0.22), radius: 8, y: 4)
                case .secondary:
                    Capsule(style: .continuous).fill(AT.plate)
                        .overlay { Capsule(style: .continuous).strokeBorder(AT.ink.opacity(0.16), lineWidth: 1) }
                case .quiet:
                    Color.clear
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle())
    }

    private var ink: Color {
        switch kind { case .primary: AT.onSage; case .secondary: AT.ink; case .quiet: AT.sageDeep }
    }
}

/// A small choice or fact in a capsule.
struct ATChip: View {
    let text: String
    var symbol: String?
    var hue: ATHue?
    var selected = false
    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)) }
            Text(text).font(.footnote.weight(.medium)).lineLimit(1)
        }
        .foregroundStyle(selected ? AT.onSage : (hue?.text ?? AT.ink2))
        .padding(.horizontal, 10).frame(height: 28)
        .background {
            Capsule(style: .continuous).fill(selected ? AT.sage : (hue?.color.opacity(0.16) ?? AT.well))
        }
    }
}

/// A row of the floor: what it is, its value, and — when it leads somewhere — a chevron. At least 52 pt tall.
struct ATRow<Lead: View>: View {
    let title: String
    var detail: String?
    var value: String?
    var valueHue: ATHue?
    var action: (() -> Void)?
    @ViewBuilder var lead: () -> Lead

    var body: some View {
        let row = HStack(spacing: 12) {
            lead()
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).foregroundStyle(AT.ink).fixedSize(horizontal: false, vertical: true)
                if let detail { Text(detail).font(.footnote).foregroundStyle(AT.ink3).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            if let value {
                Text(value).font(.atTitle(17, relativeTo: .body)).monospacedDigit()
                    .foregroundStyle(valueHue?.text ?? AT.ink).multilineTextAlignment(.trailing)
            }
            if action != nil {
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(AT.ink3)
            }
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        if let action {
            Button(action: action) { row }.buttonStyle(ATPressStyle(scale: 0.985))
        } else {
            row.accessibilityElement(children: .combine)
        }
    }
}

extension ATRow where Lead == EmptyView {
    init(title: String, detail: String? = nil, value: String? = nil, valueHue: ATHue? = nil, action: (() -> Void)? = nil) {
        self.init(title: title, detail: detail, value: value, valueHue: valueHue, action: action) { EmptyView() }
    }
}

/// Rows between hairlines, no box around them.
struct ATRows<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content()) { subviews in
                ForEach(Array(subviews.enumerated()), id: \.offset) { i, v in
                    if i > 0 { ATRule() }
                    v
                }
            }
        }
    }
}

/// A round mark in front of a row: a glyph or symbol on a tinted disc.
struct ATMark: View {
    var symbol: String?
    var glyph: ATGlyph?
    var hue: ATHue = .sage
    var size: CGFloat = 36
    var body: some View {
        ZStack {
            Circle().fill(hue.color.opacity(0.16))
            if let glyph { ATGlyphView(glyph: glyph, size: size * 0.52, weight: 1.6, color: hue.text) }
            else if let symbol { Image(systemName: symbol).font(.system(size: size * 0.42, weight: .regular)).foregroundStyle(hue.text) }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// More of the same thing, one tap away: a title that opens its content in place.
struct ATDisclosure<Content: View>: View {
    let title: String
    var note: String?
    @State private var open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder let content: () -> Content

    init(_ title: String, note: String? = nil, open: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.title = title; self.note = note; _open = State(initialValue: open); self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : ATMotion.nav) { open.toggle() }
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.body.weight(.medium)).foregroundStyle(AT.ink)
                        if let note { Text(note).font(.footnote).foregroundStyle(AT.ink3) }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(AT.ink3)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(ATPressStyle(scale: 0.985))
            .accessibilityHint(open ? "Összecsukja" : "Kinyitja")
            if open {
                content()
                    .padding(.bottom, 12)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -8)))
            }
        }
        .sensoryFeedback(.selection, trigger: open)
    }
}

/// Cards you swipe through, with the dots that say how many there are. Never inside a card.
struct ATCarousel<Item: Identifiable, Card: View>: View {
    let items: [Item]
    var cardWidth: CGFloat?
    @ViewBuilder let card: (Item) -> Card
    @State private var at: Item.ID?

    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: AT.gap) {
                    ForEach(items) { item in
                        card(item)
                            .containerRelativeFrame(.horizontal) { w, _ in cardWidth ?? (w - AT.margin * 2 - 28) }
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.vertical, 6)
            }
            .contentMargins(.horizontal, AT.margin, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $at)
            .scrollIndicators(.hidden)
            if items.count > 1 {
                HStack(spacing: 6) {
                    ForEach(items) { item in
                        let on = item.id == (at ?? items.first?.id)
                        Capsule().fill(on ? AT.sage : AT.track).frame(width: on ? 16 : 6, height: 6)
                    }
                }
                .animation(ATMotion.component, value: at)
                .accessibilityHidden(true)
            }
        }
    }
}
