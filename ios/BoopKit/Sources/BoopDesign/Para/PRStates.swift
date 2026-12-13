import SwiftUI

// Loading, empty and error — each has one shape in the whole look.

/// A breathing bar of mist for a value that is still on its way.
public struct PRSkeleton: View {
    var width: CGFloat?
    var height: CGFloat
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.prOnPorcelain) private var porcelain
    public init(width: CGFloat? = nil, height: CGFloat = 14) { self.width = width; self.height = height }
    public var body: some View {
        Capsule().fill((porcelain ? PR.onPorcelain : Color.white).opacity(on ? 0.26 : 0.12))
            .frame(width: width, height: height).frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .onAppear { guard !reduce else { return }; withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { on = true } }
            .accessibilityHidden(true)
    }
}

/// A tile that is loading: title line and two bars.
public struct PRSkeletonTile: View {
    var lines: Int
    public init(lines: Int = 2) { self.lines = lines }
    public var body: some View {
        PRTile(.glass) {
            VStack(alignment: .leading, spacing: 12) {
                PRSkeleton(width: 120, height: 14)
                ForEach(0..<lines, id: \.self) { i in PRSkeleton(width: i == lines - 1 ? 180 : nil, height: 12) }
            }
        }
        .accessibilityLabel("Töltődik")
    }
}

/// Nothing here yet: one calm line, one way forward.
public struct PREmpty: View {
    let title: String
    var text: String?
    var action: String?
    var onAction: (() -> Void)?
    public init(_ title: String, text: String? = nil, action: String? = nil, onAction: (() -> Void)? = nil) {
        self.title = title; self.text = text; self.action = action; self.onAction = onAction
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.prHeadline).prInk(1)
            if let text { Text(text).font(.prBody).prInk(2).fixedSize(horizontal: false, vertical: true) }
            if let action, let onAction { PRPill(action, kind: .secondary, action: onAction).padding(.top, 4) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Something did not arrive: say so plainly and offer the retry.
public struct PRProblem: View {
    let text: String
    var retry: (() -> Void)?
    public init(_ text: String, retry: (() -> Void)? = nil) { self.text = text; self.retry = retry }
    public var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "cloud.slash").font(.system(size: 18, weight: .regular)).foregroundStyle(PR.warn).accessibilityHidden(true)
            Text(text).font(.prBody).prInk(1).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let retry { PRChip("Újra", icon: "arrow.clockwise", action: retry) }
        }
    }
}

/// A row inside a tile: label left, value right, optional chevron.
public struct PRRow<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var icon: String?
    var chevron: Bool
    @ViewBuilder var trailing: Trailing
    public init(_ title: String, subtitle: String? = nil, icon: String? = nil, chevron: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.title = title; self.subtitle = subtitle; self.icon = icon; self.chevron = chevron; self.trailing = trailing()
    }
    public var body: some View {
        HStack(spacing: 12) {
            if let icon {
                Image(systemName: icon).font(.system(size: 16, weight: .regular)).prInk(2).frame(width: 26).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.prBody).prInk(1)
                if let subtitle { Text(subtitle).font(.prLabel).prInk(3).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            trailing
            if chevron { Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).prInk(3).accessibilityHidden(true) }
        }
        .frame(minHeight: PR.touch)
        .contentShape(Rectangle())
    }
}

public extension PRRow where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil, icon: String? = nil, chevron: Bool = false) {
        self.init(title, subtitle: subtitle, icon: icon, chevron: chevron) { EmptyView() }
    }
}

/// A hairline between rows.
public struct PRDivider: View {
    @Environment(\.prOnPorcelain) private var porcelain
    public init() {}
    public var body: some View { Rectangle().fill(porcelain ? PR.porcelainLine : PR.faint).frame(height: 1) }
}

/// A section that opens in place: the title row is the handle, the body slides out under it.
public struct PRFold<Content: View>: View {
    let title: String
    var note: String?
    @Binding var open: Bool
    @ViewBuilder var content: Content
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(_ title: String, note: String? = nil, open: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title; self.note = note; self._open = open; self.content = content()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(reduce ? PRMotion.still : PRMotion.component) { open.toggle() } } label: {
                HStack {
                    Text(title).font(.prHeadline).prInk(1)
                    Spacer(minLength: 8)
                    if let note { Text(note).font(.prLabel).prInk(3) }
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold)).prInk(2)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .frame(minHeight: PR.touch).contentShape(Rectangle())
            }
            .buttonStyle(PRPressStyle(scale: 0.99))
            .accessibilityHint(open ? "Összecsukás" : "Kinyitás")
            if open {
                content.padding(.top, 8).transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipped()
    }
}

/// Lets a column of tiles arrive one after another, once.
public struct PRArrive: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    public func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduce ? 0 : 14)
            .onAppear {
                guard !shown else { return }
                withAnimation(reduce ? PRMotion.still : PRMotion.navigation.delay(PRMotion.stagger(index))) { shown = true }
            }
    }
}

public extension View {
    func prArrive(_ index: Int) -> some View { modifier(PRArrive(index: index)) }
}
