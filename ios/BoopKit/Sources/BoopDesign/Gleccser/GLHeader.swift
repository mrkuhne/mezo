import SwiftUI

// The one header and the one page frame of the five main pages. Open: the ATLAS wordmark, the page's controls,
// the page's name and day, the porcelain object. Scrolled: it folds into a small glass bar that still says
// ATLAS · page · day. Same type, margins and sizes on every page; only the controls and the object differ.

public struct GLHeader<Controls: View>: View {
    let page: String
    let dateLine: String
    var tint: GLTint
    var object: GLObjectKind
    /// Shown under the date on a past (or future) day: one tap back to today.
    var backToToday: (() -> Void)?
    @ViewBuilder var controls: Controls
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(page: String, dateLine: String, tint: GLTint, object: GLObjectKind, backToToday: (() -> Void)? = nil,
                @ViewBuilder controls: () -> Controls) {
        self.page = page; self.dateLine = dateLine; self.tint = tint; self.object = object
        self.backToToday = backToToday; self.controls = controls()
    }

    private var objectSize: CGFloat { typeSize.isAccessibilitySize ? 84 : 124 }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                GLWordmark()
                Spacer(minLength: 8)
                GlassEffectContainer(spacing: 10) {
                    HStack(spacing: 10) { controls }
                }
            }
            .frame(minHeight: 44)
            ZStack(alignment: .topTrailing) {
                GLObject(object, tint: tint, size: objectSize)
                    .offset(x: 10, y: -4)
                VStack(alignment: .leading, spacing: 2) {
                    Text(page).font(GLType.page).foregroundStyle(GL.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                    Text(dateLine).font(GLType.callout).foregroundStyle(GL.ink2)
                        .contentTransition(.opacity)
                        .fixedSize(horizontal: false, vertical: true)
                    if let backToToday {
                        Button(action: backToToday) {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.uturn.backward").font(.caption.weight(.bold))
                                Text("Vissza a mai napra").font(GLType.caption)
                            }
                            .foregroundStyle(GL.azure)
                            .frame(minHeight: 44, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .buttonStyle(GLPressStyle())
                        .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: objectSize - 22, alignment: .leading)
                .padding(.trailing, objectSize - 8)
            }
            .padding(.top, 6)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// The frame of a main page: the atmosphere, one scroll, the folded header bar, room for the tab bar.
public struct GLScaffold<Content: View>: View {
    let page: String
    /// The day, short („dec. 13.”), for the folded bar.
    let shortDate: String
    var tint: GLTint
    var onCalendar: (() -> Void)?
    var onRefresh: (@Sendable () async -> Void)?
    @ViewBuilder var content: Content
    @State private var folded = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(page: String, shortDate: String, tint: GLTint, onCalendar: (() -> Void)? = nil,
                onRefresh: (@Sendable () async -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.page = page; self.shortDate = shortDate; self.tint = tint; self.onCalendar = onCalendar
        self.onRefresh = onRefresh; self.content = content()
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: GL.s6) {
                    Color.clear.frame(height: 0).id("gl-top")
                    content
                }
                .padding(.horizontal, GL.margin)
                .padding(.top, 2)
                .padding(.bottom, GL.barRoom)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top > 92
            } action: { _, now in
                withAnimation(GLMotion.pick(GLMotion.component, reduce: reduce)) { folded = now }
            }
            .glRefreshable(onRefresh)
            .background { GLAtmosphere(tint: tint) }
            .overlay(alignment: .top) {
                foldedBar { withAnimation(GLMotion.pick(GLMotion.navigation, reduce: reduce)) { proxy.scrollTo("gl-top", anchor: .top) } }
            }
            #if DEBUG
            .task {
                // `-glScroll <section id>`: opens the page scrolled to that section (simulator review)
                guard let id = UserDefaults.standard.string(forKey: "glScroll") else { return }
                try? await Task.sleep(for: .milliseconds(700))
                proxy.scrollTo(id, anchor: .top)
            }
            #endif
        }
    }

    private func foldedBar(top: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Button(action: top) {
                HStack(spacing: 10) {
                    GLWordmark(compact: true)
                    Capsule().fill(GL.hairline).frame(width: 1.5, height: 15)
                    Text(page).font(GLType.display(15.5, .semibold, relativeTo: .subheadline)).foregroundStyle(GL.ink)
                    Text(shortDate).font(GLType.caption).foregroundStyle(GL.ink2).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Atlas, \(page), \(shortDate)")
            .accessibilityHint("A lap tetejére visz")
            if let onCalendar {
                Button(action: onCalendar) {
                    Image(systemName: "calendar").font(.system(size: 16, weight: .medium)).foregroundStyle(GL.ink)
                        .frame(width: 44, height: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Naptár")
            }
        }
        .padding(.leading, 16).padding(.trailing, onCalendar == nil ? 16 : 4)
        .frame(height: 46)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, GL.margin)
        .padding(.top, 2)
        .opacity(folded ? 1 : 0)
        .offset(y: folded || reduce ? 0 : -10)
        .allowsHitTesting(folded)
        .accessibilityHidden(!folded)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

private extension View {
    @ViewBuilder func glRefreshable(_ action: (@Sendable () async -> Void)?) -> some View {
        if let action { refreshable { await action() } } else { self }
    }
}
