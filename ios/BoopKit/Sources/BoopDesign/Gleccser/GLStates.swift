import SwiftUI

// Loading, empty and problem states in the ice look. Loading is a set of frost bones with a slow glint (no glint
// with Reduce Motion); empty and problem are a bead, a calm sentence and at most one pill.

/// One bone of a skeleton.
public struct GLBone: View {
    var width: CGFloat?
    var height: CGFloat
    var radius: CGFloat
    public init(width: CGFloat? = nil, height: CGFloat = 14, radius: CGFloat = 7) {
        self.width = width; self.height = height; self.radius = radius
    }
    public var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(GL.track)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .accessibilityHidden(true)
    }
}

public extension View {
    /// A slow glint passing over a skeleton.
    func glGlint() -> some View { modifier(GLGlint()) }
}

private struct GLGlint: ViewModifier {
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduce {
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, Color.white.opacity(0.28), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: geo.size.width * 0.5)
                            .offset(x: phase * geo.size.width * 1.2)
                            .blendMode(.plusLighter)
                    }
                    .mask(content)
                    .allowsHitTesting(false)
                }
            }
            .onAppear {
                guard !reduce else { return }
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) { phase = 1 }
            }
    }
}

/// A main page's first load: a lens-shaped bone, a few lines, two panes. VoiceOver reads the one label.
public struct GLSkeletonPage: View {
    let label: String
    public init(label: String) { self.label = label }
    public var body: some View {
        VStack(alignment: .leading, spacing: GL.s5) {
            VStack(alignment: .leading, spacing: 10) {
                GLBone(width: 240, height: 22, radius: 11)
                GLBone(width: 170, height: 22, radius: 11)
            }
            HStack(spacing: 14) {
                ForEach(0..<3, id: \.self) { _ in Circle().fill(GL.track).frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit) }
            }
            ForEach(0..<2, id: \.self) { _ in
                GLPane {
                    VStack(alignment: .leading, spacing: 12) {
                        GLBone(width: 110, height: 11)
                        GLBone(height: 16)
                        GLBone(width: 200, height: 16)
                    }
                }
            }
        }
        .glGlint()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// Nothing here yet: a bead, a title, a sentence, and at most one way forward.
public struct GLEmpty: View {
    let symbol: String
    let title: String
    var text: String?
    var action: String?
    var onAction: (() -> Void)?
    public init(symbol: String, title: String, text: String? = nil, action: String? = nil, onAction: (() -> Void)? = nil) {
        self.symbol = symbol; self.title = title; self.text = text; self.action = action; self.onAction = onAction
    }
    public var body: some View {
        GLPane(level: .low) {
            VStack(alignment: .leading, spacing: 12) {
                GLBead(symbol, tint: GL.ink3)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(GLType.title).foregroundStyle(GL.ink)
                    if let text { Text(text).font(GLType.callout).foregroundStyle(GL.ink2).fixedSize(horizontal: false, vertical: true) }
                }
                if let action, let onAction { GLButton(action, style: .frost, action: onAction) }
            }
        }
    }
}

/// Something did not arrive (no net, the server failing): what happened, in calm words, and „Újra”.
public struct GLProblem: View {
    let text: String
    var symbol: String
    var retry: (() -> Void)?
    public init(_ text: String, symbol: String = "wifi.slash", retry: (() -> Void)? = nil) {
        self.text = text; self.symbol = symbol; self.retry = retry
    }
    public var body: some View {
        GLPane {
            HStack(alignment: .center, spacing: 12) {
                GLBead(symbol, tint: GL.amberText)
                Text(text).font(GLType.callout).foregroundStyle(GL.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                if let retry { GLButton("Újra", style: .frost, action: retry) }
            }
        }
    }
}

/// A quiet line that data is older than it should be („5 órája frissült”).
public struct GLStaleLine: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "clock.arrow.circlepath").font(.caption.weight(.semibold)).accessibilityHidden(true)
            Text(text).font(GLType.caption)
        }
        .foregroundStyle(GL.ink3)
    }
}
