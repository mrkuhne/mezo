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

/// The head of every card (owner, 2026-12-30, after the Oura cards: „kisebb ikonok, a címszóval egy sorban, a címszó
/// alatt pedig színnel jelölve van a rövid kis status jelző"): a small icon on a faint disc, the name, under it the
/// short state in the card's colour. The state is the only coloured text of the card.
struct PMaHead: View {
    enum End { case chevron, done, none }
    let icon: String
    let fallback: String
    let line: String
    let hue: PCHue
    let name: String
    var status: String? = nil
    var end: End = .chevron
    @Environment(\.dynamicTypeSize) private var typeSize

    private var seat: some View {
        Group {
            if UserDefaults.standard.string(forKey: "pMaIkon") == "vonal" {   // spike: the thin-line variant
                Image(systemName: line).font(.system(size: 17, weight: .regular)).foregroundStyle(PC.ink2)
            } else {
                PCObject(icon, fallback: fallback, hue: hue, size: 26, plinth: false)
            }
        }
        .frame(width: 42, height: 42).background(Circle().fill(.white.opacity(0.08)))
        .accessibilityHidden(true)
    }
    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(PMaTiszta.says).foregroundStyle(PC.ink)
            if let status { Text(status).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(hue.text) }
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private var mark: some View {
        switch end {
        case .chevron: PMaChevron()
        case .done: Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(PC.better)
        case .none: EmptyView()
        }
    }

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                HStack { seat; Spacer(minLength: 8); mark }
                words
            }
        } else {
            HStack(spacing: 12) { seat; words; mark }
        }
    }
}
