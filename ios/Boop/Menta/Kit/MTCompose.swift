import SwiftUI

/// **The hero** — the first block of every main page and the answer to „mi a legfontosabb most?”: a two-tone
/// sentence (the lead in the accent, the verdict in ink), the page's object rising out of the slab's corner, and
/// under them the one thing to do (`foot`: a pill, a price tag, chips). One hero per page.
struct MTHero<Foot: View>: View {
    var eyebrow: String? = nil
    /// The first line, in the accent („Jó reggelt,”, „Edzésnap”).
    let lead: String
    /// The verdict, in ink — the server's or the page builder's own sentence.
    let title: String
    var text: String? = nil
    let object: String
    var objectSize: CGFloat = 148
    @ViewBuilder var foot: () -> Foot
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // at the accessibility sizes the object sits above the sentence and the sentence gets the full width
        // (beside the object a long word broke in two: „tartományb-an")
        let big = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: MT.s4) {
            VStack(alignment: .leading, spacing: MT.s2) {
                if let eyebrow {
                    Text(eyebrow.uppercased()).font(MT.over).tracking(1.6).foregroundStyle(MT.ink3)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(lead).font(MT.title).foregroundStyle(MT.leafText)
                    Text(title).font(MT.title).foregroundStyle(MT.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                if let text {
                    Text(text).font(MT.body).foregroundStyle(MT.ink2).lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // the text keeps clear of the object
            .padding(.trailing, big ? 0 : objectSize * 0.62)
            .padding(.top, big ? objectSize * 0.55 : 0)
            .frame(minHeight: objectSize * 0.56, alignment: .topLeading)
            foot()
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk(radius: MT.rHero)
        .overlay(alignment: .topTrailing) {
            MTObject(name: object, size: objectSize)
                .offset(x: 10, y: -objectSize * 0.20)
                .allowsHitTesting(false)
        }
        .padding(.top, objectSize * 0.20)
    }
}

/// **The product card** — one thing in a rail (a meal, an exercise, a recipe, a day): its object on a denser tile,
/// its name, one quiet line, the value in the price-tag voice, and optionally the coin. The whole card is a button;
/// the coin is its own.
struct MTProductCard: View {
    let object: String
    let title: String
    var line: String? = nil
    var value: String? = nil
    var unit: String? = nil
    var chip: MTChip? = nil
    var coin: (symbol: String, done: Bool, label: String, action: () -> Void)? = nil
    var width: CGFloat = 150
    let action: () -> Void

    var body: some View {
        Button { MTHaptic.tick(); action() } label: {
            VStack(alignment: .leading, spacing: MT.s2) {
                MTObject(name: object, size: 74)
                    .frame(maxWidth: .infinity)
                    .frame(height: 92)
                    .overlay(alignment: .topLeading) { if let chip { chip.padding(6) } }
                Text(title).font(MT.bodyStrong).foregroundStyle(MT.ink).lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                if let line { Text(line).font(MT.caption).foregroundStyle(MT.ink3).lineLimit(1) }
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    if let value {
                        Text(value).font(MT.num).foregroundStyle(MT.ink).monospacedDigit()
                        if let unit { Text(unit).font(MT.caption).foregroundStyle(MT.ink2) }
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 36)
            }
            .padding(MT.s3)
            .frame(width: width, alignment: .leading)
            .mtMilk(radius: 24)
            .contentShape(.rect(cornerRadius: 24))
        }
        .mtPressable()
        .overlay(alignment: .bottomTrailing) {
            if let coin {
                MTCoin(symbol: coin.symbol, done: coin.done, size: 34, label: coin.label, action: coin.action)
                    .padding(6)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// A horizontal rail: bare on the ground (never inside a slab), with the page margin as its first inset.
struct MTRail<Content: View>: View {
    var spacing: CGFloat = MT.s3
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: spacing) { content() }
                .padding(.horizontal, MT.margin)
                .padding(.top, 4).padding(.bottom, 18)   // room for the cards' drop
                .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .padding(.bottom, -14)
    }
}

/// **A metric tile** — one number that opens its own page: what it is, the price tag, and one supporting thing
/// (a chip, a spark). Two or three stand in a row under the hero.
/// **The tile row** — the three tiles under every hero sit side by side; at the accessibility text sizes they stack, so
/// a label never truncates to „Pont…". Every page's tile row goes through this one container.
struct MTTileRow<Content: View>: View {
    var alignment: VerticalAlignment = .top
    @ViewBuilder var content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: MT.s3))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: MT.s3))
        layout { content() }
    }
}

struct MTMetricTile<Support: View>: View {
    let label: String
    let value: String?
    var unit: String? = nil
    var object: String? = nil
    var ink: MTInk = .leaf
    var action: (() -> Void)? = nil
    @ViewBuilder var support: () -> Support

    var body: some View {
        let tile = VStack(alignment: .leading, spacing: MT.s2) {
            // the object climbs out of the tile's corner, so the label keeps the whole width
            Text(label).font(MT.label).foregroundStyle(MT.ink2).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.trailing, object == nil ? 0 : 22)
                .frame(minHeight: 22, alignment: .topLeading)
            MTPriceTag(value: value, unit: unit, small: true, ink: value == nil ? MT.ink3 : MT.ink)
            support()
        }
        .padding(MT.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk(radius: 24)
        .overlay(alignment: .topTrailing) {
            if let object {
                MTObject(name: object, size: 44, grounded: false).offset(x: 6, y: -18).allowsHitTesting(false)
            }
        }
        .padding(.top, object == nil ? 0 : 14)
        .contentShape(.rect(cornerRadius: 24))

        if let action {
            Button { MTHaptic.tick(); action() } label: { tile }.mtPressable()
        } else {
            tile
        }
    }
}

extension MTMetricTile where Support == EmptyView {
    init(label: String, value: String?, unit: String? = nil, object: String? = nil, ink: MTInk = .leaf,
         action: (() -> Void)? = nil) {
        self.init(label: label, value: value, unit: unit, object: object, ink: ink, action: action) { EmptyView() }
    }
}

/// A fold: a head that opens its content in place (progressive disclosure — the Explore layer under a Glance row).
struct MTFold<Content: View>: View {
    let title: String
    var line: String? = nil
    var startsOpen: Bool = false
    @ViewBuilder var content: () -> Content

    @State private var open = false
    @State private var armed = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                MTHaptic.select()
                withAnimation(MTMotion.pick(MTMotion.component, reduce: reduce)) { open.toggle() }
            } label: {
                HStack(spacing: MT.s2) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(MT.sub).foregroundStyle(MT.ink)
                        if let line { Text(line).font(MT.caption).foregroundStyle(MT.ink3) }
                    }
                    Spacer(minLength: MT.s2)
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .bold)).foregroundStyle(MT.ink2)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .frame(width: 32, height: 32).background(MT.milkStrong, in: .circle)
                }
                .frame(minHeight: 48)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(open ? "nyitva" : "zárva")
            if open {
                content()
                    .padding(.top, MT.s3)
                    .transition(reduce ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, MT.s5).padding(.vertical, MT.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
        .clipShape(.rect(cornerRadius: MT.rCard, style: .continuous))
        .onAppear { if !armed { armed = true; open = startsOpen } }
    }
}
