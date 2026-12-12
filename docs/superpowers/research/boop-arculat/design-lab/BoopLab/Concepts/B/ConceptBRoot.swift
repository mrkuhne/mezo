import SwiftUI

// B · Graphite Atelier — every day is a numbered graphite plate: the work on top, the catalogue of the day below.
// Shared pieces of the concept: the root with its bottom bar, the hanging-label section, the hairline glyphs.

struct ConceptBRoot: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        Group {
            switch lab.tab {
            case .ma: BMaScreen()
            case .naplo: BNaploScreen()
            case .edzes: BEdzesScreen()
            case .test: BTestScreen()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { BBar() }
    }
}

/// The bottom of every screen: "Kérdezd Boopot" above, the four places and the "+" below.
struct BBar: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(pal.hair).frame(height: 1)
            Button { lab.open(.boop) } label: {
                HStack(spacing: 12) {
                    BoopMark(state: .jelen, color: pal.ink).frame(width: 30, height: 30)
                    Text(Fx.askBoop).font(.serif(16, relativeTo: .callout)).italic().foregroundStyle(pal.graphite)
                    Spacer()
                    BGlyph(kind: .mic).frame(width: 20, height: 20)
                }
                .padding(.horizontal, 24).frame(minHeight: 48).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Fx.askBoop).accessibilityHint(Fx.askBoopHint)
            Rectangle().fill(pal.hair).frame(height: 1).padding(.leading, 24)
            HStack(spacing: 0) {
                ForEach(LabTab.allCases) { tab in
                    Button { lab.tab = tab } label: {
                        VStack(spacing: 7) {
                            Circle().fill(lab.tab == tab ? pal.ink : .clear).frame(width: 5, height: 5)
                            Text(tab.title).font(.avenir(12, lab.tab == tab ? .demi : .regular, relativeTo: .caption))
                                .textCase(.uppercase).tracking(1.4)
                                .foregroundStyle(lab.tab == tab ? pal.ink : pal.graphite)
                                .lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity, minHeight: 52).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(lab.tab == tab ? .isSelected : [])
                    .accessibilityShowsLargeContentViewer { Text(tab.title) }
                }
                Button { lab.open(.capture) } label: {
                    BGlyph(kind: .plus).frame(width: 22, height: 22)
                        .frame(width: 46, height: 46)
                        .overlay(Circle().strokeBorder(pal.ink, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Fx.captureLabel)
                .padding(.leading, 4)
            }
            .padding(.horizontal, 16).padding(.top, 2)
        }
        .background(pal.paper.ignoresSafeArea(edges: .bottom))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// A section the way the catalogue sets it: a hairline, the label hanging in the left margin, the content pushed right.
/// At accessibility sizes the label moves above the content.
struct BSection<Content: View>: View {
    let label: String
    var note: String? = nil
    /// The label sits above the content instead of hanging in the margin (long labels, wide content).
    var stacked = false
    @ViewBuilder var content: () -> Content
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Rectangle().fill(pal.hair).frame(height: 1)
            if typeSize.isAccessibilitySize || stacked {
                VStack(alignment: .leading, spacing: stacked ? 8 : 10) { head; content() }
            } else {
                HStack(alignment: .top, spacing: 14) {
                    head.frame(width: 84, alignment: .leading)
                    VStack(alignment: .leading, spacing: 12) { content() }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 24)
    }
    private var head: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.1).foregroundStyle(pal.ink)
                .lineLimit(typeSize.isAccessibilitySize ? 2 : nil).minimumScaleFactor(typeSize.isAccessibilitySize ? 0.6 : 1)
            if let note { Text(note).font(.avenir(11, relativeTo: .caption2)).foregroundStyle(pal.graphite) }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// The plate at the top of a tab: artwork on the plate paper, a museum caption under it.
struct BPlate<Art: View>: View {
    var height: CGFloat
    let caption: String
    var trailing: String? = nil
    @ViewBuilder var art: () -> Art
    @Environment(\.pal) private var pal

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                pal.plate
                PaperGrain(strength: 0.05)
                art()
            }
            .frame(height: height)
            .clipped()
            HStack(alignment: .firstTextBaseline) {
                Text(caption).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.3).foregroundStyle(pal.ink)
                Spacer(minLength: 12)
                if let trailing { Text(trailing).font(.avenir(11, relativeTo: .caption2)).foregroundStyle(pal.graphite).multilineTextAlignment(.trailing) }
            }
            .padding(.horizontal, 24)
        }
    }
}

/// The concept's own state panel (empty, offline, error, loading).
struct BStatePanel: View {
    let tab: LabTab
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        if let copy = Fx.stateCopy(tab, lab.dataState) {
            BSection(label: lab.dataState.title) {
                if lab.dataState == .loading {
                    ForEach(0..<4, id: \.self) { i in
                        Rectangle().fill(pal.ink.opacity(0.08)).frame(width: i == 0 ? 180 : nil, height: i == 0 ? 30 : 12)
                    }
                    Text(copy.title).font(.avenir(14)).foregroundStyle(pal.graphite)
                } else {
                    Text(copy.title).font(.serif(24, relativeTo: .title2)).foregroundStyle(pal.ink)
                    if !copy.text.isEmpty { Text(copy.text).font(.avenir(16)).foregroundStyle(pal.graphite) }
                    if let action = copy.action { LabQuietButton(title: action) { lab.dataState = .normal } }
                }
            }
        }
    }
}

/// Hairline icons with one deliberate break in the line — the pencil lifting — the set's signature.
struct BGlyph: View {
    enum Kind { case calendar, person, plus, mic, settings, arrow, check }
    let kind: Kind
    var weight: CGFloat = 1.1
    @Environment(\.pal) private var pal

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            var path = Path()
            switch kind {
            case .calendar:
                path.move(to: p(0.62, 0.2)); path.addLine(to: p(0.12, 0.2)); path.addLine(to: p(0.12, 0.9))
                path.addLine(to: p(0.88, 0.9)); path.addLine(to: p(0.88, 0.2)); path.addLine(to: p(0.78, 0.2))
                path.move(to: p(0.12, 0.42)); path.addLine(to: p(0.88, 0.42))
                path.move(to: p(0.32, 0.08)); path.addLine(to: p(0.32, 0.28))
                path.move(to: p(0.68, 0.08)); path.addLine(to: p(0.68, 0.28))
            case .person:
                path.addArc(center: p(0.5, 0.32), radius: 0.19 * s, startAngle: .degrees(-50), endAngle: .degrees(270), clockwise: false)
                path.move(to: p(0.12, 0.92)); path.addQuadCurve(to: p(0.88, 0.92), control: p(0.5, 0.36))
            case .plus:
                path.move(to: p(0.5, 0.08)); path.addLine(to: p(0.5, 0.92))
                path.move(to: p(0.08, 0.5)); path.addLine(to: p(0.4, 0.5))
                path.move(to: p(0.6, 0.5)); path.addLine(to: p(0.92, 0.5))
            case .mic:
                path.addRoundedRect(in: CGRect(x: 0.36 * s, y: 0.06 * s, width: 0.28 * s, height: 0.5 * s), cornerSize: CGSize(width: 0.14 * s, height: 0.14 * s))
                path.move(to: p(0.2, 0.44)); path.addQuadCurve(to: p(0.72, 0.62), control: p(0.3, 0.78))
                path.move(to: p(0.5, 0.74)); path.addLine(to: p(0.5, 0.94))
            case .settings:
                path.move(to: p(0.08, 0.3)); path.addLine(to: p(0.56, 0.3)); path.move(to: p(0.78, 0.3)); path.addLine(to: p(0.92, 0.3))
                path.addEllipse(in: CGRect(x: 0.58 * s, y: 0.21 * s, width: 0.18 * s, height: 0.18 * s))
                path.move(to: p(0.08, 0.7)); path.addLine(to: p(0.2, 0.7)); path.move(to: p(0.44, 0.7)); path.addLine(to: p(0.92, 0.7))
                path.addEllipse(in: CGRect(x: 0.24 * s, y: 0.61 * s, width: 0.18 * s, height: 0.18 * s))
            case .arrow:
                path.move(to: p(0.08, 0.5)); path.addLine(to: p(0.56, 0.5)); path.move(to: p(0.7, 0.5)); path.addLine(to: p(0.92, 0.5))
                path.move(to: p(0.68, 0.26)); path.addLine(to: p(0.92, 0.5)); path.addLine(to: p(0.68, 0.74))
            case .check:
                path.move(to: p(0.1, 0.55)); path.addLine(to: p(0.38, 0.82)); path.move(to: p(0.48, 0.7)); path.addLine(to: p(0.9, 0.16))
            }
            ctx.stroke(path, with: .color(pal.ink), style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

/// "Megnézem →": a text link with the broken arrow.
struct BLink: View {
    let title: String
    var action: () -> Void
    @Environment(\.pal) private var pal
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                BGlyph(kind: .arrow).frame(width: 16, height: 16)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The header of a tab: title or date on the left, hairline buttons on the right.
struct BHeader<Trailing: View>: View {
    let title: String
    var sub: String? = nil
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        HStack(alignment: typeSize.isAccessibilitySize ? .top : .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.avenir(24, .medium, relativeTo: .title2)).foregroundStyle(pal.ink)
                    .lineLimit(2).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                if let sub { Text(sub).font(.avenir(14, relativeTo: .subheadline)).foregroundStyle(pal.graphite).lineLimit(2).minimumScaleFactor(0.6) }
            }
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.horizontal, 24).padding(.top, 8)
    }
}

struct BIconButton: View {
    let kind: BGlyph.Kind
    let label: String
    var hint: String? = nil
    var action: () -> Void
    var body: some View {
        Button(action: action) { BGlyph(kind: kind).frame(width: 22, height: 22).tapTarget() }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityHint(hint ?? "")
    }
}
