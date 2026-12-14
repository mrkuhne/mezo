import SwiftUI
import BoopDesign

/// `01 · A MAI NAPOD` — the numbered label that opens a section (spec §2, signature 3).
struct KVSectionLabel<Trailing: View>: View {
    let index: Int
    let title: String
    var hue: KVHue = .sage
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(String(format: "%02d", index)).kvLabel(hue.ink).accessibilityHidden(true)
            Text(title).kvLabel(KV.ink2).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, KV.margin)
        .padding(.top, KV.s28)
        .padding(.bottom, KV.s12)
    }
}

extension KVSectionLabel where Trailing == EmptyView {
    init(index: Int, title: String, hue: KVHue = .sage) {
        self.init(index: index, title: title, hue: hue) { EmptyView() }
    }
}

/// A quiet text link at the end of a section label („Összes”, „Részletek”).
struct KVLink: View {
    let title: String
    var hue: KVHue = .sage
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title).font(KVType.callout)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(hue.ink)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.kvPress)
    }
}

/// The pill button. `primary` = the one action of a block (sage, filled), `secondary` = raised paper,
/// `quiet` = text only.
struct KVPillButton: View {
    enum Kind { case primary, secondary, quiet }
    let title: String
    var kind: Kind = .primary
    var symbol: String? = nil
    var hue: KVHue = .sage
    var wide = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).font(KVType.bodyStrong).lineLimit(1).minimumScaleFactor(0.85)
                if let symbol { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)) }
            }
            .foregroundStyle(kind == .primary ? KV.onSage : (kind == .secondary ? KV.ink : hue.ink))
            .padding(.horizontal, kind == .quiet ? 6 : 22)
            .frame(minHeight: 48)
            .frame(maxWidth: wide ? .infinity : nil)
            .background {
                switch kind {
                case .primary:
                    Capsule().fill(KVHue.sage.strong)
                        .shadow(color: KV.liftShade, radius: 8, x: 3, y: 5)
                case .secondary: KVRaisedShape(radius: 24, lift: 0.6)
                case .quiet: Color.clear
                }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.kvPress)
    }
}

/// A round raised control with one glyph (calendar, account, settings).
struct KVRoundButton: View {
    let symbol: String
    let label: String
    var hint: String? = nil
    var size: CGFloat = 44
    /// The page's main act as an icon (✓ Megvan, ▶ Indítás, ✓ Mentés): filled sage instead of the raised pebble.
    var primary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.38, weight: primary ? .semibold : .regular))
                .foregroundStyle(primary ? KV.onSage : KV.ink2)
                .frame(width: size, height: size)
                .background {
                    if primary {
                        Circle().fill(KVHue.sage.strong).shadow(color: KV.liftShade, radius: 8, x: 3, y: 5)
                    } else {
                        KVRaisedShape(radius: size / 2, lift: 0.55)
                    }
                }
                .contentShape(.circle)
        }
        .buttonStyle(.kvPress)
        .accessibilityLabel(label)
        .accessibilityHint(hint ?? "")
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A small capsule: a state word, a filter, a tag. Tinted and flat when it only says something; raised when it acts.
struct KVChip: View {
    let text: String
    var hue: KVHue? = nil
    var symbol: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        let label = HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .bold)) }
            Text(text).font(KVType.caption).lineLimit(1)
        }
        .foregroundStyle(hue?.ink ?? KV.ink2)
        .padding(.horizontal, 11)
        .frame(minHeight: 28)

        if let action {
            Button(action: action) {
                label.frame(minHeight: 36).background { KVRaisedShape(radius: 18, lift: 0.45) }
                    .frame(minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(.kvPress)
        } else {
            label.background { Capsule().fill(hue?.tint ?? KV.well) }
        }
    }
}

/// Progressive disclosure: a header row that opens and closes what belongs under it.
struct KVExpander<Content: View>: View {
    let closedTitle: String
    let openTitle: String
    var hue: KVHue = .sage
    @Binding var open: Bool
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if open {
                content().transition(.opacity.combined(with: .move(edge: .top)))
            }
            Button {
                withAnimation(KVMotion.pick(KVMotion.component, reduce: reduceMotion)) { open.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Text(open ? openTitle : closedTitle).font(KVType.callout)
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .foregroundStyle(hue.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityHint(open ? "Összecsukja a részleteket." : "Megmutatja a részleteket.")
        }
        .clipped()
    }
}

/// A quiet line about the data's state: no net, not refreshed, a failed save.
struct KVNotice: View {
    let text: String
    var symbol: String = "wifi.slash"
    var hue: KVHue = .brick
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(hue.ink)
            Text(text).font(KVType.callout).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let actionTitle, let action {
                Button(actionTitle, action: action).font(KVType.callout).foregroundStyle(hue.ink)
                    .frame(minWidth: 44, minHeight: 44).buttonStyle(.kvPress)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .kvFlat(radius: KV.rControl, tint: hue.tint)
        .accessibilityElement(children: .combine)
    }
}

/// An empty state: one calm line of what belongs here and, when there is one, the way to fill it.
struct KVEmpty: View {
    let title: String
    var text: String? = nil
    var symbol: String? = nil
    var hue: KVHue = .sage
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 20, weight: .light)).foregroundStyle(hue.ink)
            }
            Text(title).font(KVType.bodyStrong).foregroundStyle(KV.ink)
            if let text {
                Text(text).font(KVType.callout).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                KVPillButton(title: actionTitle, kind: .secondary, action: action).padding(.top, 4)
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.well.opacity(0.55))
    }
}

/// The loading look: soft paper bones that breathe (no shimmer sweep; still under Reduce Motion).
struct KVBone: View {
    var width: CGFloat? = nil
    var height: CGFloat = 14
    var radius: CGFloat = 7
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(KV.sand.opacity(on ? 0.75 : 0.4))
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { on = true }
            }
            .accessibilityHidden(true)
    }
}

/// A skeleton card: the shape of what is coming.
struct KVSkeletonCard: View {
    var lines = 3
    var height: CGFloat? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            KVBone(width: 120, height: 11)
            ForEach(0..<lines, id: \.self) { i in KVBone(width: i == lines - 1 ? 160 : nil) }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, minHeight: height, alignment: .topLeading)
        .kvFlat(radius: KV.rCard, tint: KV.well.opacity(0.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm.")
    }
}

/// A small tinted tile: line icon in the hue, a title, a value line. Raised when it has an action.
struct KVTile<Icon: View>: View {
    let title: String
    var value: String? = nil
    var sub: String? = nil
    var hue: KVHue
    var action: (() -> Void)? = nil
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        let body = VStack(alignment: .leading, spacing: 6) {
            icon().foregroundStyle(hue.ink).frame(height: 26, alignment: .leading)
            Spacer(minLength: 2)
            Text(title).font(KVType.callout).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.8)
            if let value { Text(value).font(KVType.numS).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.7) }
            if let sub { Text(sub).font(KVType.caption).foregroundStyle(KV.ink2).lineLimit(2).minimumScaleFactor(0.85) }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)

        if let action {
            Button(action: action) {
                body.kvRaised(radius: KV.rTile, tint: hue.tint, lift: 0.7)
                    .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
            }
            .buttonStyle(.kvPress)
        } else {
            body.kvFlat(radius: KV.rTile, tint: hue.tint)
        }
    }
}

/// One fact in a row of facts: a small label over a value.
struct KVFact: View {
    let label: String
    let value: String
    var hue: KVHue? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).kvLabel()
            Text(value).font(KVType.numS).foregroundStyle(hue?.ink ?? KV.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A read-only row: a leading mark, a title with a note, and a trailing value.
struct KVRow<Leading: View, Trailing: View>: View {
    let title: String
    var note: String? = nil
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            leading().frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(KVType.body).foregroundStyle(KV.ink)
                if let note { Text(note).font(KVType.caption).foregroundStyle(KV.ink2) }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .frame(minHeight: 52)
    }
}

/// A hairline between read-only rows.
struct KVHair: View {
    var body: some View { Rectangle().fill(KV.hairline).frame(height: 1).accessibilityHidden(true) }
}
