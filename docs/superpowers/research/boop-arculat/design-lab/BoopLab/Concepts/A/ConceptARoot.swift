import SwiftUI

// A · Carbon Ledger (Szén-főkönyv, "Mérőlap") — the sober baseline: every block is a ruled row on one grid.
// This file: the root, the bottom bar and the shared parts every screen of the concept is built from.

struct ConceptARoot: View {
    @EnvironmentObject private var lab: LabState

    var body: some View {
        Group {
            switch lab.tab {
            case .ma: AMaScreen()
            case .naplo: ANaploScreen()
            case .edzes: AEdzesScreen()
            case .test: ATestScreen()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { ABar() }
    }
}

enum AGrid { static let margin: CGFloat = 20 }

// MARK: - Type

extension Font {
    /// Section label and row title.
    static func aHead(_ size: CGFloat = 13) -> Font { .sf(size, .semibold, relativeTo: .subheadline) }
    /// Running text.
    static func aText(_ size: CGFloat = 15) -> Font { .sf(size, .regular, relativeTo: .subheadline) }
    /// Small secondary text.
    static func aSmall(_ size: CGFloat = 12.5) -> Font { .sf(size, .regular, relativeTo: .caption) }
    /// Figures (tabular).
    static func aFig(_ size: CGFloat = 20) -> Font { .sf(size, .medium, relativeTo: .title3) }
}

// MARK: - Bottom bar

struct ABar: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(pal.ink).frame(height: 2)
            Button { lab.open(.boop) } label: {
                HStack(spacing: 10) {
                    BoopMark(state: .jelen, color: pal.ink).frame(width: 26, height: 26)
                    Text(Fx.askBoop).font(.aText(15)).foregroundStyle(pal.graphite)
                    Spacer()
                    AGlyph(kind: .chevron).frame(width: 12, height: 12)
                }
                .padding(.horizontal, AGrid.margin).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Fx.askBoop).accessibilityHint(Fx.askBoopHint)
            Rectangle().fill(pal.hair).frame(height: 1)
            HStack(spacing: 0) {
                ForEach(LabTab.allCases) { tab in
                    let on = lab.tab == tab
                    Button { lab.tab = tab } label: {
                        VStack(spacing: 0) {
                            Rectangle().fill(on ? pal.ink : .clear).frame(height: 2)
                            Spacer(minLength: 0)
                            Text(tab.title).font(.system(size: 14, weight: on ? .semibold : .regular).monospacedDigit())
                                .foregroundStyle(on ? pal.ink : pal.graphite).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity).frame(height: 48).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityShowsLargeContentViewer { Text(tab.title) }
                }
                Button { lab.open(.capture) } label: {
                    AGlyph(kind: .plus, weight: 1.5).frame(width: 18, height: 18)
                        .frame(width: 44, height: 40)
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(pal.ink, lineWidth: 1.25))
                        .frame(width: 52, height: 48).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Fx.captureLabel)
            }
            .padding(.horizontal, 12)
        }
        .background(pal.paper.ignoresSafeArea(edges: .bottom))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

// MARK: - Glyphs (1.25 pt line, square ends)

struct AGlyph: View {
    enum Kind { case calendar, person, plus, minus, settings, chevron, check }
    let kind: Kind
    var weight: CGFloat = 1.25
    var color: Color? = nil
    @Environment(\.pal) private var pal

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            var path = Path()
            switch kind {
            case .calendar:
                path.addRect(CGRect(x: 0.1 * s, y: 0.18 * s, width: 0.8 * s, height: 0.72 * s))
                path.move(to: p(0.1, 0.4)); path.addLine(to: p(0.9, 0.4))
                path.move(to: p(0.32, 0.06)); path.addLine(to: p(0.32, 0.28))
                path.move(to: p(0.68, 0.06)); path.addLine(to: p(0.68, 0.28))
            case .person:
                path.addRect(CGRect(x: 0.34 * s, y: 0.1 * s, width: 0.32 * s, height: 0.32 * s))
                path.move(to: p(0.12, 0.92)); path.addLine(to: p(0.12, 0.66)); path.addLine(to: p(0.88, 0.66)); path.addLine(to: p(0.88, 0.92))
            case .plus:
                path.move(to: p(0.5, 0.06)); path.addLine(to: p(0.5, 0.94))
                path.move(to: p(0.06, 0.5)); path.addLine(to: p(0.94, 0.5))
            case .minus:
                path.move(to: p(0.06, 0.5)); path.addLine(to: p(0.94, 0.5))
            case .settings:
                path.move(to: p(0.08, 0.3)); path.addLine(to: p(0.92, 0.3))
                path.move(to: p(0.08, 0.7)); path.addLine(to: p(0.92, 0.7))
                path.addRect(CGRect(x: 0.58 * s, y: 0.2 * s, width: 0.16 * s, height: 0.2 * s))
                path.addRect(CGRect(x: 0.26 * s, y: 0.6 * s, width: 0.16 * s, height: 0.2 * s))
            case .chevron:
                path.move(to: p(0.3, 0.1)); path.addLine(to: p(0.74, 0.5)); path.addLine(to: p(0.3, 0.9))
            case .check:
                path.move(to: p(0.12, 0.54)); path.addLine(to: p(0.4, 0.8)); path.addLine(to: p(0.9, 0.2))
            }
            ctx.stroke(path, with: .color(color ?? pal.ink), style: StrokeStyle(lineWidth: weight, lineCap: .square, lineJoin: .miter))
        }
        .accessibilityHidden(true)
    }
}

struct AIconButton: View {
    let kind: AGlyph.Kind
    let label: String
    var hint: String? = nil
    var action: () -> Void
    var body: some View {
        Button(action: action) { AGlyph(kind: kind).frame(width: 20, height: 20).tapTarget() }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityHint(hint ?? "")
    }
}

// MARK: - Marks (shape carries the meaning, not colour)

enum AMark { case filled, hollow, dash, cross, dot, ring, none }

struct AMarkView: View {
    let mark: AMark
    var color: Color
    var size: CGFloat = 10
    var body: some View {
        Canvas { ctx, sz in
            let r = CGRect(x: (sz.width - size) / 2, y: (sz.height - size) / 2, width: size, height: size)
            switch mark {
            case .filled: ctx.fill(Path(r), with: .color(color))
            case .hollow: ctx.stroke(Path(r.insetBy(dx: 0.6, dy: 0.6)), with: .color(color), lineWidth: 1.25)
            case .dash: ctx.fill(Path(CGRect(x: r.minX + 2, y: r.midY - 0.6, width: size - 4, height: 1.2)), with: .color(color))
            case .cross:
                var p = Path()
                p.move(to: CGPoint(x: r.minX + 1, y: r.minY + 1)); p.addLine(to: CGPoint(x: r.maxX - 1, y: r.maxY - 1))
                p.move(to: CGPoint(x: r.maxX - 1, y: r.minY + 1)); p.addLine(to: CGPoint(x: r.minX + 1, y: r.maxY - 1))
                ctx.stroke(p, with: .color(color), lineWidth: 1.25)
            case .dot: ctx.fill(Path(ellipseIn: r), with: .color(color))
            case .ring: ctx.stroke(Path(ellipseIn: r.insetBy(dx: 0.6, dy: 0.6)), with: .color(color), lineWidth: 1.25)
            case .none: break
            }
        }
        .frame(width: size + 4, height: size + 4)
        .accessibilityHidden(true)
    }
}

// MARK: - Structure

struct ARule: View {
    var heavy = false
    @Environment(\.pal) private var pal
    var body: some View { Rectangle().fill(heavy ? pal.ink : pal.hair).frame(height: heavy ? 2 : 1) }
}

/// Lead and trail side by side; stacked at accessibility sizes.
struct ASplit<Lead: View, Trail: View>: View {
    var spacing: CGFloat = 12
    var alignment: VerticalAlignment = .center
    var trailWidth: CGFloat? = nil
    @ViewBuilder var lead: () -> Lead
    @ViewBuilder var trail: () -> Trail
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) { lead(); trail() }
        } else {
            HStack(alignment: alignment, spacing: spacing) {
                lead().frame(maxWidth: .infinity, alignment: .leading)
                if let trailWidth { trail().frame(width: trailWidth, alignment: .trailing) } else { trail().layoutPriority(1) }
            }
        }
    }
}

extension View {
    /// A ledger row: vertical air and a hairline under it.
    func aRow(minHeight: CGFloat = 0, rule: Bool = true) -> some View {
        modifier(ARowStyle(minHeight: minHeight, rule: rule))
    }
}

private struct ARowStyle: ViewModifier {
    var minHeight: CGFloat
    var rule: Bool
    @Environment(\.pal) private var pal
    func body(content: Content) -> some View {
        content
            .padding(.vertical, 9)
            .frame(minHeight: minHeight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { if rule { Rectangle().fill(pal.hair).frame(height: 1) } }
    }
}

/// A section of the sheet: a 2 pt rule, the label left and a summary figure right, a hairline, then rows.
struct ASection<Content: View>: View {
    var label: String? = nil
    var summary: String? = nil
    var sense: Sense = .neutral
    var top: CGFloat = 26
    @ViewBuilder var content: () -> Content
    @Environment(\.pal) private var pal

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ARule(heavy: true)
            if label != nil || summary != nil {
                ASplit(alignment: .firstTextBaseline) {
                    HStack(spacing: 7) {
                        if sense != .neutral { Rectangle().fill(aColor(sense, pal)).frame(width: 6, height: 6) }
                        if let label { Text(label).font(.aHead(13)).foregroundStyle(pal.ink).accessibilityAddTraits(.isHeader) }
                    }
                } trail: {
                    if let summary { Text(summary).font(.aSmall(12.5)).foregroundStyle(pal.graphite).multilineTextAlignment(.trailing) }
                }
                .padding(.vertical, 9)
                ARule()
            }
            content()
        }
        .padding(.horizontal, AGrid.margin)
        .padding(.top, top)
    }
}

func aColor(_ sense: Sense, _ pal: Palette) -> Color {
    switch sense {
    case .load: pal.load
    case .recovery: pal.recovery
    case .neutral: pal.ink
    }
}

/// The top of every tab: the big line, the quiet line, the buttons.
struct AHeader<Trailing: View>: View {
    let title: String
    var sub: String? = nil
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.pal) private var pal
    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.sf(30, .semibold, relativeTo: .title)).foregroundStyle(pal.ink)
                    .lineLimit(2).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                if let sub { Text(sub).font(.aText(14)).foregroundStyle(pal.graphite) }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, AGrid.margin).padding(.top, 6)
    }
}

/// Text action with a chevron.
struct ALink: View {
    let title: String
    var action: () -> Void
    @Environment(\.pal) private var pal
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title).font(.aHead(14)).foregroundStyle(pal.ink)
                AGlyph(kind: .chevron).frame(width: 9, height: 9)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A row that is one big tap target: title + detail left, a figure and a chevron right.
struct ATapRow<Extra: View>: View {
    let title: String
    var detail: String? = nil
    var value: String? = nil
    var chevron = true
    var action: () -> Void
    @ViewBuilder var extra: () -> Extra
    @Environment(\.pal) private var pal

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                ASplit {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title).font(.aText(15)).foregroundStyle(pal.ink)
                        if let detail { Text(detail).font(.aSmall()).foregroundStyle(pal.graphite) }
                    }
                } trail: {
                    HStack(spacing: 8) {
                        if let value { Text(value).font(.aFig(16)).foregroundStyle(pal.ink).multilineTextAlignment(.trailing) }
                        if chevron { AGlyph(kind: .chevron).frame(width: 9, height: 9) }
                    }
                }
                extra()
            }
            .aRow(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, detail, value].compactMap { $0 }.joined(separator: ", "))
    }
}
extension ATapRow where Extra == EmptyView {
    init(title: String, detail: String? = nil, value: String? = nil, chevron: Bool = true, action: @escaping () -> Void) {
        self.init(title: title, detail: detail, value: value, chevron: chevron, action: action) { EmptyView() }
    }
}

/// Week strip: weekday letter, date, a mark per day, a 2 pt rule under the picked day.
struct AWeekStrip<Mark: View>: View {
    let tab: LabTab
    var allowFuture = false
    @ViewBuilder var mark: (Int) -> Mark
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                let on = lab.selectedDay(tab) == i
                let future = i > Fx.todayIndex && !allowFuture
                Button { lab.select(day: i, on: tab) } label: {
                    VStack(spacing: 2) {
                        Text(Fx.weekLetters[i]).font(.system(size: 11.5, weight: .medium).monospacedDigit()).foregroundStyle(on ? pal.ink : pal.graphite)
                        Text("\(Fx.weekNumbers[i])").font(.system(size: 17, weight: on ? .semibold : .regular).monospacedDigit()).foregroundStyle(on ? pal.ink : (future ? pal.faint : pal.ink))
                        mark(i).frame(height: 16)
                        Rectangle().fill(on ? pal.ink : pal.hair).frame(height: on ? 2 : 1).padding(.top, 2)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, minHeight: 56).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(future)
                .accessibilityLabel("\(LabState.dayNames[i]), december \(Fx.weekNumbers[i])")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, AGrid.margin).padding(.top, 14)
    }
}

/// State panel: loading skeleton, empty / offline / error copy from Fx.
struct AStatePanel: View {
    let tab: LabTab
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        if let copy = Fx.stateCopy(tab, lab.dataState) {
            ASection(label: lab.dataState.title, summary: nil) {
                if lab.dataState == .loading {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(0..<5, id: \.self) { i in
                            HStack(spacing: 12) {
                                Rectangle().fill(pal.ink.opacity(0.08)).frame(width: 90, height: 12)
                                Spacer()
                                Rectangle().fill(pal.ink.opacity(0.08)).frame(width: i % 2 == 0 ? 60 : 40, height: 12)
                            }
                            .aRow(minHeight: 40)
                        }
                        Text(copy.text.isEmpty || copy.text == copy.title ? copy.title : copy.title + "\n" + copy.text).font(.aSmall()).foregroundStyle(pal.graphite).padding(.top, 10)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        if lab.dataState == .empty {
                            InkArt(name: "ink-empty", opacity: 0.9, alignment: .trailing).frame(height: 70).clipped().accessibilityHidden(true)
                        }
                        Text(copy.title).font(.sf(19, .semibold, relativeTo: .title3)).foregroundStyle(pal.ink)
                        if !copy.text.isEmpty { Text(copy.text).font(.aText(15)).foregroundStyle(pal.graphite) }
                        if let action = copy.action { LabQuietButton(title: action) { lab.dataState = .normal } }
                    }
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

/// Small stepper used by the manual-entry rows.
struct AStepper: View {
    let label: String
    let value: String
    var dec: () -> Void
    var inc: () -> Void
    @Environment(\.pal) private var pal

    var body: some View {
        HStack(spacing: 0) {
            button(.minus, "\(label) kevesebb", dec)
            Text(value).font(.aFig(16)).foregroundStyle(pal.ink).frame(minWidth: 76).multilineTextAlignment(.center)
                .overlay(alignment: .leading) { Rectangle().fill(pal.hair).frame(width: 1) }
                .overlay(alignment: .trailing) { Rectangle().fill(pal.hair).frame(width: 1) }
            button(.plus, "\(label) több", inc)
        }
        .frame(height: 44)
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(pal.ink.opacity(0.5), lineWidth: 1))
        .accessibilityElement(children: .contain)
    }
    private func button(_ kind: AGlyph.Kind, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { AGlyph(kind: kind).frame(width: 14, height: 14).frame(width: 44, height: 44).contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityLabel(label)
    }
}
