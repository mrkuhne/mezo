import SwiftUI

// ATLAS · Porcelán — the calm card line (owner, 2026-12-28 on the movement card, 2026-12-30 „minden oldalra";
// mezo-r36n9.584 and .592): one small head opens a card (`PCCardHead`), what it says stands bare in white, one quiet
// button runs across the foot, nothing sits in a box of its own.

public enum PCCalm {
    public static let padding: CGFloat = 20
    /// The side inset on a card without padding: `PCTile(padding: 0)` already gives its rows the other 4 pt.
    public static let rowInset: CGFloat = 16
    /// The coloured line of the lead card (Atlas's message).
    public static let name = PCFont.bodyStrong
    /// What the card says.
    public static let says = Font.system(.body, design: .rounded).weight(.medium)
    /// The short coloured state under a card's name.
    public static let state = Font.system(.subheadline, design: .rounded).weight(.semibold)
}

/// The faint arrow of a card that opens a page; `symbol` for a card that opens in place.
public struct PCQuietChevron: View {
    let symbol: String
    public init(_ symbol: String = "chevron.right") { self.symbol = symbol }
    public var body: some View {
        Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(PC.ink3)
            .accessibilityHidden(true)
    }
}

/// The one quiet button across a card's foot. `value` stands at its end (a clock time).
public struct PCQuietButton: View {
    let title: String
    var value: String? = nil
    var symbol: String? = nil
    var chevron = false
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(title: String, value: String? = nil, symbol: String? = nil, chevron: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.value = value; self.symbol = symbol; self.chevron = chevron; self.action = action
    }

    public var body: some View {
        let big = typeSize.isAccessibilitySize
        let line = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
        Button(action: action) {
            HStack(spacing: 10) {
                line {
                    if let symbol { Image(systemName: symbol).font(.system(.subheadline).weight(.semibold)).foregroundStyle(PC.ink2) }
                    Text(title).font(.system(.body, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    if let value {
                        if !big { Spacer(minLength: 6) }
                        Text(value).font(.system(.body, design: .rounded).weight(.medium)).monospacedDigit()
                            .foregroundStyle(PC.ink2).fixedSize()
                    }
                }
                .frame(maxWidth: value != nil || big || chevron ? .infinity : nil, alignment: .leading)
                if chevron { PCQuietChevron() }
            }
            .padding(.horizontal, 20).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 50)
            .background(RoundedRectangle(cornerRadius: 25, style: .continuous).fill(.white.opacity(0.10)))
            .contentShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
        }
        .buttonStyle(PCPress())
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }
}

/// The head of a card (owner, 2026-12-30, after the Oura cards: „kisebb ikonok, a címszóval egy sorban, a címszó alatt
/// pedig színnel jelölve van a rövid kis status jelző"): a small clay icon, the name, under it the short state in the
/// card's colour. The icon stands bare („csak a kicsi ikon legyen az agyag"), centred on the two lines, and starts on the
/// card's own left edge: whatever stands under the head shares that edge (owner, 2026-12-31, after Oura: „fent van a bal
/// sarokban mellette cím és utána minden balra zártan alatta").
/// The state is the only coloured text of the card. `about` is the quiet line on what the card is for (owner, 2026-12-31):
/// under the head at the card's full width, so it never stands squeezed beside the icon.
public struct PCCardHead: View {
    public enum End: Equatable { case chevron, none, symbol(String) }
    let icon: String?
    let fallback: String
    let hue: PCHue
    let name: String
    let status: String?
    let stateColor: Color?
    let oneLine: Bool
    let quiet: Bool
    let about: String?
    let end: End
    @Environment(\.dynamicTypeSize) private var typeSize

    /// `icon` is a picture of the app's catalog; without one the clay picture of the `fallback` symbol stands there.
    /// `oneLine` keeps the name on one line and shrinks it: a narrow card in a carousel (at the largest sizes „név · 30 nap"
    /// takes a line for each part). `quiet`: the status explains instead of stating, in plain grey.
    public init(icon: String? = nil, fallback: String, hue: PCHue, name: String, status: String? = nil,
                stateColor: Color? = nil, oneLine: Bool = false, quiet: Bool = false, about: String? = nil, end: End = .chevron) {
        self.icon = icon; self.fallback = fallback; self.hue = hue; self.name = name; self.status = status
        self.stateColor = stateColor; self.oneLine = oneLine; self.quiet = quiet; self.about = about; self.end = end
    }

    private var seat: some View { PCLeadIcon(icon, fallback: fallback, hue: hue) }
    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            if oneLine {
                ForEach(typeSize.isAccessibilitySize ? name.components(separatedBy: " · ") : [name], id: \.self) { part in
                    Text(part).font(PCCalm.says).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.55)
                }
            } else {
                Text(name).font(PCCalm.says).foregroundStyle(PC.ink)
            }
            if let status { Text(status).font(quiet ? PCFont.footnote : PCCalm.state).foregroundStyle(stateColor ?? (quiet ? PC.ink2 : hue.text)) }
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private var mark: some View {
        switch end {
        case .chevron: PCQuietChevron()
        case .symbol(let s): PCQuietChevron(s)
        case .none: EmptyView()
        }
    }

    public var body: some View {
        if let about {
            VStack(alignment: .leading, spacing: 10) { head; PCAbout(about) }
        } else {
            head
        }
    }

    @ViewBuilder private var head: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                HStack { seat; Spacer(minLength: 8); mark }
                words.dynamicTypeSize(...DynamicTypeSize.accessibility3)   // above it a long word would break
            }
        } else {
            HStack(spacing: 10) { seat; words; mark }
        }
    }
}

/// **The small clay icon that opens a card, a door or a row**: its picture starts exactly on the leading edge, so the
/// words under it line up with it. The box is one width for every picture, so the names beside them line up too.
/// `icon` is a picture of the app's catalog; without one the clay picture of the `fallback` symbol stands there.
public struct PCLeadIcon: View {
    let icon: String?
    let fallback: String
    let hue: PCHue
    let size: CGFloat
    public init(_ icon: String? = nil, fallback: String, hue: PCHue, size: CGFloat = 22) {
        self.icon = icon; self.fallback = fallback; self.hue = hue; self.size = size
    }
    private var picture: String? {
        if let icon, PCObject.exists(icon) { return icon }
        return PCIconSet.name(fallback)
    }
    public var body: some View {
        Group {
            if let picture {
                Image(picture, bundle: .main).resizable().scaledToFit()
                    .shadow(color: .black.opacity(0.16), radius: 1.2, y: 0.8)   // as `PCSymbol`: lifts a cream piece off a pale card
            } else {
                Image(systemName: fallback).font(.system(size: size * 0.8, weight: .semibold, design: .rounded)).foregroundStyle(hue.text)
            }
        }
        .frame(width: size * 1.1, height: size, alignment: .leading)
        .accessibilityHidden(true)
    }
}

/// The quiet line that says what a card is for; `PCCardHead(about:)` draws it, a card without a head places it itself.
public struct PCAbout: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // above it a long word would break
    }
}

/// A whole card about one subject: the head inside it, then its rows, chart or words. On a page of its own a card used
/// to stand under a bare section title; that title (`PCGroupHead`) now stays only over a carousel, a row of separate
/// cards or a form. Raised by default (its rows open something); `pressed` for a card that is only read.
/// `inset`: the content brings no side padding of its own (a chart, a text); without it rows bring their own 16.
/// A long explaining `status` is `quiet` (grey); a short state wears the hue.
public struct PCCalmCard<Content: View>: View {
    let name: String
    let icon: String
    let hue: PCHue
    let status: String?
    let quiet: Bool
    let pressed: Bool
    let inset: Bool
    let accessory: AnyView?
    @ViewBuilder let content: Content

    public init(_ name: String, icon: String, hue: PCHue, status: String? = nil, quiet: Bool = false, pressed: Bool = false,
                inset: Bool = false, accessory: AnyView? = nil, @ViewBuilder content: () -> Content) {
        self.name = name; self.icon = icon; self.hue = hue; self.status = status?.isEmpty == true ? nil : status
        self.quiet = quiet; self.pressed = pressed; self.inset = inset; self.accessory = accessory; self.content = content()
    }

    private var inside: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                PCCardHead(fallback: icon, hue: hue, name: name, status: status, quiet: quiet, end: .none)
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                accessory
            }
            .padding(.horizontal, PCCalm.rowInset).padding(.top, 16).padding(.bottom, inset ? 12 : 4)
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, inset ? PCCalm.rowInset : 0).padding(.bottom, inset ? PCCalm.padding : 8)
        }
    }

    public var body: some View {
        if pressed {
            PCWell(padding: 0, radius: PC.tileRadius) { inside }
        } else {
            PCTile(padding: 0) { inside }
        }
    }
}
