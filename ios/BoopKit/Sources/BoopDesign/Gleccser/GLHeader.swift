import SwiftUI

// The one header and the one page frame of the five main pages (owner, 2026-12-13: „A header legyen nagyon rövid,
// egy sor kb.: app név, naptár ikon és beállítások, és egyből jöjjön alatta a tartalom vagy nap választó”).
// One short row, pinned: the ATLAS wordmark, „Ma” when another day is shown, the calendar, the settings. No page
// title and no date line — the tab bar names the page and the week core shows the day. Content scrolls under the
// row behind the system's soft scroll edge; the row itself never changes.

public struct GLScaffold<Content: View>: View {
    /// The page's name: spoken by VoiceOver with the wordmark, never drawn.
    let page: String
    var tint: GLTint
    var onCalendar: (() -> Void)?
    var onSettings: (() -> Void)?
    /// Shown while another day than today is picked: one tap back to today.
    var backToToday: (() -> Void)?
    var onRefresh: (@Sendable () async -> Void)?
    @ViewBuilder var content: Content
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(page: String, tint: GLTint, onCalendar: (() -> Void)? = nil, onSettings: (() -> Void)? = nil,
                backToToday: (() -> Void)? = nil, onRefresh: (@Sendable () async -> Void)? = nil,
                @ViewBuilder content: () -> Content) {
        self.page = page; self.tint = tint; self.onCalendar = onCalendar; self.onSettings = onSettings
        self.backToToday = backToToday; self.onRefresh = onRefresh; self.content = content()
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: GL.s6) {
                    Color.clear.frame(height: 0).id("gl-top")
                    content
                }
                .padding(.horizontal, GL.margin)
                .padding(.top, 6)
                .padding(.bottom, GL.barRoom)
            }
            .scrollIndicators(.hidden)
            // the system's own edge treatment: a safe-area *bar* (not an inset) takes part in the scroll edge effect, so
            // what scrolls under the row blurs into the page's own sky instead of meeting a painted band
            .scrollEdgeEffectStyle(.soft, for: .top)
            .safeAreaBar(edge: .top, spacing: 0) {
                GLTopBar(page: page, onCalendar: onCalendar, onSettings: onSettings, backToToday: backToToday) {
                    withAnimation(GLMotion.pick(GLMotion.navigation, reduce: reduce)) { proxy.scrollTo("gl-top", anchor: .top) }
                }
            }
            .glRefreshable(onRefresh)
            .background { GLAtmosphere(tint: tint) }
            #if DEBUG
            .task {
                // `-glScroll <section id>`: opens the page scrolled to that section (simulator review)
                guard let id = UserDefaults.standard.string(forKey: "glScroll") else { return }
                try? await Task.sleep(for: .milliseconds(700))
                proxy.scrollTo(id, anchor: .top)
            }
            // the motion demo (`-glDemo YES`, GleccserShell) scrolls the visible page through this note
            .onReceive(NotificationCenter.default.publisher(for: GLDemo.scroll)) { note in
                guard let id = note.object as? String, (note.userInfo?["page"] as? String) == page else { return }
                withAnimation(.smooth(duration: 1.4)) { proxy.scrollTo(id, anchor: .top) }
            }
            #endif
        }
    }
}

#if DEBUG
/// The simulator motion demo's notes (DEBUG only): scroll a page to a section id.
public enum GLDemo {
    public static let scroll = Notification.Name("gl.demo.scroll")
    @MainActor public static func scroll(_ page: String, to id: String) {
        NotificationCenter.default.post(name: scroll, object: id, userInfo: ["page": page])
    }
}
#endif

/// The pinned row: wordmark (tap = to the top) · „Ma” · calendar · settings.
public struct GLTopBar: View {
    let page: String
    var onCalendar: (() -> Void)?
    var onSettings: (() -> Void)?
    var backToToday: (() -> Void)?
    let onTop: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(page: String, onCalendar: (() -> Void)? = nil, onSettings: (() -> Void)? = nil,
                backToToday: (() -> Void)? = nil, onTop: @escaping () -> Void = {}) {
        self.page = page; self.onCalendar = onCalendar; self.onSettings = onSettings
        self.backToToday = backToToday; self.onTop = onTop
    }

    public var body: some View {
        HStack(spacing: 10) {
            Button(action: onTop) {
                GLWordmark().frame(minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Atlas, \(page)")
            .accessibilityHint("A lap tetejére visz")
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    if let backToToday {
                        Button(action: backToToday) {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.uturn.backward").font(.caption.weight(.bold))
                                Text("Ma").font(GLType.caption)
                            }
                            .foregroundStyle(GL.azure)
                            .padding(.horizontal, 14).frame(height: 44)
                            .glassEffect(.regular.interactive(), in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Vissza a mai napra")
                        .transition(reduce ? .opacity : .scale(scale: 0.8).combined(with: .opacity))
                    }
                    if let onCalendar { GLIconButton("calendar", label: "Naptár", action: onCalendar) }
                    if let onSettings { GLIconButton("gearshape", label: "Beállítások és fiók", action: onSettings) }
                }
            }
        }
        .animation(GLMotion.pick(GLMotion.component, reduce: reduce), value: backToToday == nil)
        .frame(height: 52)
        .padding(.horizontal, GL.margin)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The first line of a main page's content: Atlas's sentence about the page, the page's porcelain object beside it.
public struct GLGlance: View {
    let text: String
    var label: String?
    var object: GLObjectKind?
    var tint: GLTint
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ text: String, label: String? = nil, object: GLObjectKind? = nil, tint: GLTint = .ma) {
        self.text = text; self.label = label; self.object = object; self.tint = tint
    }

    public var body: some View {
        HStack(alignment: .center, spacing: GL.s3) {
            VStack(alignment: .leading, spacing: 6) {
                if let label { Text(label).glLabel() }
                Text(text).font(GLType.reading).foregroundStyle(GL.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let object, !typeSize.isAccessibilitySize {
                GLObject(object, tint: tint, size: 96).padding(.trailing, -8)
            }
        }
        .frame(minHeight: object == nil ? nil : 96)
    }
}

private extension View {
    @ViewBuilder func glRefreshable(_ action: (@Sendable () async -> Void)?) -> some View {
        if let action { refreshable { await action() } } else { self }
    }
}
