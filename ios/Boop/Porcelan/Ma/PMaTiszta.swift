import SwiftUI
import BoopCore
import BoopDesign

// Ma's shared parts in the line of the movement card (owner, 2026-12-28; carried over to the page: mezo-r36n9.584): one
// coloured line names the card, what it says stands bare in white, one quiet button runs across the foot, nothing sits
// in a box of its own.

enum PMaTiszta {
    static let padding: CGFloat = 20
    /// The one coloured line of a card.
    static let name = PCFont.bodyStrong
    /// What the card says.
    static let says = Font.system(.body, design: .rounded).weight(.medium)
}

/// The faint arrow of a card that opens a page.
struct PMaChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(PC.ink3)
            .accessibilityHidden(true)
    }
}

/// The one quiet button across a card's foot. `value` stands at its end (a clock time).
struct PMaQuietButton: View {
    let title: String
    var value: String? = nil
    var symbol: String? = nil
    var chevron = false
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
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
                if chevron { PMaChevron() }
            }
            .padding(.horizontal, 20).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 50)
            .background(RoundedRectangle(cornerRadius: 25, style: .continuous).fill(.white.opacity(0.10)))
            .contentShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
        }
        .buttonStyle(PCPress())
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }
}

// MARK: - Where a card's clay icon sits (spike: `-pMaIkon sarok | kicsi`)

enum PMaIkon {
    case bent, sarok, kicsi
    static var place: PMaIkon {
        switch UserDefaults.standard.string(forKey: "pMaIkon") {
        case "sarok": .sarok
        case "kicsi": .kicsi
        default: .bent
        }
    }
}

/// The coloured name of a card, with its icon beside it in the small variant.
struct PMaName: View {
    let name: String
    let color: Color
    let icon: String
    let fallback: String
    let hue: PCHue
    var body: some View {
        HStack(spacing: 8) {
            if PMaIkon.place == .kicsi { PCObject(icon, fallback: fallback, hue: hue, size: 26, plinth: false) }
            Text(name).font(PMaTiszta.name).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The arrow of a card whose clay icon may sit on its corner: the icon says it is a door there, so the arrow goes.
struct PMaDoorChevron: View {
    var body: some View { if PMaIkon.place != .sarok { PMaChevron() } }
}

extension View {
    /// The icon on the card's top right corner, half above it.
    @ViewBuilder func pmaCorner(_ icon: String, fallback: String, hue: PCHue) -> some View {
        if PMaIkon.place == .sarok {
            overlay(alignment: .topTrailing) {
                PCObject(icon, fallback: fallback, hue: hue, size: 56, plinth: false)
                    .offset(x: 2, y: -28).allowsHitTesting(false).accessibilityHidden(true)
            }
        } else { self }
    }
}
