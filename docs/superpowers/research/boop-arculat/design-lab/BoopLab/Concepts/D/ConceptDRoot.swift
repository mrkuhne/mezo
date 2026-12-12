import SwiftUI

// D · Bioform Atlas ("Élő térkép") — every page opens with a map: a figure drawn from the data, thin leader lines
// running out to the readings. Below the map the full content continues as annotated plates.

struct ConceptDRoot: View {
    @EnvironmentObject private var lab: LabState

    var body: some View {
        Group {
            switch lab.tab {
            case .ma: DMaScreen()
            case .naplo: DNaploScreen()
            case .edzes: DEdzesScreen()
            case .test: DTestScreen()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { DBar() }
    }
}

/// The bottom of every screen: the "Kérdezd Boopot" row, the four places with index numbers, the rounded "+".
struct DBar: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        VStack(spacing: 6) {
            Button { lab.open(.boop) } label: {
                HStack(spacing: 12) {
                    BoopMark(state: .jelen, color: pal.ink).frame(width: 28, height: 28)
                    Text(Fx.askBoop).font(.avenir(15, .medium, relativeTo: .callout)).foregroundStyle(pal.ink)
                    Spacer(minLength: 8)
                    DGlyph(kind: .arrow).frame(width: 16, height: 16)
                }
                .padding(.horizontal, 14).frame(minHeight: 46)
                .background(pal.plate, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(pal.hair, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Fx.askBoop).accessibilityHint(Fx.askBoopHint)
            HStack(spacing: 4) {
                ForEach(Array(LabTab.allCases.enumerated()), id: \.element.id) { i, tab in
                    let selected = lab.tab == tab
                    Button { lab.tab = tab } label: {
                        VStack(spacing: 2) {
                            Text(String(format: "%02d", i + 1)).font(.system(size: 10, design: .monospaced)).lineLimit(1).foregroundStyle(selected ? pal.recovery : pal.faint)
                            Text(tab.title).font(.system(size: 11.5, weight: selected ? .semibold : .regular, design: .monospaced)).foregroundStyle(selected ? pal.ink : pal.graphite).lineLimit(1).minimumScaleFactor(0.6)
                            Rectangle().fill(selected ? pal.ink : .clear).frame(width: 18, height: 1.5)
                        }
                        .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tab.title)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityShowsLargeContentViewer { Text(tab.title) }
                }
                Button { lab.open(.capture) } label: {
                    DGlyph(kind: .plus).frame(width: 20, height: 20).frame(width: 46, height: 46)
                        .background(pal.inverse, in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Fx.captureLabel)
                .environment(\.pal, invertedPalette)
            }
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 2)
        .background(pal.paper.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(pal.hair).frame(height: 1) }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// Glyph colours for the "+" on its dark disc.
    private var invertedPalette: Palette {
        var p = pal
        p.ink = pal.onInverse
        return p
    }
}

// MARK: - Look helpers

extension View {
    /// Small measurement label: mono, capitals.
    func dMono(_ size: CGFloat = 10.5, _ weight: Font.Weight = .regular, tracking: CGFloat = 0.6) -> some View {
        self.font(.mono(size, weight)).textCase(.uppercase).tracking(tracking)
    }
    /// A rounded plate with a hairline.
    func dPlate(padding: CGFloat = 14) -> some View { modifier(DPlate(padding: padding)) }
}

struct DPlate: ViewModifier {
    var padding: CGFloat
    @Environment(\.pal) private var pal
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(pal.plate, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(pal.hair, lineWidth: 1))
    }
}

func dColor(_ sense: Sense, _ pal: Palette) -> Color {
    switch sense {
    case .load: pal.load
    case .recovery: pal.recovery
    case .neutral: pal.ink
    }
}

/// A section: mono index, mono title, a hairline running out, an optional measurement at the right; the content below.
struct DSection<Content: View>: View {
    let index: String
    let title: String
    var trailing: String? = nil
    @ViewBuilder var content: () -> Content
    @Environment(\.pal) private var pal

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(.horizontal, 22)
    }

    @ViewBuilder private var header: some View {
        if typeSize >= .xxLarge {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(index) · \(title)").dMono(11, .semibold).foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
                if let trailing { Text(trailing).dMono(11).foregroundStyle(pal.graphite).fixedSize(horizontal: false, vertical: true) }
                Rectangle().fill(pal.hair).frame(height: 1)
            }
        } else {
            HStack(spacing: 8) {
                Text(index).dMono(10.5).foregroundStyle(pal.recovery)
                Text(title).dMono(10.5, .semibold).foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
                Rectangle().fill(pal.hair).frame(height: 1).frame(minWidth: 8)
                if let trailing { Text(trailing).dMono(10.5).foregroundStyle(pal.graphite).fixedSize(horizontal: false, vertical: true) }
            }
        }
    }
}

/// The caption under a figure: "1. ábra — …" in mono.
struct DCaption: View {
    let number: Int
    let text: String
    var trailing: String? = nil
    @Environment(\.pal) private var pal
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number). ábra — \(text)").dMono(10.5, .medium, tracking: 0.4).foregroundStyle(pal.ink)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).dMono(10.5, tracking: 0.4).foregroundStyle(pal.graphite) }
        }
        .padding(.horizontal, 22)
    }
}

/// Header of a tab: title, a mono line, rounded icon buttons on the right.
struct DHeader<Trailing: View>: View {
    let title: String
    var sub: String? = nil
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.avenir(27, .medium, relativeTo: .title)).foregroundStyle(pal.ink)
                    .lineLimit(2).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                if let sub { Text(sub).dMono(11, tracking: 0.3).foregroundStyle(pal.graphite).lineLimit(2).minimumScaleFactor(0.6) }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 22).padding(.top, 8)
    }
}

struct DIconButton: View {
    let kind: DGlyph.Kind
    let label: String
    var hint: String? = nil
    var action: () -> Void
    @Environment(\.pal) private var pal
    var body: some View {
        Button(action: action) {
            DGlyph(kind: kind).frame(width: 20, height: 20).frame(width: 44, height: 44)
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(pal.hair, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label).accessibilityHint(hint ?? "")
    }
}

/// Icons: one-point lines with small nodes at the line ends.
struct DGlyph: View {
    enum Kind { case calendar, person, plus, minus, settings, arrow, check }
    let kind: Kind
    @Environment(\.pal) private var pal

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            var line = Path()
            var nodes: [CGPoint] = []
            switch kind {
            case .calendar:
                line.addRoundedRect(in: CGRect(x: 0.1 * s, y: 0.2 * s, width: 0.8 * s, height: 0.7 * s), cornerSize: CGSize(width: 0.12 * s, height: 0.12 * s))
                line.move(to: p(0.1, 0.45)); line.addLine(to: p(0.9, 0.45))
                line.move(to: p(0.32, 0.1)); line.addLine(to: p(0.32, 0.28))
                line.move(to: p(0.68, 0.1)); line.addLine(to: p(0.68, 0.28))
                nodes = [p(0.32, 0.1), p(0.68, 0.1)]
            case .person:
                line.addEllipse(in: CGRect(x: 0.32 * s, y: 0.1 * s, width: 0.36 * s, height: 0.36 * s))
                line.move(to: p(0.12, 0.92)); line.addQuadCurve(to: p(0.88, 0.92), control: p(0.5, 0.36))
                nodes = [p(0.12, 0.92), p(0.88, 0.92)]
            case .plus:
                line.move(to: p(0.5, 0.12)); line.addLine(to: p(0.5, 0.88))
                line.move(to: p(0.12, 0.5)); line.addLine(to: p(0.88, 0.5))
                nodes = [p(0.5, 0.12), p(0.5, 0.88), p(0.12, 0.5), p(0.88, 0.5)]
            case .minus:
                line.move(to: p(0.12, 0.5)); line.addLine(to: p(0.88, 0.5))
                nodes = [p(0.12, 0.5), p(0.88, 0.5)]
            case .settings:
                line.move(to: p(0.08, 0.3)); line.addLine(to: p(0.5, 0.3)); line.move(to: p(0.74, 0.3)); line.addLine(to: p(0.92, 0.3))
                line.addEllipse(in: CGRect(x: 0.5 * s, y: 0.2 * s, width: 0.24 * s, height: 0.2 * s))
                line.move(to: p(0.08, 0.7)); line.addLine(to: p(0.2, 0.7)); line.move(to: p(0.44, 0.7)); line.addLine(to: p(0.92, 0.7))
                line.addEllipse(in: CGRect(x: 0.2 * s, y: 0.6 * s, width: 0.24 * s, height: 0.2 * s))
                nodes = [p(0.08, 0.3), p(0.92, 0.3), p(0.08, 0.7), p(0.92, 0.7)]
            case .arrow:
                line.move(to: p(0.08, 0.5)); line.addLine(to: p(0.9, 0.5))
                line.move(to: p(0.66, 0.26)); line.addLine(to: p(0.9, 0.5)); line.addLine(to: p(0.66, 0.74))
                nodes = [p(0.08, 0.5)]
            case .check:
                line.move(to: p(0.12, 0.54)); line.addLine(to: p(0.4, 0.8)); line.addLine(to: p(0.9, 0.2))
                nodes = [p(0.12, 0.54)]
            }
            ctx.stroke(line, with: .color(pal.ink), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
            for n in nodes { ctx.fill(Path(ellipseIn: CGRect(x: n.x - 1.8, y: n.y - 1.8, width: 3.6, height: 3.6)), with: .color(pal.ink)) }
        }
        .accessibilityHidden(true)
    }
}

/// A text link with the node arrow.
struct DLink: View {
    let title: String
    var action: () -> Void
    @Environment(\.pal) private var pal
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                DGlyph(kind: .arrow).frame(width: 16, height: 16)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - The map: a figure with leader lines to labelled readings

struct DCallout: Identifiable {
    enum Side { case left, right }
    let id: String
    var side: Side
    /// Vertical centre of the text block, 0…1 of the map height.
    var y: CGFloat
    var anchor: (CGSize) -> CGPoint
    var label: String
    var value: String
    var unit: String? = nil
    var sub: String? = nil
    var color: Color
    var action: (() -> Void)? = nil
    var spoken: String? = nil

    static func unit(_ x: CGFloat, _ y: CGFloat) -> (CGSize) -> CGPoint {
        { CGPoint(x: $0.width * x, y: $0.height * y) }
    }
}

struct DMap<Art: View>: View {
    var height: CGFloat
    var callouts: [DCallout]
    var colW: CGFloat = 98
    @ViewBuilder var art: (CGSize) -> Art
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    private var stacked: Bool { typeSize >= .xxLarge }

    var body: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 14) {
                canvas(lines: false)
                VStack(spacing: 0) {
                    ForEach(callouts) { c in
                        DCalloutRow(callout: c)
                        if c.id != callouts.last?.id { Rectangle().fill(pal.hair).frame(height: 1) }
                    }
                }
                .padding(.horizontal, 22)
            }
        } else {
            canvas(lines: true)
        }
    }

    private func canvas(lines: Bool) -> some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack(alignment: .topLeading) {
                art(size)
                Canvas { ctx, sz in
                    for c in callouts {
                        let a = c.anchor(sz)
                        if lines {
                            let left = c.side == .left
                            let sx = left ? 16 + colW + 8 : sz.width - 16 - colW - 8
                            let sy = c.y * sz.height
                            var path = Path()
                            path.move(to: CGPoint(x: sx, y: sy))
                            path.addLine(to: CGPoint(x: sx + (left ? 12 : -12), y: sy))
                            path.addLine(to: a)
                            ctx.stroke(path, with: .color(c.color), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
                        }
                        ctx.fill(Path(ellipseIn: CGRect(x: a.x - 3.5, y: a.y - 3.5, width: 7, height: 7)), with: .color(c.color))
                        ctx.stroke(Path(ellipseIn: CGRect(x: a.x - 6, y: a.y - 6, width: 12, height: 12)), with: .color(c.color.opacity(0.4)), lineWidth: 1)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                if lines {
                    ForEach(callouts) { c in
                        DCalloutBlock(callout: c, width: colW)
                            .position(x: c.side == .left ? 16 + colW / 2 : size.width - 16 - colW / 2, y: c.y * size.height)
                    }
                }
            }
        }
        .frame(height: height)
    }
}

struct DCalloutBlock: View {
    let callout: DCallout
    let width: CGFloat
    @Environment(\.pal) private var pal

    var body: some View {
        let align: HorizontalAlignment = callout.side == .left ? .trailing : .leading
        let content = VStack(alignment: align, spacing: 1) {
            Text(callout.label).dMono(9.5, .medium, tracking: 0.2).foregroundStyle(pal.graphite).lineLimit(1).minimumScaleFactor(0.7)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(callout.value).font(.avenir(25, .regular, relativeTo: .title2)).foregroundStyle(pal.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            if let unit = callout.unit { Text(unit).font(.mono(9.5)).foregroundStyle(pal.graphite).lineLimit(1).minimumScaleFactor(0.7) }
            if let sub = callout.sub { Text(sub).font(.avenir(11.5, relativeTo: .caption)).foregroundStyle(pal.graphite).lineLimit(2) }
        }
        .multilineTextAlignment(callout.side == .left ? .trailing : .leading)
        .frame(width: width, alignment: callout.side == .left ? .trailing : .leading)
        .frame(minHeight: 44)
        if let action = callout.action {
            Button(action: action) { content.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(callout.spoken ?? "\(callout.label) \(callout.value) \(callout.unit ?? ""), \(callout.sub ?? "")")
                .accessibilityHint("Megnyitja a részleteket")
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(callout.spoken ?? "\(callout.label) \(callout.value) \(callout.unit ?? ""), \(callout.sub ?? "")")
        }
    }
}

/// The stacked version of a callout, used when the type is too large for leader lines.
struct DCalloutRow: View {
    let callout: DCallout
    @Environment(\.pal) private var pal
    var body: some View {
        let row = HStack(alignment: .top, spacing: 12) {
            Circle().fill(callout.color).frame(width: 8, height: 8).padding(.top, 7)
            VStack(alignment: .leading, spacing: 2) {
                Text(callout.label).dMono(11, .medium).foregroundStyle(pal.graphite)
                Text("\(callout.value)\(callout.unit.map { " \($0)" } ?? "")").font(.avenir(26, .regular, relativeTo: .title2)).foregroundStyle(pal.ink)
                if let sub = callout.sub { Text(sub).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite) }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8).frame(minHeight: 44)
        if let action = callout.action {
            Button(action: action) { row.contentShape(Rectangle()) }.buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(callout.spoken ?? "\(callout.label) \(callout.value) \(callout.unit ?? ""), \(callout.sub ?? "")")
        } else {
            row.accessibilityElement(children: .ignore)
                .accessibilityLabel(callout.spoken ?? "\(callout.label) \(callout.value) \(callout.unit ?? ""), \(callout.sub ?? "")")
        }
    }
}

// MARK: - Week strip

struct DWeekStrip<Marks: View>: View {
    let tab: LabTab
    var allowFuture = false
    var spoken: (Int) -> String
    @ViewBuilder var marks: (Int) -> Marks
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<7, id: \.self) { i in
                let selected = lab.selectedDay(tab) == i
                let future = i > Fx.todayIndex && !allowFuture
                Button { lab.select(day: i, on: tab) } label: {
                    VStack(spacing: 3) {
                        Text(Fx.weekLetters[i]).font(.system(size: 10, weight: selected ? .semibold : .regular, design: .monospaced)).foregroundStyle(selected ? pal.ink : pal.graphite).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(Fx.weekNumbers[i])").font(.avenir(17, selected ? .demi : .regular, relativeTo: .body)).foregroundStyle(pal.ink).lineLimit(1).minimumScaleFactor(0.6)
                        Rectangle().fill(i == Fx.todayIndex ? pal.recovery : .clear).frame(width: 12, height: 1.5)
                        marks(i).frame(height: 13)
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, minHeight: 74)
                    .background(selected ? pal.plate : .clear, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(selected ? pal.ink : pal.hair, lineWidth: selected ? 1.2 : 1))
                    .opacity(future ? 0.45 : 1)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(future)
                .accessibilityLabel(spoken(i))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 16)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

// MARK: - States

struct DStatePanel: View {
    let tab: LabTab
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        if let copy = Fx.stateCopy(tab, lab.dataState) {
            DSection(index: "00", title: lab.dataState.title) {
                if lab.dataState == .loading {
                    VStack(alignment: .leading, spacing: 12) {
                        RoundedRectangle(cornerRadius: 12).fill(pal.ink.opacity(0.07)).frame(height: 180)
                        ForEach(0..<3, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 6).fill(pal.ink.opacity(0.07)).frame(width: i == 0 ? 160 : nil, height: 12)
                        }
                        Text(copy.title).font(.avenir(14)).foregroundStyle(pal.graphite)
                        if !copy.text.isEmpty { Text(copy.text).font(.avenir(14)).foregroundStyle(pal.graphite) }
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(copy.title).font(.avenir(21, .medium, relativeTo: .title3)).foregroundStyle(pal.ink)
                        if !copy.text.isEmpty { Text(copy.text).font(.avenir(16)).foregroundStyle(pal.graphite) }
                        if let action = copy.action {
                            LabQuietButton(title: action) {
                                if lab.dataState == .offline || lab.dataState == .error { lab.dataState = .normal }
                                else { lab.open(.outside(action)) }
                            }
                        }
                    }
                    .dPlate()
                }
            }
        }
    }
}

/// Offline / error notice above cached content (a slim strip, the content stays).
struct DNotice: View {
    let tab: LabTab
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    var body: some View {
        if let copy = Fx.stateCopy(tab, lab.dataState) {
            HStack(alignment: .top, spacing: 12) {
                Circle().strokeBorder(pal.load, lineWidth: 1.5).frame(width: 10, height: 10).padding(.top, 5)
                VStack(alignment: .leading, spacing: 4) {
                    Text(copy.title).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                    if !copy.text.isEmpty { Text(copy.text).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite) }
                    if let action = copy.action {
                        Button(action) { lab.dataState = .normal }
                            .font(.avenir(14, .demi, relativeTo: .footnote)).foregroundStyle(pal.ink).frame(minHeight: 44)
                    }
                }
                Spacer(minLength: 0)
            }
            .dPlate()
            .padding(.horizontal, 22)
        }
    }
}

/// A two-column grid that becomes one column at large type.
struct DGrid<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder var content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing)) : AnyLayout(HStackLayout(alignment: .top, spacing: spacing))
        layout { content() }
    }
}
