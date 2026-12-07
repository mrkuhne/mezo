import SwiftUI
import BoopCore
import BoopDesign

// The new-block flow's and the yearly plan's shared page shape in the Világos look (S6 step 10e,
// `mezo-r36n9.288.10`): the lit head and the content under it, one scroll.

/// A full page: `UjBlokkHead` (lit panel) first, the content under it on the ground. Put it in the caller's
/// `ScrollView` (the caller owns the scroll position) over `VK.ground`.
struct UjBlokkPage<Content: View>: View {
    let eyebrow: String
    let title: String
    var sentence: String? = nil
    var back = false
    let onClose: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            UjBlokkHead(eyebrow: eyebrow, title: title, sentence: sentence, back: back, onClose: onClose)
            VStack(alignment: .leading, spacing: 22) { content }
                .padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 30)
        }
    }
}

/// A quiet note card: a warm tint for a warning, or a plain light fill.
struct UjBlokkTintCard<Content: View>: View {
    var warn = true
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(warn ? PlanInk.warn.opacity(0.12) : .white.opacity(0.06)))
    }
}

/// A small pill button (a one-tap action inside a card).
struct UjBlokkPillButton: View {
    let title: String
    var warn = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(warn ? PlanInk.warn : VK.ink)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 18).padding(.vertical, 10).frame(minHeight: 44)
                .background { Capsule().fill(warn ? PlanInk.warn.opacity(0.14) : .white.opacity(0.1)) }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
