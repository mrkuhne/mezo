import SwiftUI

// ATLAS · Fényasztal: the three states every panel can be in besides „here it is" — loading (a scan line running
// over bones), empty (what belongs here and how to start), failed (what happened and „Újra").

private struct FAShimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var run = false
    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, FA.lightHi.opacity(0.35), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: max(geo.size.width * 0.45, 30))
                            .offset(x: run ? geo.size.width : -geo.size.width * 0.5)
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipped()
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.25).repeatForever(autoreverses: false)) { run = true }
            }
    }
}

public extension View {
    /// The scan line of a loading bone.
    func faShimmer() -> some View { modifier(FAShimmer()) }

    /// A panel arriving on first load: a short rise and fade, staggered by its place; nothing under Reduce Motion.
    func faArrive(_ index: Int, shown: Bool) -> some View { modifier(FAArrive(index: index, shown: shown)) }
}

private struct FAArrive: ViewModifier {
    let index: Int
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 12)
            .animation(reduceMotion ? nil : FAMotion.stagger(index), value: shown)
    }
}

/// A loading bone.
public struct FABone: View {
    var width: CGFloat?
    var height: CGFloat
    public init(_ width: CGFloat? = nil, height: CGFloat = 12) { self.width = width; self.height = height }
    public var body: some View {
        RoundedRectangle(cornerRadius: min(height / 2, 4), style: .continuous).fill(FA.track)
            .frame(width: width, height: height).frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .faShimmer()
            .accessibilityHidden(true)
    }
}

/// A panel still loading: its head and a few bones.
public struct FASkeletonPanel: View {
    var title: String?
    var icon: String?
    var lines: Int
    public init(_ title: String? = nil, icon: String? = nil, lines: Int = 3) {
        self.title = title; self.icon = icon; self.lines = lines
    }
    public var body: some View {
        FAPanel(title, icon: icon) {
            VStack(alignment: .leading, spacing: 9) {
                FABone(96, height: 26)
                ForEach(0..<max(lines - 1, 0), id: \.self) { i in FABone(i == lines - 2 ? 120 : nil) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title ?? "Tartalom"), töltöm")
    }
}

/// An empty panel: the glyph in its rings, what belongs here, and the way to start.
public struct FAEmpty: View {
    let icon: String
    let title: String
    let sentence: String
    var action: String?
    var onAction: (() -> Void)?
    public init(icon: String, title: String, sentence: String, action: String? = nil, onAction: (() -> Void)? = nil) {
        self.icon = icon; self.title = title; self.sentence = sentence; self.action = action; self.onAction = onAction
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            FAHalo(icon: icon, tone: .nodata).frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(FAFont.headline).foregroundStyle(FA.ink).accessibilityAddTraits(.isHeader)
                Text(sentence).font(FAFont.body).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                if let action, let onAction {
                    Button(action, action: onAction).buttonStyle(.faSecondary).padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A calm failure line: what happened, and „Újra".
public struct FAErrorRow: View {
    let text: String
    var icon: String
    var retry: String?
    var onRetry: (() -> Void)?
    public init(_ text: String, icon: String = "wifi.exclamationmark", retry: String? = "Újra", onRetry: (() -> Void)? = nil) {
        self.text = text; self.icon = icon; self.retry = retry; self.onRetry = onRetry
    }
    public var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 15, weight: .light)).foregroundStyle(FA.warm).accessibilityHidden(true)
            Text(text).font(FAFont.body).foregroundStyle(FA.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            if let retry, let onRetry { Button(retry, action: onRetry).buttonStyle(.fa(.ghost, tone: .warm)) }
        }
        .padding(.horizontal, 12).padding(.vertical, 4)
        .frame(minHeight: 44)
        .background {
            let shape = RoundedRectangle(cornerRadius: FA.rCell, style: .continuous)
            shape.fill(FA.warm.opacity(0.08)).overlay { shape.strokeBorder(FA.warm.opacity(0.5), lineWidth: 1) }
        }
    }
}
