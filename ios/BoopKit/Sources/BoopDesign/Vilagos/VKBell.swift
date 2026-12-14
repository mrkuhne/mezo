import SwiftUI

/// The bell at the top-right of every tab's head (mezo-r36n9.460): a 44 pt glass circle like the account button, with
/// the number of to-dos waiting on him in a small filled circle. The count is read out as the button's value, the
/// drawn number is hidden from VoiceOver so it is not said twice.
public struct VKBellButton: View {
    let count: Int
    let action: () -> Void
    public init(count: Int, action: @escaping () -> Void) { self.count = count; self.action = action }

    public var body: some View {
        Button(action: action) {
            Image(systemName: "bell").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: .circle)
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        Text(count > 9 ? "9+" : "\(count)")
                            .font(.caption2.weight(.bold)).monospacedDigit().foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Capsule().fill(VK.worse))
                            .offset(x: 3, y: -2)
                            .accessibilityHidden(true)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Értesítések")
        .accessibilityValue(count == 0 ? "nincs teendő" : "\(count) teendő")
    }
}
