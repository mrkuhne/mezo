import SwiftUI
import BoopDesign

/// **The scaffold of a main page**: the shared header on top of the scroll, the page's blocks under it, the compact
/// header once the big one has scrolled away, the bottom bar folding with the scroll, the calendar sheet at page
/// level. A page only says its tab, its marks, its own header controls and its content.
///
/// The ground is drawn by the shell (one ground, its warm end cross-fading between tabs), so the page itself is
/// transparent.
struct MTPage<Trailing: View, Content: View>: View {
    let tab: MTTab
    var marks: [String: MTInk] = [:]
    var allowsFuture: Bool = false
    var showsWeek: Bool = true
    /// Pull-to-refresh; nil = the page has nothing to refresh by hand.
    var onRefresh: (@Sendable () async -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    @Environment(MentaChrome.self) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var calendar = false
    @State private var compact = false
    @State private var veiled = false
    @State private var position = ScrollPosition(edge: .top)

    var body: some View {
        scroll
            .scrollIndicators(.hidden)
            .scrollPosition($position)
            .onScrollGeometryChange(for: MentaChrome.Scroll.self) { g in
                MentaChrome.Scroll(y: g.contentOffset.y + g.contentInsets.top,
                                   max: max(0, g.contentSize.height - g.containerSize.height + g.contentInsets.bottom))
            } action: { old, new in
                chrome.scrolled(from: old, to: new)
                let now = new.y > 150
                if now != compact { withAnimation(MTMotion.pick(MTMotion.component, reduce: reduce)) { compact = now } }
                let veil = new.y > 12
                if veil != veiled { withAnimation(MTMotion.pick(MTMotion.micro, reduce: reduce)) { veiled = veil } }
            }
            // once scrolled, the status bar gets a solid veil of the ground (fading out under it) so text never runs
            // under the clock
            .overlay(alignment: .top) {
                if veiled {
                    GeometryReader { g in
                        let top = max(g.safeAreaInsets.top, 20), fade: CGFloat = 30
                        LinearGradient(stops: [.init(color: MT.groundMint, location: 0),
                                               .init(color: MT.groundMint, location: top / (top + fade)),
                                               .init(color: MT.groundMint.opacity(0), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: top + fade)
                            .ignoresSafeArea(edges: .top)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .overlay(alignment: .top) {
                if compact {
                    MTCompactHeader(tab: tab, onCalendar: { calendar = true }) {
                        withAnimation(MTMotion.pick(MTMotion.nav, reduce: reduce)) { position.scrollTo(edge: .top) }
                    }
                    .padding(.top, 4)
                    .transition(reduce ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .sheet(isPresented: $calendar) {
                MTCalendarSheet(marks: marks, allowsFuture: allowsFuture) { calendar = false }
                    .presentationDetents([.height(560)])
                    .presentationCornerRadius(MT.rHero)
                    .presentationDragIndicator(.visible)
                    .vkScheme()
            }
            #if DEBUG
            // Simulator review: `-mtScrollY 900` scrolls the shown page 1.2 s after launch; `-mtCalendar YES` opens the calendar.
            .task {
                let y = UserDefaults.standard.double(forKey: "mtScrollY")
                if UserDefaults.standard.bool(forKey: "mtCalendar") { calendar = true }
                guard y > 0 else { return }
                try? await Task.sleep(for: .milliseconds(1200))
                position.scrollTo(y: y)
            }
            #endif
    }

    @ViewBuilder private var scroll: some View {
        let stack = ScrollView {
            VStack(alignment: .leading, spacing: MT.s5) {
                MTHeader(tab: tab, marks: marks, allowsFuture: allowsFuture, showsWeek: showsWeek,
                         onCalendar: { calendar = true }, trailing: trailing)
                content()
            }
            .padding(.bottom, MT.barRoom)
        }
        if let onRefresh { stack.refreshable { await onRefresh() } } else { stack }
    }
}

extension MTPage where Trailing == EmptyView {
    init(tab: MTTab, marks: [String: MTInk] = [:], allowsFuture: Bool = false, showsWeek: Bool = true,
         onRefresh: (@Sendable () async -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.init(tab: tab, marks: marks, allowsFuture: allowsFuture, showsWeek: showsWeek, onRefresh: onRefresh,
                  trailing: { EmptyView() }, content: content)
    }
}

/// **The scaffold of a pushed (detail) page** in the Menta look: the compact form of the shared header — back,
/// the wordmark, the page's own control — then a large title and the content. Hides the bars and keeps the
/// swipe-back (`vkPage`).
struct MTDetailPage<Trailing: View, Content: View>: View {
    let title: String
    var eyebrow: String? = nil
    var line: String? = nil
    var tone: MTTone = .ma
    let onBack: () -> Void
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MT.s5) {
                VStack(alignment: .leading, spacing: 4) {
                    if let eyebrow { Text(eyebrow.uppercased()).font(MT.over).tracking(1.6).foregroundStyle(MT.leafText) }
                    Text(title).font(MT.hero).foregroundStyle(MT.ink).accessibilityAddTraits(.isHeader)
                        .fixedSize(horizontal: false, vertical: true)
                    if let line { Text(line).font(MT.body).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true) }
                }
                .mtMargin()
                content()
            }
            .padding(.top, 64)
            .padding(.bottom, MT.s10)
        }
        .scrollIndicators(.hidden)
        .overlay(alignment: .top) {
            HStack(spacing: MT.s2) {
                MTRoundButton(symbol: "chevron.left", label: "Vissza") { onBack() }
                Spacer(minLength: 0)
                MTWordmark(compact: true)
                Spacer(minLength: 0)
                trailing().frame(width: 44, height: 44)   // fixed: a greedy trailing (Color.clear) must not stretch the row
            }
            .mtMargin()
            .padding(.top, 4)
        }
        .background { MTGround(tone: tone) }
        .vkPage()
    }
}

extension MTDetailPage where Trailing == Color {
    init(title: String, eyebrow: String? = nil, line: String? = nil, tone: MTTone = .ma, onBack: @escaping () -> Void,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, eyebrow: eyebrow, line: line, tone: tone, onBack: onBack,
                  trailing: { Color.clear }, content: content)
    }
}

/// The frame of a Menta sheet: an eyebrow, a title, the content, and the one pill at the bottom. The sheet's
/// background and corner come from `mtSheet()`.
struct MTSheetFrame<Content: View, Foot: View>: View {
    var eyebrow: String? = nil
    let title: String
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @ViewBuilder var foot: () -> Foot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    if let eyebrow { Text(eyebrow.uppercased()).font(MT.over).tracking(1.6).foregroundStyle(MT.leafText) }
                    Text(title).font(MT.title).foregroundStyle(MT.ink).accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: MT.s2)
                MTRoundButton(symbol: "xmark", label: "Bezárom") { onClose() }
            }
            .padding(.horizontal, MT.s5).padding(.top, MT.s6)
            ScrollView { content().padding(.horizontal, MT.s5).padding(.vertical, MT.s5) }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            foot().padding(.horizontal, MT.s5).padding(.bottom, MT.s3)
        }
        .background { MTGround(tone: .neutral) }
    }
}

extension View {
    /// The Menta sheet: its corner, its handle, the app's chosen look.
    func mtSheet(_ detents: Set<PresentationDetent> = [.large]) -> some View {
        presentationDetents(detents)
            .presentationCornerRadius(MT.rHero)
            .presentationDragIndicator(.visible)
            .vkScheme()
    }
}

// MARK: states

/// A bone of a skeleton: a soft bar that breathes. Shown only for a first load with nothing cached.
struct MTBone: View {
    var width: CGFloat? = nil
    var height: CGFloat = 14
    var radius: CGFloat = 7
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(MT.track)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .opacity(on ? 0.45 : 1)
            .onAppear {
                guard !reduce else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { on = true }
            }
            .accessibilityHidden(true)
    }
}

/// A slab-shaped skeleton: a title bone, lines, and the place of the object.
struct MTSkeletonSlab: View {
    var lines: Int = 2
    var tall: Bool = false
    var body: some View {
        HStack(alignment: .top, spacing: MT.s4) {
            VStack(alignment: .leading, spacing: MT.s3) {
                MTBone(width: 96, height: 10)
                MTBone(width: 150, height: tall ? 34 : 22, radius: 10)
                ForEach(0..<lines, id: \.self) { i in MTBone(width: i == lines - 1 ? 140 : nil) }
            }
            if tall { MTBone(width: 84, height: 84, radius: 24) }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk(radius: tall ? MT.rHero : MT.rCard)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Betöltés")
    }
}

/// An empty state: the object, one plain sentence, and the one thing to do about it.
struct MTEmpty: View {
    let object: String
    let title: String
    var text: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: MT.s3) {
            MTObject(name: object, size: 92)
            Text(title).font(MT.head).foregroundStyle(MT.ink).multilineTextAlignment(.center)
            if let text {
                Text(text).font(MT.body).foregroundStyle(MT.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                MTPill(title: actionTitle, kind: .soft, wide: false, action: action).padding(.top, MT.s1)
            }
        }
        .padding(MT.s6)
        .frame(maxWidth: .infinity)
        .mtMilk()
    }
}

/// An error or an offline note: what happened in one sentence, and the way out. Never a dead end.
struct MTProblem: View {
    enum Kind { case error, offline, notice }
    var kind: Kind = .error
    let text: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    private var ink: MTInk { switch kind { case .error: .berry; case .offline: .sun; case .notice: .sky } }
    private var symbol: String {
        switch kind { case .error: "exclamationmark.triangle"; case .offline: "wifi.slash"; case .notice: "info.circle" }
    }

    var body: some View {
        HStack(alignment: .center, spacing: MT.s3) {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(ink.text)
                .frame(width: 40, height: 40).background(MT.milkStrong, in: .circle)
                .accessibilityHidden(true)
            Text(text).font(MT.body).foregroundStyle(MT.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: MT.s2)
            if let actionTitle, let action {
                Button { MTHaptic.tick(); action() } label: {
                    Text(actionTitle).font(MT.label).foregroundStyle(ink.text)
                        .padding(.horizontal, MT.s3).frame(minHeight: 44)
                        .background(MT.milkStrong, in: .capsule)
                }
                .mtPressable()
            }
        }
        .padding(MT.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtTint(ink)
        .accessibilityElement(children: .combine)
    }
}
