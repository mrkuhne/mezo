import SwiftUI

/// The four tabs of the new shell (spec §5.1).
public enum VKTab: String, CaseIterable, Sendable, Identifiable {
    case ma, naplo, edzes, test
    public var id: String { rawValue }
    public var title: String {
        switch self { case .ma: "Ma"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    public var symbol: String {
        switch self { case .ma: "sun.max.fill"; case .naplo: "book.closed.fill"; case .edzes: "figure.run"; case .test: "heart.fill" }
    }
}

/// The top buttons of a score page: a glass circle back, and a glass capsule with info.
public struct VKTopButtons: View {
    let onBack: () -> Void
    let onInfo: () -> Void
    public init(onBack: @escaping () -> Void, onInfo: @escaping () -> Void) { self.onBack = onBack; self.onInfo = onInfo }
    public var body: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                    .frame(width: 48, height: 48).glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain).accessibilityLabel("Vissza")
            Spacer()
            Button(action: onInfo) {
                Image(systemName: "info.circle").font(.system(size: 18, weight: .medium)).foregroundStyle(VK.ink)
                    .frame(width: 48, height: 48).glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain).accessibilityLabel("Mit jelent ez a pontszám?")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
