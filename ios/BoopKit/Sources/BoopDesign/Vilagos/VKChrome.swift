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

/// The bottom: the „Kérdezd Boopot" bar, the glass tab bar and the separate „+" — Liquid Glass, filled glyphs, a
/// selected-tab pill, a soft green → amber glow under them, the page fading out beneath.
public struct VKBottomChrome: View {
    @Binding var tab: VKTab
    let onAsk: () -> Void
    let onPlus: () -> Void
    public init(tab: Binding<VKTab>, onAsk: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self._tab = tab; self.onAsk = onAsk; self.onPlus = onPlus
    }
    public var body: some View {
        VStack(spacing: 10) {
            Button(action: onAsk) {
                HStack(spacing: 10) {
                    VKBoopDot(size: 26)
                    Text("Kérdezd Boopot").font(.body).foregroundStyle(VK.ink2)
                    Spacer()
                    Image(systemName: "mic").font(.body.weight(.medium)).foregroundStyle(VK.ink3)
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .contentShape(.capsule)
                .glassEffect(.regular, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Kérdezd Boopot")
            .accessibilityHint("Megnyitja a beszélgetést Booppal")
            .accessibilityAddTraits(.isButton)

            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    ForEach(VKTab.allCases) { item in
                        Button { tab = item } label: {
                            VStack(spacing: 3) {
                                Image(systemName: item.symbol).font(.system(size: 19, weight: .semibold))
                                Text(item.title).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .foregroundStyle(item == tab ? VK.ink : VK.ink2)
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .background(item == tab ? Color.white.opacity(0.14) : .clear, in: .capsule)
                            .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.title)
                        .accessibilityAddTraits(item == tab ? [.isSelected, .isButton] : .isButton)
                    }
                }
                .padding(5)
                .glassEffect(.regular, in: .capsule)

                Button(action: onPlus) {
                    Image(systemName: "plus").font(.system(size: 22, weight: .medium)).foregroundStyle(VK.ink)
                        .frame(width: 60, height: 60)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Rögzítés")
                .accessibilityHint("Étel, víz, edzés, súly és a többi gyors rögzítés")
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 2).padding(.top, 8)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .background {
            LinearGradient(colors: [VK.ground.opacity(0), VK.ground.opacity(0.9), VK.ground.opacity(0.97)],
                           startPoint: .top, endPoint: .init(x: 0.5, y: 0.45))
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
        .background(alignment: .bottom) {
            Ellipse().fill(LinearGradient(colors: [VK.regen2.opacity(0.22), VK.terheles2.opacity(0.18)],
                                          startPoint: .leading, endPoint: .trailing))
                .frame(height: 90).blur(radius: 40).offset(y: 50)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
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
