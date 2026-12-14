import SwiftUI

/// A section that opens in place — the deep-dive layer for a long tail (every quality factor, every trend, the
/// manual rows). The head is a serif section title with a turning chevron; the body fades and slides in under it.
/// One fold per tail: never a fold inside a fold.
public struct TSFold<Content: View>: View {
    private let title: String
    private let note: String?
    @Binding private var open: Bool
    private let content: Content
    @Environment(\.accessibilityReduceMotion) private var still

    public init(_ title: String, note: String? = nil, open: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title; self.note = note; self._open = open; self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            Button {
                withAnimation(still ? nil : TSMotion.component) { open.toggle() }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title).font(TSType.section).foregroundStyle(TS.ink)
                        .multilineTextAlignment(.leading)
                    if let note {
                        Text(note).font(TSType.small).foregroundStyle(TS.ink3).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    // round 5: no arrows — a quiet plus / minus says open or closed (the same cue on every page)
                    Image(systemName: open ? "minus" : "plus").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3).accessibilityHidden(true)
                }
                .frame(minHeight: TS.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle(tick: false))
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(open ? "nyitva" : "csukva")
            .accessibilityHint(open ? "Becsukja a részt" : "Kinyitja a részt")

            if open {
                content
                    .transition(still ? .opacity : .opacity.combined(with: .offset(y: -8)))
            }
        }
    }
}
