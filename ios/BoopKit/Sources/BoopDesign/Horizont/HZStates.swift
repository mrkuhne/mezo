import SwiftUI

// Horizont states: skeleton (loading), empty, error, offline. The skeleton has the shape of what will arrive, so the
// content takes its place without a jump (`HZMotion.reveal`).

/// A shimmering placeholder block. Reduce Motion: a still block.
public struct HZShimmer: View {
    let height: CGFloat
    let radius: CGFloat
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(height: CGFloat = 14, radius: CGFloat = 7) { self.height = height; self.radius = radius }
    public var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(HZ.track)
            .overlay {
                if !reduceMotion {
                    GeometryReader { g in
                        LinearGradient(colors: [.clear, HZ.violet.opacity(0.12), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: g.size.width * 0.6)
                            .offset(x: g.size.width * phase)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                }
            }
            .frame(height: height)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1.4 }
            }
            .accessibilityHidden(true)
    }
}

/// A panel-shaped skeleton: a caps line, a big block, two text lines.
public struct HZSkeletonPanel: View {
    let height: CGFloat
    let surface: HZSurface
    public init(height: CGFloat = 160, surface: HZSurface = .day) { self.height = height; self.surface = surface }
    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HZShimmer(height: 10).frame(width: 110)
            HZShimmer(height: max(24, height - 90), radius: 12)
            HZShimmer(height: 12).frame(maxWidth: .infinity)
            HZShimmer(height: 12).frame(width: 180)
        }
        .frame(height: height, alignment: .top)
        .hzPanel(surface)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Betöltés")
    }
}

/// An empty state: a small painted vignette (or the orbit), one plain sentence, one way forward.
public struct HZEmptyState: View {
    let title: String
    let line: String?
    let vignette: String?
    let action: (title: String, run: () -> Void)?
    public init(_ title: String, line: String? = nil, vignette: String? = nil, action: (title: String, run: () -> Void)? = nil) {
        self.title = title; self.line = line; self.vignette = vignette; self.action = action
    }
    public var body: some View {
        VStack(spacing: HZSpace.m) {
            Group {
                if let vignette, HZAssets.has(vignette) {
                    Image(vignette).resizable().scaledToFill().frame(width: 92, height: 92)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(HZ.arc(.topLeading, .bottomTrailing), lineWidth: 1.5))
                } else {
                    HZOrbits(bodies: [.init(id: "a", orbit: 1, position: 0.15, color: HZ.violet),
                                      .init(id: "b", orbit: 2, position: 0.6, color: HZ.amber)], rings: 3)
                        .frame(width: 120, height: 60)
                        .environment(\.colorScheme, .dark)
                }
            }
            .accessibilityHidden(true)
            Text(title).font(HZFont.title3).foregroundStyle(HZ.ink).multilineTextAlignment(.center)
            if let line { Text(line).font(HZFont.subhead).foregroundStyle(HZ.ink2).multilineTextAlignment(.center) }
            if let action { HZGhostButton(action.title, action: action.run) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, HZSpace.xl)
        .accessibilityElement(children: .combine)
    }
}

/// An error in place: what happened in one line, and the retry.
public struct HZErrorPanel: View {
    let title: String
    let line: String?
    let retry: (() -> Void)?
    public init(_ title: String, line: String? = nil, retry: (() -> Void)? = nil) {
        self.title = title; self.line = line; self.retry = retry
    }
    public var body: some View {
        HStack(alignment: .top, spacing: HZSpace.m) {
            Circle().fill(HZ.coral.opacity(0.18)).frame(width: 36, height: 36)
                .overlay(Image(systemName: "exclamationmark").font(.subheadline.weight(.bold)).foregroundStyle(HZ.coralText))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.ink)
                if let line { Text(line).font(.caption).foregroundStyle(HZ.ink2) }
                if let retry {
                    Button(action: retry) {
                        Text("Újra").font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.violetText)
                            .frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(HZPressStyle())
                }
            }
            Spacer(minLength: 0)
        }
        .hzPanel(.day)
        .accessibilityElement(children: .contain)
    }
}

/// „Offline · 2 órája frissült” — a quiet chip, never a blocking banner: cached content stays usable.
public struct HZOfflineChip: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        HStack(spacing: 6) {
            Circle().fill(HZ.amber).frame(width: 6, height: 6)
            Text(text).font(.caption.weight(.semibold)).foregroundStyle(HZ.ink2)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(HZ.panel)).overlay(Capsule().strokeBorder(HZ.hairline))
        .accessibilityElement(children: .combine)
    }
}

/// „Előnézet” — the mark on every mocked Intelligence component (never on real data).
public struct HZPreviewTag: View {
    public init() {}
    public var body: some View {
        Text("ELŐNÉZET · MINTAADAT").font(.system(size: 9, weight: .heavy)).tracking(1.2)
            .foregroundStyle(HZ.amberText)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Capsule().strokeBorder(HZ.amber.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
            .accessibilityLabel("Előnézet, mintaadat")
    }
}
