import SwiftUI

// MARK: - The Porcelán step page and its parts (Átépítés 30 · Belépés és indulás, `mezo-r36n9.421.18`)
//
// A guided flow outside the tab shell (sign-in, first run) is a row of full-screen step pages: one idea a page. The
// frame is always the same, so the person learns it once: where they are (the chapter bar), the way back (a round
// button), the question big on the left with at most half a line of why, the one scene on the right, the control in
// the middle, and one primary action at the bottom. A flow wears no area hue (decision #274): white porcelain and
// the action colour only.

/// Where a step stands: which chapter of how many, and how far inside it (0…1).
public struct PCStepMark: Equatable, Sendable {
    public let chapter: Int
    public let chapters: Int
    public let fraction: Double
    /// The chapter's name, read out by VoiceOver („Rólad").
    public let name: String
    public init(chapter: Int, of chapters: Int, fraction: Double, name: String) {
        self.chapter = chapter; self.chapters = chapters; self.fraction = fraction; self.name = name
    }
}

/// **The chapter bar**: one groove per chapter; finished ones are full, the current one fills page by page.
public struct PCStepProgress: View {
    let mark: PCStepMark
    @Environment(\.pcSkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(_ mark: PCStepMark) { self.mark = mark }
    public var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(mark.chapters, 1), id: \.self) { i in
                let f: Double = i < mark.chapter ? 1 : i == mark.chapter ? min(max(mark.fraction, 0.08), 1) : 0
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(skin.well.shadow(.inner(color: PC.shade(0.14), radius: 2, y: 1)))
                        Capsule().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .leading, endPoint: .trailing))
                            .frame(width: f > 0 ? max(6, geo.size.width * f) : 0)
                    }
                }
                .frame(height: 6)
            }
        }
        .animation(reduceMotion ? nil : PCMotion.component, value: mark)
        .accessibilityElement()
        .accessibilityLabel("Haladás: \(mark.name), \(mark.chapter + 1). rész a \(mark.chapters)-ből")
    }
}

/// **A step page**: the shared ground, the chapter bar with the way back, the head, the scrolling content and the foot
/// that rides above the keyboard. `title` nil = the content brings its own hero (an informative page between two
/// questions). The scene steps out at accessibility sizes and when `figureShown` is false (while typing).
public struct PCStepPage<Content: View, Foot: View>: View {
    @Environment(\.pcStepClose) private var close
    let title: String?
    var why: String?
    var scene: String?
    var mark: PCStepMark?
    var figureShown: Bool
    var onBack: (() -> Void)?
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @Environment(\.pcSkin) private var skin
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: String?, why: String? = nil, scene: String? = nil, mark: PCStepMark? = nil, figureShown: Bool = true,
                onBack: (() -> Void)? = nil, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) {
        self.title = title; self.why = why; self.scene = scene; self.mark = mark; self.figureShown = figureShown
        self.onBack = onBack; self.content = content(); self.foot = foot()
    }

    private var figure: Bool { figureShown && (scene.map { PCFigure.shows($0, sex: sex, typeSize: typeSize) } ?? false) }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let title { head(title) }
                content
            }
            .padding(.horizontal, PC.margin).padding(.top, 14).padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .pcNarrow()   // a question page: its answers are controls, they keep the margin (`PCWide`)
        .background { PCGround(lean: .pale) }
        .safeAreaInset(edge: .top, spacing: 0) {
            if mark != nil || onBack != nil || close != nil {
                PCStepBar(mark: mark, onBack: onBack, close: close)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if Foot.self != EmptyView.self {
                foot
                    .padding(.horizontal, PC.margin).padding(.top, 18).padding(.bottom, 10)
                    // the page fades out behind the action: no band, no edge
                    .background {
                        LinearGradient(stops: [.init(color: skin.ground.opacity(0), location: 0),
                                               .init(color: skin.ground.opacity(0.9), location: 0.3),
                                               .init(color: skin.ground.opacity(0.9), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .ignoresSafeArea(edges: .bottom)
                    }
            }
        }
    }

    private func head(_ title: String) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(PCFont.display(31, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if let why {
                    Text(why).font(.system(.callout)).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, figure ? 12 : 0)
            if let scene, figure { PCHeadFigure(scene, height: 150, maxWidth: 140, melts: true) }
        }
        .frame(minHeight: figure ? 150 : 0, alignment: .bottom)
    }
}

/// **The foot of a step**: the problem line, the one primary action, and at most one quiet way round it.
public struct PCStepFoot: View {
    let title: String
    var busy: Bool
    var disabled: Bool
    var problem: String?
    var quiet: String?
    var onQuiet: (() -> Void)?
    let action: () -> Void

    public init(_ title: String, busy: Bool = false, disabled: Bool = false, problem: String? = nil,
                quiet: String? = nil, onQuiet: (() -> Void)? = nil, action: @escaping () -> Void) {
        self.title = title; self.busy = busy; self.disabled = disabled; self.problem = problem
        self.quiet = quiet; self.onQuiet = onQuiet; self.action = action
    }

    public var body: some View {
        let off = busy || disabled
        VStack(spacing: 6) {
            if let problem {
                Label(problem, systemImage: "exclamationmark.circle.fill").font(PCFont.footnote).foregroundStyle(PC.worseText)
                    .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 4)
            }
            Button(action: action) {
                ZStack {
                    Text(title).font(.system(.body, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                        .opacity(busy ? 0 : 1)
                    if busy { ProgressView().tint(PC.onAction) }
                }
                .foregroundStyle(PC.onAction)
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background {
                    Capsule().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                        .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)],
                                                                       startPoint: .top, endPoint: .center), lineWidth: 1))
                        .shadow(color: PC.action.opacity(disabled ? 0 : 0.32), radius: 12, x: 0, y: 7)
                }
                .opacity(disabled ? 0.42 : 1)
                .contentShape(Capsule())
            }
            .buttonStyle(PCPress())
            .disabled(off)
            .accessibilityLabel(busy ? "\(title), folyamatban" : title)
            if let quiet, let onQuiet {
                Button(action: onQuiet) {
                    Text(quiet).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress(tick: false))
                .disabled(busy)
            }
        }
    }
}

/// **A tray of text fields**: one raised white tile (it is tapped to type), a hairline between the rows.
public struct PCFieldTray<Content: View>: View {
    @ViewBuilder var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        VStack(spacing: 0) { content }
            .pcCard(padding: 18) { PCRaised(radius: PC.tileRadius) }
    }
}

/// **A text field** of a tray: its name stays above the typed text (never only a placeholder), the problem sits in the
/// row it belongs to, in words and with a mark, not by colour alone.
public struct PCField: View {
    public enum Kind: Sendable { case text, name, email, code, password, newPassword }
    let label: String
    @Binding var text: String
    var kind: Kind
    var prompt: String
    var problem: String?
    var last: Bool
    var onSubmit: () -> Void

    public init(_ label: String, text: Binding<String>, kind: Kind = .text, prompt: String = "", problem: String? = nil,
                last: Bool = false, onSubmit: @escaping () -> Void = {}) {
        self.label = label; self._text = text; self.kind = kind; self.prompt = prompt; self.problem = problem
        self.last = last; self.onSubmit = onSubmit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(PCFont.label).foregroundStyle(problem == nil ? PC.ink3 : PC.worseText)
                field
                    .font(.system(.body)).foregroundStyle(PC.ink).tint(PC.action)
                    .submitLabel(last ? .go : .next).onSubmit(onSubmit)
                    .frame(minHeight: 28)
                if let problem {
                    Label(problem, systemImage: "exclamationmark.circle.fill").font(PCFont.footnote).foregroundStyle(PC.worseText)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 2)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 11)
            if !last { PCRule(inset: 18) }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var field: some View {
        let p = Text(prompt).foregroundStyle(PC.ink3.opacity(0.7))
        switch kind {
        case .password:
            SecureField(label, text: $text, prompt: p).textContentType(.password)
        case .newPassword:
            SecureField(label, text: $text, prompt: p).textContentType(.newPassword)
        case .email:
            TextField(label, text: $text, prompt: p).textContentType(.username).keyboardType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
        case .code:
            TextField(label, text: $text, prompt: p).textInputAutocapitalization(.never).autocorrectionDisabled()
        case .name:
            TextField(label, text: $text, prompt: p).textContentType(.name).textInputAutocapitalization(.words)
        case .text:
            TextField(label, text: $text, prompt: p)
        }
    }
}

/// **Columns side by side**: a few standing bars on one floor, each with its value above and its name below; one of
/// them can be the marked one, and a badge can ride on it (the difference the page is about). They grow once when the
/// page arrives (not under Reduce Motion). The words carry the meaning: the columns are hidden from VoiceOver and the
/// whole chart reads as `summary`.
public struct PCColumns: View {
    public struct Column: Identifiable, Equatable, Sendable {
        public let id: Int
        public let name: String
        public let value: Double
        public let text: String
        public init(_ id: Int, name: String, value: Double, text: String) {
            self.id = id; self.name = name; self.value = value; self.text = text
        }
    }
    let columns: [Column]
    var marked: Int?
    var badge: String?
    var height: CGFloat
    var summary: String
    @State private var drawn = false
    @Environment(\.pcSkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ columns: [Column], marked: Int? = nil, badge: String? = nil, height: CGFloat = 150, summary: String) {
        self.columns = columns; self.marked = marked; self.badge = badge; self.height = height; self.summary = summary
    }

    public var body: some View {
        let top = max(columns.map(\.value).max() ?? 1, 0.0001)
        let wide = columns.count <= 3
        // at the accessibility sizes the badge is wider than its column: it gets a row of its own above the chart
        let badgeAbove = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 10) {
        if badgeAbove, let badge { badgeView(badge) }
        HStack(alignment: .bottom, spacing: wide ? 22 : 8) {
            ForEach(columns) { c in
                let on = c.id == marked
                let h = max(10, height * CGFloat(c.value / top))
                VStack(spacing: 6) {
                    if on, !badgeAbove, let badge { badgeView(badge) }
                    if !c.text.isEmpty {
                        Text(c.text).font(PCFont.number(wide ? 17 : 11, .semibold, relativeTo: .caption))
                            .foregroundStyle(on ? PC.ink : PC.ink2).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    RoundedRectangle(cornerRadius: wide ? 16 : 7, style: .continuous)
                        .fill(on ? AnyShapeStyle(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                                 : AnyShapeStyle(skin.well.shadow(.inner(color: PC.shade(0.16), radius: 3, x: 2, y: 2))))
                        .frame(width: wide ? 76 : nil, height: drawn || reduceMotion ? h : 10)
                        .frame(maxWidth: wide ? nil : .infinity)
                    Text(c.name).font(.system(wide ? .footnote : .caption2, design: .rounded).weight(.medium))
                        .foregroundStyle(on ? PC.ink : PC.ink3).lineLimit(badgeAbove ? 4 : 2).multilineTextAlignment(.center)
                        .minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: wide ? 110 : .infinity)
            }
        }
        .frame(maxWidth: .infinity)
        }
        .animation(reduceMotion ? nil : .spring(response: 0.8, dampingFraction: 0.86).delay(0.15), value: drawn)
        .onAppear { drawn = true }
        .accessibilityElement()
        .accessibilityLabel(summary)
    }

    private func badgeView(_ badge: String) -> some View {
        Text(badge).font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.onAction)
            .padding(.horizontal, 10).padding(.vertical, 4).background(Capsule().fill(PC.action))
            .fixedSize()
            .opacity(drawn || reduceMotion ? 1 : 0)
    }
}

/// **A showcase page** between two chapters of a guided flow („Mit tud Atlas", owner 2026-12-19): one full-screen
/// picture of the person's own world, edge to edge from the top, melting into the ground below; over its melting edge a
/// live element (Atlas answering with its mark, a big number), then the title and one sentence. No question, one way on.
/// `picture` is the catalog name without its sex: `pc-ind-hajnal` → `pc-ind-hajnal-m` / `-f` by `pcFigureSex`.
/// The picture is decoration (hidden from VoiceOver); in dark mode it is dimmed so it does not glare.
public struct PCShowPage<Live: View, Foot: View>: View {
    @Environment(\.pcStepClose) private var close
    let picture: String
    let title: String
    let text: String
    var source: String?
    var mark: PCStepMark?
    var onBack: (() -> Void)?
    @ViewBuilder var live: Live
    @ViewBuilder var foot: Foot
    @Environment(\.pcSkin) private var skin
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.colorScheme) private var scheme

    public init(picture: String, title: String, text: String, source: String? = nil, mark: PCStepMark? = nil,
                onBack: (() -> Void)? = nil, @ViewBuilder live: () -> Live, @ViewBuilder foot: () -> Foot) {
        self.picture = picture; self.title = title; self.text = text; self.source = source; self.mark = mark
        self.onBack = onBack; self.live = live(); self.foot = foot()
    }

    /// The catalog name for this person: the woman for „F", the man otherwise.
    public static func name(_ picture: String, sex: String?) -> String { picture + (sex == "F" ? "-f" : "-m") }

    public var body: some View {
        GeometryReader { geo in
            let width = geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
            let full = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let tall = min(width * 2351 / 1320, full)
            ZStack(alignment: .top) {
                PCGround(lean: .pale).ignoresSafeArea()
                Image(Self.name(picture, sex: sex), bundle: .main)
                    .resizable().scaledToFill()
                    .frame(width: width, height: tall).clipped()
                    .overlay { if scheme == .dark { Color.black.opacity(0.3) } }
                    // melts into the ground itself (a mask, not a painted fade: the pale ground is not one colour)
                    .mask {
                        LinearGradient(stops: [.init(color: .black, location: 0.5),
                                               .init(color: .black.opacity(0.3), location: 0.8),
                                               .init(color: .clear, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
                    .frame(width: width, height: tall)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Color.clear.frame(height: max(tall * 0.63 - geo.safeAreaInsets.top, 120))
                        live
                        VStack(alignment: .leading, spacing: 8) {
                            Text(title).font(PCFont.display(31, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                            Text(text).font(.system(.body)).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            if let source {
                                Text(source).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.horizontal, PC.margin).padding(.bottom, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
                .pcNarrow()
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            PCStepBar(mark: mark, onBack: onBack, close: close)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            foot.padding(.horizontal, PC.margin).padding(.top, 18).padding(.bottom, 10)
                .background {
                    LinearGradient(stops: [.init(color: skin.ground.opacity(0), location: 0),
                                           .init(color: skin.ground.opacity(0.9), location: 0.3),
                                           .init(color: skin.ground.opacity(0.9), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea(edges: .bottom)
                }
        }
    }
}

/// A way out of a whole step flow (the replay from Settings): set on the flow, every step page shows a round „Bezárom"
/// on the right of its bar.
public struct PCStepClose {
    public let action: () -> Void
    public init(_ action: @escaping () -> Void) { self.action = action }
}

extension EnvironmentValues {
    @Entry public var pcStepClose: PCStepClose? = nil
}

/// The step pages' top bar: back, the chapter progress, and the flow's close when there is one.
struct PCStepBar: View {
    let mark: PCStepMark?
    let onBack: (() -> Void)?
    let close: PCStepClose?
    var body: some View {
        HStack(spacing: 14) {
            if let onBack { PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack) }
            if let mark { PCStepProgress(mark) } else { Spacer(minLength: 0) }
            if let close { PCRoundButton("xmark", label: "Bezárom", size: 40, action: close.action) }
        }
        .padding(.horizontal, PC.margin).padding(.top, 6).padding(.bottom, 8)
        .frame(minHeight: 54)
    }
}
