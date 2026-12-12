import SwiftUI

// C · Kinetic Line (Mozgásvonal / Plakát) — shared parts: full-width bands, the lettering, the glyphs, the week strip.
// A page is a stack of bands that touch edge to edge. A band is paper, inverted (the opposite ground of the page) or
// blue (the load colour as ground). Inside a band the palette is re-mapped, so every child simply reads `pal`:
// in an inverted band `ink` is the light colour, `paper` the dark one, and `load` / `recovery` are the variants
// that read on that ground. Condensed caps are only for headlines and hero figures; everything else is Avenir.

enum CBandKind { case paper, inverse, blue }

extension Palette {
    /// The palette a band's content sees.
    func cBand(_ kind: CBandKind) -> Palette {
        let other = Concept.c.palette(dark: !isDark)
        var p = self
        switch kind {
        case .paper:
            break
        case .inverse:
            p.paper = inverse; p.plate = inverse; p.ink = onInverse
            p.graphite = onInverse.opacity(0.78); p.faint = onInverse.opacity(0.54); p.hair = onInverse.opacity(0.26)
            p.load = other.load; p.recovery = other.recovery
            p.loadTint = other.loadTint; p.recoveryTint = other.recoveryTint
            p.inverse = paper; p.onInverse = inverse; p.isDark = !isDark
        case .blue:
            p.paper = load; p.plate = load; p.ink = onInverse
            p.graphite = onInverse.opacity(0.88); p.faint = onInverse.opacity(0.62); p.hair = onInverse.opacity(0.34)
            p.load = onInverse; p.recovery = onInverse
            p.loadTint = onInverse.opacity(0.2); p.recoveryTint = onInverse.opacity(0.2)
        }
        return p
    }
}

/// One band: full width, hard edges, artwork bleeding off its edges, the content on top.
struct CBand<Content: View, Art: View>: View {
    var kind: CBandKind
    var top: CGFloat
    var bottom: CGFloat
    var hPad: CGFloat
    var spacing: CGFloat
    var minHeight: CGFloat
    let art: (Palette) -> Art
    let content: (Palette) -> Content
    @Environment(\.pal) private var base

    init(_ kind: CBandKind = .paper, top: CGFloat = 30, bottom: CGFloat = 34, hPad: CGFloat = 22, spacing: CGFloat = 14,
         minHeight: CGFloat = 0, @ViewBuilder art: @escaping (Palette) -> Art, @ViewBuilder content: @escaping (Palette) -> Content) {
        self.kind = kind; self.top = top; self.bottom = bottom; self.hPad = hPad; self.spacing = spacing
        self.minHeight = minHeight; self.art = art; self.content = content
    }

    var body: some View {
        let p = base.cBand(kind)
        VStack(alignment: .leading, spacing: spacing) { content(p) }
            .padding(.horizontal, hPad).padding(.top, top).padding(.bottom, bottom)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background {
                ZStack { p.paper; art(p).environment(\.pal, p) }.clipped()
            }
            .clipped()
            .environment(\.pal, p)
    }
}

extension CBand where Art == EmptyView {
    init(_ kind: CBandKind = .paper, top: CGFloat = 30, bottom: CGFloat = 34, hPad: CGFloat = 22, spacing: CGFloat = 14,
         minHeight: CGFloat = 0, @ViewBuilder content: @escaping (Palette) -> Content) {
        self.init(kind, top: top, bottom: bottom, hPad: hPad, spacing: spacing, minHeight: minHeight, art: { _ in EmptyView() }, content: content)
    }
}

// MARK: Lettering

/// A hero figure or word: condensed heavy caps, scales down instead of clipping.
struct CHero: View {
    let text: String
    var size: CGFloat = 96
    var color: Color? = nil
    var lines = 1
    var caps = true
    @Environment(\.pal) private var pal
    var body: some View {
        Text(text)
            .font(.condensed(size, .heavy, relativeTo: .largeTitle))
            .textCase(caps ? .uppercase : nil)
            .tracking(-0.4)
            .foregroundStyle(color ?? pal.ink)
            .lineLimit(lines).minimumScaleFactor(0.4)
            .lineSpacing(lines > 1 ? -size * 0.1 : 0)
            .fixedSize(horizontal: false, vertical: lines > 1)
    }
}

/// A band title: condensed heavy caps, 28–40 pt.
struct CTitle: View {
    let text: String
    var size: CGFloat = 34
    var color: Color? = nil
    var lines = 2
    @Environment(\.pal) private var pal
    var body: some View {
        Text(text)
            .font(.condensed(size, .heavy, relativeTo: .title))
            .textCase(.uppercase)
            .foregroundStyle(color ?? pal.ink)
            .lineLimit(lines).minimumScaleFactor(0.55)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The small label above a figure: calm Avenir, spaced caps.
struct CLabel: View {
    let text: String
    var color: Color? = nil
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Text(text)
            .font(.avenir(12, .demi, relativeTo: .caption))
            .textCase(.uppercase).tracking(1.4)
            .foregroundStyle(color ?? pal.graphite)
            // At the accessibility sizes a long word shrinks to fit instead of splitting.
            .lineLimit(typeSize.isAccessibilitySize ? 2 : nil).minimumScaleFactor(typeSize.isAccessibilitySize ? 0.6 : 1)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct CRule: View {
    var heavy = false
    @Environment(\.pal) private var pal
    var body: some View { Rectangle().fill(heavy ? pal.ink : pal.hair).frame(height: heavy ? 3 : 1).accessibilityHidden(true) }
}

// MARK: Glyphs — two-point strokes with one overrunning stroke

struct CGlyph: View {
    enum Kind { case calendar, person, plus, minus, mic, settings, arrow, check }
    let kind: Kind
    var color: Color? = nil
    var weight: CGFloat = 2.4
    @Environment(\.pal) private var pal

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            var path = Path()
            switch kind {
            case .calendar:
                path.addRect(CGRect(x: 0.1 * s, y: 0.2 * s, width: 0.8 * s, height: 0.7 * s))
                path.move(to: p(0.1, 0.42)); path.addLine(to: p(0.9, 0.42))
                path.move(to: p(0.3, 0.04)); path.addLine(to: p(0.3, 0.3))
                path.move(to: p(0.7, 0.04)); path.addLine(to: p(0.7, 0.3))
            case .person:
                path.addEllipse(in: CGRect(x: 0.32 * s, y: 0.08 * s, width: 0.36 * s, height: 0.36 * s))
                path.move(to: p(0.1, 0.96)); path.addLine(to: p(0.25, 0.62)); path.addLine(to: p(0.75, 0.62)); path.addLine(to: p(0.94, 0.96))
            case .plus:
                path.move(to: p(0.5, 0.1)); path.addLine(to: p(0.5, 0.9)); path.move(to: p(0.1, 0.5)); path.addLine(to: p(0.9, 0.5))
            case .minus:
                path.move(to: p(0.12, 0.5)); path.addLine(to: p(0.88, 0.5))
            case .mic:
                path.addRect(CGRect(x: 0.37 * s, y: 0.04 * s, width: 0.26 * s, height: 0.46 * s))
                path.move(to: p(0.18, 0.34)); path.addLine(to: p(0.18, 0.68)); path.addLine(to: p(0.82, 0.68)); path.addLine(to: p(0.82, 0.34))
                path.move(to: p(0.5, 0.68)); path.addLine(to: p(0.5, 0.92))
                path.move(to: p(0.3, 0.94)); path.addLine(to: p(0.7, 0.94))
            case .settings:
                path.move(to: p(0.04, 0.3)); path.addLine(to: p(0.55, 0.3)); path.move(to: p(0.8, 0.3)); path.addLine(to: p(0.98, 0.3))
                path.addRect(CGRect(x: 0.55 * s, y: 0.2 * s, width: 0.25 * s, height: 0.2 * s))
                path.move(to: p(0.04, 0.7)); path.addLine(to: p(0.16, 0.7)); path.move(to: p(0.42, 0.7)); path.addLine(to: p(0.98, 0.7))
                path.addRect(CGRect(x: 0.16 * s, y: 0.6 * s, width: 0.26 * s, height: 0.2 * s))
            case .arrow:
                path.move(to: p(0.0, 0.5)); path.addLine(to: p(0.94, 0.5))
                path.move(to: p(0.58, 0.14)); path.addLine(to: p(0.96, 0.5)); path.addLine(to: p(0.58, 0.86))
            case .check:
                path.move(to: p(0.1, 0.55)); path.addLine(to: p(0.4, 0.84)); path.addLine(to: p(0.94, 0.16))
            }
            ctx.stroke(path, with: .color(color ?? pal.ink), style: StrokeStyle(lineWidth: weight, lineCap: .butt, lineJoin: .miter))
        }
        .accessibilityHidden(true)
    }
}

struct CTriangle: Shape {
    var down = true
    func path(in rect: CGRect) -> Path {
        var p = Path()
        if down {
            p.move(to: CGPoint(x: rect.minX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        } else {
            p.move(to: CGPoint(x: rect.minX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        }
        p.closeSubpath()
        return p
    }
}

struct CIconButton: View {
    let kind: CGlyph.Kind
    let label: String
    var hint: String = ""
    var action: () -> Void
    init(_ kind: CGlyph.Kind, label: String, hint: String = "", action: @escaping () -> Void) {
        self.kind = kind; self.label = label; self.hint = hint; self.action = action
    }
    var body: some View {
        Button(action: action) { CGlyph(kind: kind).frame(width: 24, height: 24).tapTarget() }
            .buttonStyle(.plain)
            .accessibilityLabel(label).accessibilityHint(hint)
    }
}

// MARK: Header, links, buttons

/// The top of a tab: a condensed title, a short blue stroke under it, the buttons at the right.
struct CHeader<Trailing: View>: View {
    let title: String
    var sub: String? = nil
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        CBand(.paper, top: 16, bottom: 20) { p in
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 6) {
                    // One line at ordinary sizes (it shrinks to fit); two lines only at the accessibility sizes.
                    CTitle(text: title, size: 38, lines: typeSize.isAccessibilitySize ? 2 : 1)
                    if let sub { Text(sub).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(p.graphite) }
                    Rectangle().fill(p.load).frame(width: 64, height: 6).padding(.top, 2).accessibilityHidden(true)
                }
                Spacer(minLength: 8)
                trailing()
            }
        }
    }
}

/// "Megnézem →" as a text link.
struct CLink: View {
    let title: String
    var action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    @Environment(\.pal) private var pal
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                CGlyph(kind: .arrow, weight: 2.2).frame(width: 18, height: 14)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A rectangular action in calm Avenir.
struct CButton: View {
    enum Style { case solid, quiet, blue }
    let title: String
    var style: Style = .solid
    var fill = false
    var action: () -> Void
    init(_ title: String, style: Style = .solid, fill: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.style = style; self.fill = fill; self.action = action
    }
    @Environment(\.pal) private var pal
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.avenir(16, .demi, relativeTo: .callout))
                .foregroundStyle(text)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18).padding(.vertical, 6)
                .frame(maxWidth: fill ? .infinity : nil, minHeight: 48)
                .background(background)
                .overlay(Rectangle().strokeBorder(style == .quiet ? pal.ink : .clear, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    private var text: Color {
        switch style {
        case .solid: pal.paper
        case .quiet: pal.ink
        case .blue: pal.onInverse
        }
    }
    @ViewBuilder private var background: some View {
        switch style {
        case .solid: pal.ink
        case .quiet: Color.clear
        case .blue: pal.load
        }
    }
}

/// A full-bleed action bar: the poster's primary action under the thumb. Sits at the bottom of a band.
struct CActionBar: View {
    let title: String
    var fill: Color
    var text: Color
    var detail: String? = nil
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title)
                    .font(.condensed(28, .heavy, relativeTo: .title2)).textCase(.uppercase).tracking(0.6)
                    .lineLimit(2).minimumScaleFactor(0.6)
                if let detail { Text(detail).font(.avenir(14, relativeTo: .footnote)).opacity(0.85) }
                Spacer(minLength: 8)
                CGlyph(kind: .arrow, color: text, weight: 3).frame(width: 30, height: 22)
            }
            .foregroundStyle(text)
            .padding(.horizontal, 22).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(fill)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A run of blocks: one block = one item of progress (filled = done, outlined heavy = now).
struct CBlocks: View {
    let total: Int
    let done: Int
    var current: Int? = nil
    var color: Color
    var track: Color
    var height: CGFloat = 16
    var spacing: CGFloat = 4
    var body: some View {
        HStack(spacing: spacing) {
            ForEach(0..<total, id: \.self) { i in
                Group {
                    if current == i + 1 { Rectangle().strokeBorder(color, lineWidth: 3) }
                    else { Rectangle().fill(i < done ? color : track) }
                }
                .frame(height: height)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A square check box: filled = done.
struct CCheck: View {
    let done: Bool
    var tint: Color
    @Environment(\.pal) private var pal
    var body: some View {
        ZStack {
            Rectangle().strokeBorder(done ? tint : pal.ink.opacity(0.55), lineWidth: 2)
            if done { Rectangle().fill(tint); CGlyph(kind: .check, color: pal.paper, weight: 2.6).padding(4) }
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }
}

/// A − / count / + stepper with big square buttons.
struct CStepper: View {
    let title: String
    let value: String
    let minusLabel: String
    let plusLabel: String
    var minus: () -> Void
    var plus: () -> Void
    @Environment(\.pal) private var pal
    var body: some View {
        HStack(spacing: 10) {
            Text(title).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
            Spacer(minLength: 8)
            Button(action: minus) {
                CGlyph(kind: .minus).frame(width: 20, height: 20).frame(width: 48, height: 48)
                    .overlay(Rectangle().strokeBorder(pal.ink, lineWidth: 2)).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel(minusLabel)
            Text(value).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                .frame(minWidth: 78).lineLimit(1).minimumScaleFactor(0.6)
            Button(action: plus) {
                CGlyph(kind: .plus, color: pal.onInverse).frame(width: 20, height: 20).frame(width: 48, height: 48)
                    .background(pal.load).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel(plusLabel)
        }
        .accessibilityElement(children: .contain)
    }
}

// MARK: Week strip — seven blocks edge to edge

struct CWeekStrip<Mark: View>: View {
    let tab: LabTab
    var pickable = true
    var markHeight: CGFloat = 22
    var enabled: (Int) -> Bool = { $0 <= Fx.todayIndex }
    var markLabel: (Int) -> String = { _ in "" }
    @ViewBuilder var mark: (Int, Color) -> Mark
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        HStack(spacing: 0) { ForEach(0..<7, id: \.self) { cell($0) } }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    @ViewBuilder private func cell(_ i: Int) -> some View {
        let selected = lab.selectedDay(tab) == i
        let today = i == Fx.todayIndex
        let on = enabled(i)
        let fg: Color = selected ? (today ? pal.onInverse : pal.paper) : (on ? pal.ink : pal.faint)
        let face = VStack(spacing: 4) {
            Text(Fx.weekLetters[i]).font(.avenir(12, .demi, relativeTo: .caption)).textCase(.uppercase).foregroundStyle(fg.opacity(0.85))
            Text("\(Fx.weekNumbers[i])").font(.condensed(32, .heavy, relativeTo: .title)).foregroundStyle(fg)
            mark(i, fg).frame(height: markHeight)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(selected ? (today ? pal.load : pal.ink) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(today && !selected ? pal.load : .clear).frame(height: 4) }
        let name = "\(LabState.dayNames[i]), \(Fx.weekNumbers[i])."
        if pickable && on {
            Button { lab.select(day: i, on: tab) } label: { face.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel("\(name) \(markLabel(i))")
                .accessibilityAddTraits(selected ? .isSelected : [])
        } else {
            face.accessibilityElement(children: .ignore).accessibilityLabel("\(name) \(markLabel(i))")
        }
    }
}

// MARK: States

/// The concept's state panel: loading and empty replace the content, offline and error sit above it.
struct CStatePanel: View {
    let tab: LabTab
    @EnvironmentObject private var lab: LabState

    var body: some View {
        if let copy = Fx.stateCopy(tab, lab.dataState) {
            switch lab.dataState {
            case .loading:
                CBand(.paper, top: 28, bottom: 40) { p in
                    CTitle(text: copy.title, size: 30)
                    if !copy.text.isEmpty { Text(copy.text).font(.avenir(16)).foregroundStyle(p.graphite) }
                    ForEach(0..<5, id: \.self) { i in
                        Rectangle().fill(p.ink.opacity(0.09)).frame(width: i == 0 ? 220 : nil, height: i == 0 ? 56 : 14)
                    }
                }
            case .empty:
                CBand(.paper, top: 36, bottom: 44, art: { _ in InkArt(name: "ink-empty", opacity: 0.85, alignment: .trailing) }) { p in
                    CTitle(text: copy.title, size: 40)
                    if !copy.text.isEmpty { Text(copy.text).font(.avenir(17)).foregroundStyle(p.graphite).frame(maxWidth: 300, alignment: .leading) }
                    if let action = copy.action { CButton(action, style: .solid) { lab.dataState = .normal } }
                }
            case .offline, .error:
                CBand(.paper, top: 0, bottom: 28, art: { _ in InkArt(name: "ink-offline", opacity: 0.35, alignment: .trailing) }) { p in
                    CRule(heavy: true).padding(.horizontal, -22).padding(.bottom, 12)
                    CTitle(text: copy.title, size: 30)
                    if !copy.text.isEmpty { Text(copy.text).font(.avenir(16)).foregroundStyle(p.graphite).frame(maxWidth: 320, alignment: .leading) }
                    if let action = copy.action { CButton(action, style: .solid) { lab.dataState = .normal } }
                }
            case .normal:
                EmptyView()
            }
        }
    }
}

/// Maps a sense to the colour it is drawn in on the current band.
func cColor(_ sense: Sense, _ p: Palette) -> Color {
    switch sense {
    case .load: p.load
    case .recovery: p.recovery
    case .neutral: p.ink
    }
}
