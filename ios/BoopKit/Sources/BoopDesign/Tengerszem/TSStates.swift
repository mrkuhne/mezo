import SwiftUI

// Loading, empty, error, success — one family, so every page waits, fails and celebrates the same way.

/// A bone of the fog skeleton.
public struct TSBone: View {
    private let width: CGFloat?
    private let height: CGFloat
    private let radius: CGFloat?
    public init(_ width: CGFloat? = nil, height: CGFloat = 14, radius: CGFloat? = nil) {
        self.width = width; self.height = height; self.radius = radius
    }
    public var body: some View {
        RoundedRectangle(cornerRadius: radius ?? min(height / 2, 14), style: .continuous)
            .fill(TS.track)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}

/// The loading look of a section: bones under drifting fog. It says what is loading to VoiceOver, and the real
/// content dissolves in over it (`.transition(.opacity)` + `TSMotion.fog` at the call site).
public struct TSSkeleton<Bones: View>: View {
    private let label: String
    private let bones: Bones
    public init(_ label: String, @ViewBuilder bones: () -> Bones) { self.label = label; self.bones = bones() }
    public var body: some View {
        bones
            .tsFog()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) betöltése")
    }
}

extension View {
    /// Slow fog drifting across a placeholder. Stands still under Reduce Motion.
    public func tsFog() -> some View { modifier(TSFogShimmer()) }

    /// The success ripple: rings spread like a stone dropped in still water. Fires each time `trigger` changes.
    public func tsRipple<T: Equatable>(trigger: T, tint: Color = TS.sage) -> some View {
        modifier(TSRippleModifier(trigger: trigger, tint: tint))
    }
}

private struct TSFogShimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        if still {
            content
        } else {
            content.overlay {
                TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.6) / 2.6
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, (scheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.55)), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: geo.size.width * 0.7)
                            .offset(x: geo.size.width * (CGFloat(t) * 1.9 - 0.8))
                    }
                }
                .mask { content }
                .allowsHitTesting(false)
            }
        }
    }
}

private struct TSRippleModifier<T: Equatable>: ViewModifier {
    let trigger: T
    let tint: Color
    @State private var run = 0
    @State private var spread = false
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content
            .overlay {
                if run > 0, !still {
                    ZStack {
                        ForEach(0..<3, id: \.self) { i in
                            Circle().strokeBorder(tint.opacity(spread ? 0 : 0.55), lineWidth: 1.5)
                                .scaleEffect(spread ? 1.9 + CGFloat(i) * 0.5 : 0.6)
                                .animation(.easeOut(duration: 0.9).delay(Double(i) * 0.12), value: spread)
                        }
                    }
                    .id(run)
                    .allowsHitTesting(false)
                }
            }
            .sensoryFeedback(.success, trigger: run)
            .onChange(of: trigger) { _, _ in
                spread = false
                run += 1
                DispatchQueue.main.async { spread = true }
            }
    }
}

/// An empty section: a quiet line drawing of still water, what is missing, and the one thing to do about it.
public struct TSEmpty: View {
    private let title: String
    private let line: String?
    private let actionTitle: String?
    private let action: (() -> Void)?
    public init(_ title: String, line: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title; self.line = line; self.actionTitle = actionTitle; self.action = action
    }
    public var body: some View {
        VStack(spacing: 12) {
            TSStillWater().frame(width: 96, height: 40)
            Text(title).font(TSType.section).foregroundStyle(TS.ink).multilineTextAlignment(.center)
            if let line {
                Text(line).font(TSType.label).foregroundStyle(TS.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                TSButton(actionTitle, kind: .secondary, wide: false, action: action).padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22).padding(.horizontal, 18)
    }
}

/// A problem, said calmly: what did not work, and Újra. Never red, never a dead end.
public struct TSProblem: View {
    private let title: String
    private let line: String?
    private let retryTitle: String
    private let retry: (() -> Void)?
    public init(_ title: String, line: String? = nil, retryTitle: String = "Újra", retry: (() -> Void)? = nil) {
        self.title = title; self.line = line; self.retryTitle = retryTitle; self.retry = retry
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "cloud.fog").font(.title3.weight(.regular)).foregroundStyle(TS.blushText)
                .frame(width: 38, height: 38)
                .background { TSPebble(seed: 2).fill(TS.blush.opacity(0.22)) }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                if let line { Text(line).font(TSType.small).foregroundStyle(TS.ink2).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            if let retry {
                Button(action: retry) {
                    Text(retryTitle).font(TSType.labelStrong).foregroundStyle(TS.sageText)
                        .padding(.horizontal, 14).frame(minHeight: 36)
                        .background { Capsule().strokeBorder(TS.sageText.opacity(0.5), lineWidth: 1.2) }
                        .frame(minHeight: TS.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TSPressStyle())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsShore(radius: 20)
    }
}

/// Three ripples on still water: the empty state's drawing.
struct TSStillWater: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            for (i, f) in [1.0, 0.66, 0.36].enumerated() {
                let rect = CGRect(x: w * (1 - f) / 2, y: h * (1 - f) / 2, width: w * f, height: h * f)
                ctx.stroke(Path(ellipseIn: rect), with: .color(TS.sageText.opacity(0.25 + 0.22 * Double(i))), lineWidth: 1.3)
            }
        }
        .accessibilityHidden(true)
    }
}
