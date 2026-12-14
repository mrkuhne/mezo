import SwiftUI

/// The six mood photographs of ATLAS Rosé (generated for this experiment, pastel landscapes with no people; asset
/// manifest in `docs/design_2.0/prototypes/atlas-rose/06-kepek-es-koltseg.md`). One per place, plus the night.
public enum RZPhoto: String, Sendable, CaseIterable {
    case ma = "rz-ma", etel = "rz-etel", naplo = "rz-naplo", edzes = "rz-edzes", test = "rz-test", alvas = "rz-alvas"
    public var image: Image { Image(rawValue, bundle: .module) }
    public static func of(_ tone: RZTone) -> RZPhoto {
        switch tone { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
}

/// **The photo card** — the reference's landscape tile: a mood photograph in a rounded glass frame, a soft fall to
/// the words at the bottom, a serif title in white and the white pill button sitting on the picture. At night the
/// photo dims under a warm umber veil. Content below the picture (`footer`) sits on the card's pearl glass.
public struct RZPhotoCard<Footer: View>: View {
    let photo: RZPhoto
    var eyebrow: String?
    let title: String
    var detail: String?
    var button: String?
    var buttonSymbol: String?
    /// What VoiceOver reads for the pill when its visible word is short (the text diet: „Este" → „Most kitöltöm · Este").
    var buttonLabel: String?
    var height: CGFloat
    var action: (() -> Void)?
    let footer: Footer
    @Environment(\.colorScheme) private var scheme

    public init(photo: RZPhoto, eyebrow: String? = nil, title: String, detail: String? = nil, button: String? = nil,
                buttonSymbol: String? = nil, buttonLabel: String? = nil, height: CGFloat = 230, action: (() -> Void)? = nil,
                @ViewBuilder footer: () -> Footer) {
        self.photo = photo; self.eyebrow = eyebrow; self.title = title; self.detail = detail; self.button = button
        self.buttonSymbol = buttonSymbol; self.buttonLabel = buttonLabel; self.height = height; self.action = action; self.footer = footer()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                photo.image.resizable().scaledToFill()
                    .frame(maxWidth: .infinity).frame(height: height).clipped()
                    .overlay(scheme == .dark ? Color(hex: 0x1B1210).opacity(0.38) : .clear)
                    .overlay(LinearGradient(stops: [.init(color: .black.opacity(0), location: 0.35), .init(color: Color(hex: 0x3A221B).opacity(0.62), location: 1)],
                                            startPoint: .top, endPoint: .bottom))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    if let eyebrow { Text(eyebrow).rzLabel(.white.opacity(0.88), tracking: 1.6) }
                    Text(title).font(RZType.hero).foregroundStyle(.white).lineLimit(3).minimumScaleFactor(0.8)
                        .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(.white.opacity(0.92)).lineLimit(3) }
                    if let button, let action {
                        Button(action: action) {
                            HStack(spacing: 8) {
                                Text(button).font(RZType.display(16, .semibold, relativeTo: .subheadline))
                                if let buttonSymbol { Image(systemName: buttonSymbol).font(.subheadline.weight(.semibold)).accessibilityHidden(true) }
                            }
                            .foregroundStyle(Color(hex: 0x3A221B))
                            .padding(.horizontal, 22).frame(minHeight: 46)
                            .background(Capsule().fill(.white).shadow(color: .black.opacity(0.18), radius: 10, y: 5))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(RZPress())
                        .accessibilityLabel(buttonLabel ?? button)
                        .padding(.top, 6)
                    }
                }
                .padding(20)
            }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: RZ.Radius.hero, bottomLeadingRadius: hasFooter ? 0 : RZ.Radius.hero,
                                              bottomTrailingRadius: hasFooter ? 0 : RZ.Radius.hero, topTrailingRadius: RZ.Radius.hero, style: .continuous))
            if hasFooter { footer.padding(16) }
        }
        .background { RZPaneShape(radius: RZ.Radius.hero, lift: .floating) }
        .clipShape(RoundedRectangle(cornerRadius: RZ.Radius.hero, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: RZ.Radius.hero, style: .continuous).strokeBorder(RZ.glassRim.opacity(0.9), lineWidth: 1.2))
        .shadow(color: RZ.glassShadow, radius: 24, x: 0, y: 14)
    }
    private var hasFooter: Bool { Footer.self != EmptyView.self }
}

public extension RZPhotoCard where Footer == EmptyView {
    init(photo: RZPhoto, eyebrow: String? = nil, title: String, detail: String? = nil, button: String? = nil,
         buttonSymbol: String? = nil, buttonLabel: String? = nil, height: CGFloat = 230, action: (() -> Void)? = nil) {
        self.init(photo: photo, eyebrow: eyebrow, title: title, detail: detail, button: button, buttonSymbol: buttonSymbol,
                  buttonLabel: buttonLabel, height: height, action: action) { EmptyView() }
    }
}

/// **The jewel tile** — the reference's square glass tiles: a copper line icon on pearl glass, or one of the three
/// accent stones — deep teal, copper, peach — or cocoa. Name under the icon, an optional small detail.
public struct RZJewelTile: View {
    public enum Stone: Sendable { case glass, teal, copper, peach, cocoa }
    let symbol: String
    let title: String
    var detail: String?
    var stone: Stone
    var height: CGFloat
    let action: () -> Void
    public init(_ symbol: String, title: String, detail: String? = nil, stone: Stone = .glass, height: CGFloat = 104,
                action: @escaping () -> Void) {
        self.symbol = symbol; self.title = title; self.detail = detail; self.stone = stone; self.height = height; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: RZMedal.line(symbol)).font(.system(size: 24, weight: .regular)).foregroundStyle(iconInk)
                    .frame(height: 30)
                Text(title).font(RZType.display(15, .semibold, relativeTo: .subheadline)).foregroundStyle(textInk)
                    .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                if let detail { Text(detail).font(.caption2.weight(.medium)).foregroundStyle(textInk.opacity(0.75)).lineLimit(1) }
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: height)
            .background { face }
            .contentShape(RoundedRectangle(cornerRadius: RZ.Radius.tile, style: .continuous))
        }
        .buttonStyle(RZPress(scale: 0.95))
        .accessibilityLabel(detail.map { "\(title), \($0)" } ?? title)
    }
    @ViewBuilder private var face: some View {
        let shape = RoundedRectangle(cornerRadius: RZ.Radius.tile, style: .continuous)
        switch stone {
        case .glass: RZPaneShape(radius: RZ.Radius.tile, lift: .raised)
        case .teal, .copper, .peach, .cocoa:
            shape.fill(fill)
                .overlay(Ellipse().fill(LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .frame(height: height * 0.5).padding(.horizontal, 6).frame(maxHeight: .infinity, alignment: .top).clipShape(shape))
                .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1.2))
                .shadow(color: RZ.glassShadow.opacity(1.2), radius: 14, x: 0, y: 8)
        }
    }
    private var fill: AnyShapeStyle {
        switch stone {
        case .teal: AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x2F6878), Color(hex: 0x173A48)], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .copper: AnyShapeStyle(RZ.metal)
        case .peach: AnyShapeStyle(LinearGradient(colors: [Color.vk(Color(hex: 0x6A4434), light: Color(hex: 0xFBE3D2)),
                                                           Color.vk(Color(hex: 0x4A2C21), light: Color(hex: 0xF2C4A8))], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .cocoa: AnyShapeStyle(RZ.cocoa)
        case .glass: AnyShapeStyle(Color.clear)
        }
    }
    private var iconInk: Color {
        switch stone { case .glass, .peach: RZ.copperText; default: RZ.onMetal }
    }
    private var textInk: Color {
        switch stone { case .glass, .peach: RZ.ink; default: RZ.onMetal }
    }
}

/// **The crest** — the reference's centred brand moment: a jewel (a gauge, a coin, the emblem) in the middle, a
/// serif statement under it and a quiet tagline. Opens a page's hero.
public struct RZCrest<Jewel: View>: View {
    var eyebrow: String?
    let title: String
    var tagline: String?
    let jewel: Jewel
    public init(eyebrow: String? = nil, title: String, tagline: String? = nil, @ViewBuilder jewel: () -> Jewel) {
        self.eyebrow = eyebrow; self.title = title; self.tagline = tagline; self.jewel = jewel()
    }
    public var body: some View {
        VStack(spacing: 10) {
            jewel
            if let eyebrow { Text(eyebrow).rzLabel(RZ.copperText, tracking: 2).padding(.top, 4) }
            Text(title).font(RZType.page).foregroundStyle(RZ.ink).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7)
            if let tagline {
                Text(tagline).font(.subheadline).foregroundStyle(RZ.ink2).multilineTextAlignment(.center).lineLimit(4)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// A thin ornamental rule with a small copper diamond in the middle — the reference's hairline under a brand line.
public struct RZOrnament: View {
    public init() {}
    public var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(LinearGradient(colors: [RZ.copper.opacity(0), RZ.copper.opacity(0.5)], startPoint: .leading, endPoint: .trailing)).frame(height: 0.8)
            Rectangle().fill(RZ.metal).frame(width: 7, height: 7).rotationEffect(.degrees(45))
            Rectangle().fill(LinearGradient(colors: [RZ.copper.opacity(0.5), RZ.copper.opacity(0)], startPoint: .leading, endPoint: .trailing)).frame(height: 0.8)
        }
        .frame(maxWidth: 220)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}
