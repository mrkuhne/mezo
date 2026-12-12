import SwiftUI

// E · Daily Print — shared parts: rules, rubric headers, masthead, two-column grid, ink bars, week strip, links.

let eMargin: CGFloat = 20

struct ERule: View {
    enum Weight { case hair, thin, thick }
    var weight: Weight = .thin
    @Environment(\.pal) private var pal
    var body: some View {
        Rectangle().fill(weight == .hair ? pal.hair : pal.ink).frame(height: weight == .thick ? 3 : 1)
            .accessibilityHidden(true)
    }
}

/// A small bold capital label.
struct ECaps: View {
    let text: String
    var size: CGFloat = 11
    var color: Color? = nil
    @Environment(\.pal) private var pal
    var tracking: CGFloat = 1.2
    init(_ text: String, size: CGFloat = 11, color: Color? = nil, tracking: CGFloat = 1.2) { self.text = text; self.size = size; self.color = color; self.tracking = tracking }
    var body: some View {
        Text(text).font(.sf(size, .bold, relativeTo: .caption)).textCase(.uppercase).tracking(tracking)
            .foregroundStyle(color ?? pal.ink)
    }
}

/// Rubric header: thick rule, small bold caps, thin rule.
struct ERubric: View {
    let title: String
    var note: String? = nil
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(spacing: 0) {
            ERule(weight: .thick)
            Group {
                if typeSize.isAccessibilitySize {
                    // Title over note: side by side the title column is too narrow and splits words.
                    VStack(alignment: .leading, spacing: 4) {
                        ECaps(title, size: 12).lineLimit(2).minimumScaleFactor(0.6)
                        if let note { Text(note).font(.sf(12, .regular, relativeTo: .caption)).foregroundStyle(pal.graphite) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(alignment: .firstTextBaseline) {
                        ECaps(title, size: 12)
                        Spacer(minLength: 10)
                        if let note { Text(note).font(.sf(12, .regular, relativeTo: .caption)).foregroundStyle(pal.graphite).multilineTextAlignment(.trailing) }
                    }
                }
            }
            .padding(.vertical, 7)
            ERule(weight: .thin)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct ESection<Content: View>: View {
    let title: String
    var note: String? = nil
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ERubric(title: title, note: note)
            content()
        }
        .padding(.horizontal, eMargin)
    }
}

struct EIconButton: View {
    let symbol: String
    let label: String
    var hint: String = ""
    var action: () -> Void
    @Environment(\.pal) private var pal
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .regular)).foregroundStyle(pal.ink).tapTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label).accessibilityHint(hint)
    }
}

/// Masthead: the tab's name in large serif, a double rule, a dateline row.
struct EMasthead<Trailing: View>: View {
    let title: String
    let dateline: [String]
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                Text(title).font(.serif(58, .bold, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                    .lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                trailing()
            }
            .padding(.top, 6)
            ERule(weight: .thick)
            Color.clear.frame(height: 3)
            ERule(weight: .thin)
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) { ForEach(dateline, id: \.self) { line($0) } }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        ForEach(Array(dateline.enumerated()), id: \.offset) { i, item in
                            if i > 0 { Spacer(minLength: 6) }
                            line(item)
                        }
                    }
                }
            }
            .padding(.vertical, 7)
            ERule(weight: .thin)
        }
        .padding(.horizontal, eMargin)
    }
    private func line(_ s: String) -> some View {
        Text(s).font(.sf(11.5, .bold, relativeTo: .caption)).textCase(.uppercase).tracking(1.0)
            .foregroundStyle(pal.ink).lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(typeSize.isAccessibilitySize ? 0.5 : 0.75)
    }
}

/// Two columns separated by a vertical hairline; one column at accessibility sizes.
struct EGrid: View {
    let items: [AnyView]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.pal) private var pal

    var body: some View {
        VStack(spacing: 0) {
            if typeSize.isAccessibilitySize {
                ForEach(items.indices, id: \.self) { i in
                    if i > 0 { ERule(weight: .hair) }
                    items[i].padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                ForEach(Array(stride(from: 0, to: items.count, by: 2)), id: \.self) { r in
                    if r > 0 { ERule(weight: .hair) }
                    HStack(alignment: .top, spacing: 0) {
                        items[r].padding(.trailing, 12).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
                        Rectangle().fill(pal.faint.opacity(0.7)).frame(width: 1)
                        Group { if r + 1 < items.count { items[r + 1] } else { Color.clear } }
                            .padding(.leading, 12).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// A row of figures like a results table: big serif numeral, small caps label, vertical rules between.
struct EFactRow: View {
    let items: [(value: String, label: String)]
    var size: CGFloat = 28
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(spacing: 0) {
            ERule(weight: .thin)
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(items.indices, id: \.self) { i in
                            if i > 0 { ERule(weight: .hair) }
                            cell(items[i]).padding(.vertical, 10)
                        }
                    }
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(items.indices, id: \.self) { i in
                            if i > 0 { Rectangle().fill(pal.faint.opacity(0.7)).frame(width: 1) }
                            cell(items[i]).padding(.vertical, 10).padding(.leading, i > 0 ? 10 : 0).padding(.trailing, 6)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            ERule(weight: .thin)
        }
    }
    private func cell(_ item: (value: String, label: String)) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.value).font(.serif(size, .bold, relativeTo: .title)).monospacedDigit().foregroundStyle(pal.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            ECaps(item.label, size: 10.5, color: pal.graphite)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.value), \(item.label)")
    }
}

/// A bar drawn as print: outline, filled with halftone dots (or hatching).
struct EInkBar: View {
    var value: Double
    var color: Color? = nil
    var height: CGFloat = 12
    var hatched = false
    @Environment(\.pal) private var pal
    var body: some View {
        let c = color ?? pal.ink
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().strokeBorder(c, lineWidth: 1)
                Group {
                    if hatched { Hatch(spacing: 3, color: c, lineWidth: 1) } else { Halftone(level: 0.95, mode: .flat, pitch: 4, color: c) }
                }
                .frame(width: max(0, geo.size.width * CGFloat(max(0, min(1, value)))), height: height)
                .clipped()
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// "Megnézem →" as an underlined serif link.
struct ELink: View {
    let title: String
    var action: () -> Void
    @Environment(\.pal) private var pal
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title).font(.serif(17, .semibold, relativeTo: .body)).underline().foregroundStyle(pal.ink)
                Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(pal.ink)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A square checkbox in print: empty box, or box with a tick.
struct ETick: View {
    var on: Bool
    var color: Color? = nil
    var size: CGFloat = 18
    @Environment(\.pal) private var pal
    var body: some View {
        let c = color ?? pal.ink
        ZStack {
            Rectangle().strokeBorder(c, lineWidth: 1.5)
            if on { Image(systemName: "checkmark").font(.system(size: size * 0.6, weight: .bold)).foregroundStyle(c) }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// +/- stepper in square buttons.
struct EStepper: View {
    let label: String
    let value: String
    var minus: () -> Void
    var plus: () -> Void
    @Environment(\.pal) private var pal
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ECaps(label, color: pal.graphite)
            Text(value).font(.serif(24, .bold, relativeTo: .title2)).monospacedDigit().foregroundStyle(pal.ink)
            HStack(spacing: 8) {
                button("minus", "\(label), kevesebb", minus)
                button("plus", "\(label), több", plus)
            }
        }
        .accessibilityElement(children: .contain)
    }
    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(pal.ink)
                .frame(width: 44, height: 44).overlay(Rectangle().strokeBorder(pal.ink, lineWidth: 1))
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}

/// The week as a row of columns: weekday letter, day number, then the caller's mark. The picked day is reversed out.
struct EWeekStrip<Mark: View>: View {
    let tab: LabTab
    var interactive = true
    var allowFuture = false
    var minHeight: CGFloat = 78
    @ViewBuilder var mark: (Int, Bool) -> Mark
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        VStack(spacing: 0) {
            ERule(weight: .thick)
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let selected = interactive ? lab.selectedDay(tab) == i : i == Fx.todayIndex
                    let inactive = i > Fx.todayIndex && !allowFuture
                    let cell = VStack(spacing: 5) {
                            Text(Fx.weekLetters[i]).font(.system(size: 11, weight: .bold).monospacedDigit()).textCase(.uppercase).tracking(0.8).lineLimit(1).minimumScaleFactor(0.6)
                            Text("\(Fx.weekNumbers[i])").font(.system(size: 22, weight: .bold, design: .serif)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                            mark(i, selected).frame(minHeight: 14)
                        }
                        .foregroundStyle(selected ? pal.onInverse : (inactive ? pal.faint : pal.ink))
                        .frame(maxWidth: .infinity, minHeight: minHeight)
                        .background(selected ? pal.inverse : Color.clear)
                        .contentShape(Rectangle())
                    Group {
                        if interactive {
                            Button { lab.select(day: i, on: tab) } label: { cell }.buttonStyle(.plain).allowsHitTesting(!inactive)
                        } else { cell }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(LabState.dayNames[i]), december \(Fx.weekNumbers[i])")
                    .accessibilityAddTraits(selected ? [.isSelected, .isButton] : (interactive && !inactive ? .isButton : []))
                    if i < 6 { Rectangle().fill(pal.faint.opacity(0.5)).frame(width: 1).padding(.vertical, 8) }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            ERule(weight: .thin)
        }
        .padding(.horizontal, eMargin)
    }
}

/// The concept's own state panel (empty, offline, error, loading).
struct EStatePanel: View {
    let tab: LabTab
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    var body: some View {
        if let copy = Fx.stateCopy(tab, lab.dataState) {
            ESection(title: lab.dataState.title) {
                if lab.dataState == .loading {
                    VStack(alignment: .leading, spacing: 10) {
                        Rectangle().fill(pal.ink.opacity(0.16)).frame(width: 200, height: 30)
                        ForEach(0..<5, id: \.self) { i in Rectangle().fill(pal.ink.opacity(0.08)).frame(width: i == 4 ? 140 : nil, height: 12) }
                    }
                    .accessibilityHidden(true)
                    Text(copy.title).font(.serif(18, .regular, relativeTo: .body)).italic().foregroundStyle(pal.graphite)
                    if !copy.text.isEmpty { Text(copy.text).font(.serif(17)).foregroundStyle(pal.graphite) }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(copy.title).font(.serif(28, .bold, relativeTo: .title2)).foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
                        if !copy.text.isEmpty { Text(copy.text).font(.serif(18)).lineSpacing(3).foregroundStyle(pal.ink) }
                    }
                    ZStack { pal.plate; InkArt(name: lab.dataState == .offline || lab.dataState == .error ? "ink-offline" : "ink-empty") }
                        .frame(height: 70).clipped().overlay(Rectangle().strokeBorder(pal.ink, lineWidth: 1)).accessibilityHidden(true)
                    if let action = copy.action { LabQuietButton(title: action) { lab.dataState = .normal } }
                }
            }
        }
    }
}
