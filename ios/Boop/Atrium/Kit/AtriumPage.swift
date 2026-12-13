import SwiftUI
import BoopDesign

// The skeleton every main page stands on: a transparent hero zone in front of the room's window (the page's glass
// instruments live here), then the floor — the opaque panel that rises over the scene as the page scrolls and carries
// everything else. The page reports its scroll offset to the chrome; nothing else here reacts to scrolling.

struct AtriumPage<Hero: View, Floor: View>: View {
    let room: ATRoom
    /// A real refresh the page has (its store's own load); nil = no pull-to-refresh.
    var onRefresh: (@MainActor () async -> Void)?
    @ViewBuilder let hero: (ATSceneMetrics) -> Hero
    @ViewBuilder let floor: () -> Floor
    @Environment(AtriumChrome.self) private var chrome
    #if DEBUG
    @State private var position = ScrollPosition(edge: .top)
    #endif

    var body: some View {
        let m = chrome.metrics
        ScrollView {
            VStack(spacing: 0) {
                hero(m)
                    .frame(maxWidth: .infinity)
                // round 2: no opaque floor — every block floats on the room's photo as its own crystal tile
                VStack(alignment: .leading, spacing: 22) { floor() }
                    .padding(.top, 22)
                    .padding(.bottom, AT.barRoom + 20)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: ATSceneMetrics.headerRow + (chrome.stripShown(room) ? ATSceneMetrics.weekStrip + 8 : 4))
        }
        .onScrollGeometryChange(for: CGFloat.self) { g in g.contentOffset.y + g.contentInsets.top } action: { _, y in
            chrome.scrolled(room, to: y)
        }
        .atRefreshable(onRefresh)
        .background(Color.clear)
        #if DEBUG
        .scrollPosition($position)
        .onChange(of: chrome.demoScroll.tick) { _, _ in
            guard chrome.demoScroll.room == room else { return }
            withAnimation(.smooth(duration: 1.1)) { position.scrollTo(y: chrome.demoScroll.y) }
        }
        #endif
    }
}

private extension View {
    @ViewBuilder func atRefreshable(_ action: (@MainActor () async -> Void)?) -> some View {
        if let action { refreshable { await action() } } else { self }
    }
}

/// The floor panel.
struct ATFloor<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 30) { content() }
            .padding(.top, 26)
            .padding(.bottom, AT.barRoom + 20)
            .frame(maxWidth: .infinity, minHeight: 560, alignment: .topLeading)
            .background(alignment: .top) {
                UnevenRoundedRectangle(topLeadingRadius: 38, topTrailingRadius: 38, style: .continuous)
                    .fill(AT.floor)
                    .overlay(alignment: .top) {
                        UnevenRoundedRectangle(topLeadingRadius: 38, topTrailingRadius: 38, style: .continuous)
                            .strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
                            .frame(height: 80)
                    }
                    .shadow(color: AT.shade.opacity(0.14), radius: 22, y: -8)
                    .padding(.bottom, -1200)      // the floor goes on under the last row, whatever the overscroll
            }
    }
}

/// A section of the floor: a small label, an optional way further, then open content at the page margin.
struct ATSection<Content: View>: View {
    let title: String
    var note: String?
    var more: String?
    var onMore: (() -> Void)?
    /// False for content that runs edge to edge (a carousel).
    var inset = true
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).atLabel().accessibilityAddTraits(.isHeader)
                    if let note { Text(note).font(.footnote).foregroundStyle(AT.ink3) }
                }
                Spacer(minLength: 8)
                if let more, let onMore {
                    Button(action: onMore) {
                        HStack(spacing: 4) {
                            Text(more).font(.footnote.weight(.medium))
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(AT.sageDeep)
                        .frame(minHeight: 44, alignment: .bottom)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(ATPressStyle())
                    .padding(.vertical, -14)
                }
            }
            .padding(.horizontal, AT.margin)
            if inset { content().padding(.horizontal, AT.margin) } else { content() }
        }
    }
}

/// Items of a group arriving one after another the first time they are seen (never again, never while scrolling).
struct ATArrive: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .onAppear { withAnimation(ATMotion.stagger(index)) { shown = true } }
    }
}

extension View {
    func atArrive(_ index: Int = 0) -> some View { modifier(ATArrive(index: index)) }
}

// MARK: - States

/// A bone of a skeleton: the shape of what is loading, breathing gently.
struct ATBone: View {
    var width: CGFloat? = nil
    var height: CGFloat = 12
    var radius: CGFloat = 6
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(AT.track)
            .frame(width: width, height: height)
            .opacity(on ? 0.55 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { on = true }
            }
            .accessibilityHidden(true)
    }
}

/// A calm empty state: what is not here yet, and the one thing to do about it.
struct ATEmpty: View {
    var glyph: ATGlyph = .spark
    let title: String
    var text: String?
    var button: String?
    var action: (() -> Void)?
    var body: some View {
        VStack(spacing: 10) {
            ATGlyphView(glyph: glyph, size: 28, weight: 1.4, color: AT.sage)
            Text(title).font(.atVoice(.headline)).foregroundStyle(AT.ink).multilineTextAlignment(.center)
            if let text { Text(text).font(.subheadline).foregroundStyle(AT.ink2).multilineTextAlignment(.center) }
            if let button, let action { ATButton(button, kind: .secondary, action: action).padding(.top, 4) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22).padding(.horizontal, 18)
        .background {
            RoundedRectangle(cornerRadius: AT.plateRadius, style: .continuous)
                .strokeBorder(AT.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .accessibilityElement(children: .combine)
    }
}

/// Something could not be reached: said plainly, with a way to try again.
struct ATProblem: View {
    let text: String
    var retry: (() -> Void)?
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "wifi.exclamationmark").font(.system(size: 17, weight: .regular)).foregroundStyle(ATHue.clay.text)
            Text(text).font(.subheadline).foregroundStyle(AT.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let retry { ATButton("Újra", kind: .secondary, compact: true, action: retry) }
        }
        .atPlate(padding: 14)
    }
}
