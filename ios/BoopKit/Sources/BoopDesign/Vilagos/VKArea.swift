import SwiftUI

/// The rooms' pieces in the new look (S6 `mezo-r36n9.288.10`): inner tabs, a week of bars, the night's stages, a row
/// of three numbers, one card of icon buttons, the "ask Boop" row and a list of days. Compositions of §11 tokens —
/// the `NKArea*` blocks' behaviour in the dark kit's dress.

/// The room's inner tabs: one glass capsule, the chosen tab white with dark ink.
public struct VKSegments: View {
    let tabs: [String]
    @Binding var selected: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(_ tabs: [String], selected: Binding<String>) { self.tabs = tabs; self._selected = selected }
    public var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs, id: \.self) { t in
                let on = t == selected
                Button {
                    withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .snappy(duration: 0.25)) { selected = t }
                } label: {
                    Text(t).font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? VK.ground : VK.ink2)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background { if on { Capsule().fill(.white) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(4)
        .background(Capsule().fill(.white.opacity(0.07)).overlay(Capsule().strokeBorder(.white.opacity(0.10))))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// A week of nullable values as bars in a hue: the lit bar (today, the last by default) carries its number, a missing
/// day is a dashed stub (never 0), the average is a dashed line.
public struct VKWeekBars: View {
    let values: [Double?]
    let labels: [String]
    let unit: String
    let hue: Color
    let average: Double?
    public init(values: [Double?], labels: [String], unit: String, hue: Color, average: Double? = nil) {
        self.values = values; self.labels = labels; self.unit = unit; self.hue = hue; self.average = average
    }
    private func label(_ v: Double?) -> String { v.map { "\(Int($0.rounded())) \(unit)" } ?? "nincs adat" }
    public var body: some View {
        GeometryReader { g in
            let top = max(1, (values.compactMap { $0 } + [average ?? 0]).max() ?? 1)
            // 16 pt day label + 6 pt gap at the bottom, 22 pt for the lit number on top
            let base = g.size.height - 22
            let H = base - 22
            ZStack(alignment: .topLeading) {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(values.indices, id: \.self) { i in
                        let lit = i == values.count - 1
                        VStack(spacing: 6) {
                            Spacer(minLength: 0)
                            if lit, let v = values[i] {
                                Text("\(Int(v.rounded()))").font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(VK.ink)
                            }
                            if let v = values[i] {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(lit ? AnyShapeStyle(LinearGradient(colors: [hue.opacity(0.95), hue.opacity(0.55)],
                                                                             startPoint: .top, endPoint: .bottom))
                                              : AnyShapeStyle(hue.opacity(0.32)))
                                    .frame(width: 22, height: max(6, H * v / top))
                                    .shadow(color: lit ? hue.opacity(0.5) : .clear, radius: 8)
                            } else {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                                    .frame(width: 22, height: 10)
                            }
                            Text(i < labels.count ? labels[i] : "").font(.caption2.weight(lit ? .bold : .regular))
                                .foregroundStyle(lit ? VK.ink : VK.ink3).lineLimit(1).minimumScaleFactor(0.7)
                                .frame(height: 16)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(i < labels.count ? labels[i] : ""): \(label(values[i]))")
                    }
                }
                if let average {
                    let y = base - H * average / top
                    Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: g.size.width, y: y)) }
                        .stroke(VK.ink3, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

/// The night's stages as stepped bars (awake on top, deep at the bottom), in the sleep hues.
public struct VKHypnogram: View {
    let segments: [(stage: Int, minutes: Double)]
    public init(segments: [(stage: Int, minutes: Double)]) { self.segments = segments }
    public var body: some View {
        Canvas { ctx, s in
            let total = segments.map(\.minutes).reduce(0, +)
            guard total > 0 else { return }
            let row = s.height / 4
            var x: CGFloat = 0
            var prevMid: CGFloat?
            for seg in segments {
                let st = min(3, max(0, seg.stage))
                let w = s.width * seg.minutes / total
                let r = CGRect(x: x, y: CGFloat(st) * row + row * 0.2, width: w, height: row * 0.6)
                if let pm = prevMid {
                    var l = Path(); l.move(to: CGPoint(x: x, y: pm)); l.addLine(to: CGPoint(x: x, y: r.midY))
                    ctx.stroke(l, with: .color(.white.opacity(0.18)), lineWidth: 1)
                }
                ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(vkStageColors[st]))
                prevMid = r.midY
                x += w
            }
        }
        .accessibilityHidden(true)
    }
}

/// Stage 0 awake · 1 REM · 2 light · 3 deep, from the night's lightest to its deepest violet.
public let vkStageColors: [Color] = [Color.white.opacity(0.75), VK.alvas2, Color(red: 0.55, green: 0.47, blue: 0.98), VK.alvas]

/// The stages' legend: a bar as long as the share, the name, the time, the percent.
public struct VKHypnogramLegend: View {
    public struct Row { public let stage: Int, label: String, time: String, share: Double
        public init(stage: Int, label: String, time: String, share: Double) { self.stage = stage; self.label = label; self.time = time; self.share = share } }
    let rows: [Row]
    public init(rows: [Row]) { self.rows = rows }
    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(rows.indices, id: \.self) { i in
                let r = rows[i]
                HStack(spacing: 10) {
                    Capsule().fill(vkStageColors[min(3, max(0, r.stage))]).frame(width: 12 + 70 * r.share, height: 8)
                        .frame(width: 84, alignment: .leading)
                    Text(r.label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(r.time).font(.subheadline).foregroundStyle(VK.ink2)
                    Spacer(minLength: 4)
                    Text("\(Int((r.share * 100).rounded())) %").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink3)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// One number of a stat row.
public struct VKStat: Identifiable {
    public let id = UUID()
    let value: String?, unit: String, label: String, trend: Int, hot: Bool, upIsGood: Bool?
    /// `trend`: 1 up, −1 down, 0 none — the arrow's colour is neutral unless `upIsGood` says which way is better.
    /// `hot`: the row's main number, in the hue.
    public init(value: String?, unit: String = "", label: String, trend: Int = 0, hot: Bool = false, upIsGood: Bool? = nil) {
        self.value = value; self.unit = unit; self.label = label; self.trend = trend; self.hot = hot; self.upIsGood = upIsGood
    }
    var arrowColor: Color {
        guard let upIsGood else { return VK.ink2 }
        return (trend > 0) == upIsGood ? VK.better : VK.worse
    }
}

/// A kit card with the §12.2 tint: a soft wash of the card's own hue from one corner (22 % top-leading by default).
/// The tinted counterpart of `VKCard` for every card that belongs to an area or a factor (mezo-r36n9.288.25).
public struct VKTintCard<Content: View>: View {
    let hue: Color
    var corner: UnitPoint
    var strength: Double
    var padding: CGFloat
    @ViewBuilder var content: Content
    public init(hue: Color, at corner: UnitPoint = .topLeading, strength: Double = 0.22, padding: CGFloat = 18,
                @ViewBuilder content: () -> Content) {
        self.hue = hue; self.corner = corner; self.strength = strength; self.padding = padding; self.content = content()
    }
    public var body: some View {
        VKCard(padding: padding) { content }.vkTint(hue, at: corner, strength: strength)
    }
}

/// A card head in the Kaja-minta look (§12.6): the glossy 3D icon of the card's thing, a quiet title, an optional
/// trailing note, and the arrow when it opens something. `VKCardHead` with a drawn icon in place of the flat glyph.
public struct VKGlossHead: View {
    let icon: String
    let hue: Color
    let title: String
    var art: String?
    var trailing: String?
    var arrow: Bool
    public init(icon: String, hue: Color, title: String, art: String? = nil, trailing: String? = nil, arrow: Bool = true) {
        self.icon = icon; self.hue = hue; self.title = title; self.art = art; self.trailing = trailing; self.arrow = arrow
    }
    public var body: some View {
        HStack(spacing: 8) {
            VKGlyphDisc(icon: icon, hue: hue, size: 30, art: art)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.footnote.weight(.medium)).foregroundStyle(VK.ink3) }
            if arrow {
                Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Up to three numbers side by side in one card, thin rules between them.
public struct VKStatRow: View {
    let stats: [VKStat]
    let hue: Color
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ stats: [VKStat], hue: Color) { self.stats = stats; self.hue = hue }
    public var body: some View {
        VKTintCard(hue: hue, strength: 0.18, padding: 16) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                      : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            layout {
                ForEach(Array(stats.enumerated()), id: \.element.id) { k, s in
                    if k > 0 && !typeSize.isAccessibilitySize {
                        Rectangle().fill(VK.hairline).frame(width: 1, height: 44).padding(.horizontal, 10)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(s.value ?? "–").font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                                .foregroundStyle(s.value == nil ? VK.ink3 : (s.hot ? hue : VK.ink))
                                .lineLimit(1).minimumScaleFactor(0.6)
                            if !s.unit.isEmpty { Text(s.unit).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3) }
                            if s.trend != 0 {
                                Image(systemName: s.trend > 0 ? "arrow.up" : "arrow.down").font(.caption.weight(.bold))
                                    .foregroundStyle(s.arrowColor)
                            }
                        }
                        Text(s.label).font(.caption).foregroundStyle(VK.ink2).lineLimit(2).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(s.label): \(s.value.map { "\($0) \(s.unit)" } ?? "nincs adat")"
                                        + (s.trend > 0 ? ", emelkedik" : s.trend < 0 ? ", csökken" : ""))
                }
            }
        }
    }
}

/// One button of an icon grid: a lit disc and the name under it; the short line rides as VoiceOver text.
public struct VKIconItem: Identifiable {
    public let id: String
    let icon: String, hue: Color, name: String, sub: String, action: () -> Void
    public init(icon: String, hue: Color, name: String, sub: String = "", action: @escaping () -> Void) {
        self.id = name; self.icon = icon; self.hue = hue; self.name = name; self.sub = sub; self.action = action
    }
}

/// Every grid of choices is one card (owner, 2026-12-07): a titled card holding only icon buttons with their names.
public struct VKIconGrid: View {
    let title: String?
    let items: [VKIconItem]
    let columns: Int
    public init(title: String? = nil, items: [VKIconItem], columns: Int = 4) {
        self.title = title; self.items = items; self.columns = columns
    }
    public var body: some View {
        VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                if let title { Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2) }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: columns), spacing: 14) {
                    ForEach(items) { it in
                        Button(action: it.action) {
                            VStack(spacing: 7) {
                                VKGlyphDisc(icon: it.icon, hue: it.hue, size: 50)
                                Text(it.name).font(.caption.weight(.semibold)).foregroundStyle(VK.ink)
                                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
                            }
                            .frame(maxWidth: .infinity).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(it.sub.isEmpty ? it.name : "\(it.name) · \(it.sub)")
                        .accessibilityAddTraits(.isButton)
                    }
                }
            }
        }
    }
}

/// "Kérdezd meg Boopot…": a card with Boop's dot, the question and an arrow; opens the chat.
public struct VKAskRow: View {
    let text: String
    let action: () -> Void
    public init(_ text: String, action: @escaping () -> Void) { self.text = text; self.action = action }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VKBoopDot(size: 26)
                Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKCardBackground() }
            .vkTint(VK.terheles, at: .leading, strength: 0.12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a beszélgetést Boop-pal")
    }
}

/// One row of a list of days: the name, a bar as full as the day was, the value; today in the hue.
public struct VKDayRow: Identifiable {
    public let id: String
    let day: String, value: String, fill: Double, today: Bool
    public init(id: String, day: String, value: String, fill: Double, today: Bool) {
        self.id = id; self.day = day; self.value = value; self.fill = fill; self.today = today
    }
}

public struct VKDayList: View {
    let title: String
    let rows: [VKDayRow]
    let hue: Color
    public init(title: String, rows: [VKDayRow], hue: Color) { self.title = title; self.rows = rows; self.hue = hue }
    public var body: some View {
        VKTintCard(hue: hue, strength: 0.16, padding: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).padding(.bottom, 8)
                ForEach(Array(rows.enumerated()), id: \.element.id) { k, r in
                    if k > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                    HStack(spacing: 12) {
                        Text(r.day).font(.subheadline.weight(r.today ? .bold : .regular)).foregroundStyle(r.today ? VK.ink : VK.ink2)
                            .frame(minWidth: 84, alignment: .leading)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(VK.track)
                                Capsule().fill(r.today ? hue : hue.opacity(0.45))
                                    .frame(width: max(r.fill > 0 ? 6 : 0, g.size.width * min(1, max(0, r.fill))))
                            }
                        }
                        .frame(height: 8)
                        Text(r.value).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                            .frame(minWidth: 60, alignment: .trailing)
                    }
                    .padding(.vertical, 11)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.day)\(r.today ? ", ma" : ""): \(r.value)")
                }
            }
        }
    }
}

/// One row of a titled list: a lit glyph, the title and its line, the value with its unit; tappable when it has an
/// action (then a chevron).
public struct VKListRow: Identifiable {
    public let id: String
    let icon: String, title: String, sub: String?, value: String?, unit: String?
    let action: (@MainActor () -> Void)?
    public init(id: String, icon: String, title: String, sub: String? = nil, value: String? = nil, unit: String? = nil,
                action: (@MainActor () -> Void)? = nil) {
        self.id = id; self.icon = icon; self.title = title; self.sub = sub; self.value = value; self.unit = unit; self.action = action
    }
}

/// A titled card of rows (the weigh-ins of a week, the goal, „how is it counted?").
public struct VKList: View {
    let title: String?
    let trailing: String?
    let rows: [VKListRow]
    let hue: Color
    public init(title: String? = nil, trailing: String? = nil, rows: [VKListRow], hue: Color) {
        self.title = title; self.trailing = trailing; self.rows = rows; self.hue = hue
    }
    public var body: some View {
        VKTintCard(hue: hue, strength: 0.16, padding: 16) {
            VStack(alignment: .leading, spacing: 0) {
                if title != nil || trailing != nil {
                    HStack {
                        if let title { Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2) }
                        Spacer(minLength: 8)
                        if let trailing { Text(trailing).font(.footnote).foregroundStyle(VK.ink3) }
                    }
                    .padding(.bottom, 6)
                }
                ForEach(Array(rows.enumerated()), id: \.element.id) { k, r in
                    if k > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                    if let action = r.action {
                        Button(action: action) { row(r) }.buttonStyle(.plain)
                    } else {
                        row(r)
                    }
                }
            }
        }
    }
    private func row(_ r: VKListRow) -> some View {
        HStack(spacing: 12) {
            VKGlyphDisc(icon: r.icon, hue: hue, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(r.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                if let sub = r.sub, !sub.isEmpty {
                    Text(sub).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            if let v = r.value {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(v).font(.headline).monospacedDigit().foregroundStyle(VK.ink)
                    if let u = r.unit { Text(u).font(.caption.weight(.semibold)).foregroundStyle(VK.ink3) }
                }
            }
            if r.action != nil {
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3)
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(r.action != nil ? .isButton : [])
    }
}

/// A block that is loading, or failed with a retry — said in words, never an invented number.
public struct VKBlockState: View {
    let title: String
    let failed: String?
    let retry: (() -> Void)?
    public init(title: String, failed: String? = nil, retry: (() -> Void)? = nil) {
        self.title = title; self.failed = failed; self.retry = retry
    }
    public var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                if let failed {
                    Text(failed).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    if let retry { VKButton("Újra", primary: false, action: retry) }
                } else {
                    HStack(spacing: 10) {
                        ProgressView().tint(VK.ink2)
                        Text("Töltöm…").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                }
            }
        }
    }
}

/// A line over time in a hue with an optional dashed target line and a "now" point; after `now` the line is the plan
/// (dashed, quieter). Labels sit under the chart where non-empty.
public struct VKPlanCurve: View {
    let values: [Double]
    let labels: [String]
    let hue: Color
    let target: Double?
    let now: Int?
    let planAfterNow: Bool
    public init(values: [Double], labels: [String], hue: Color, target: Double? = nil, now: Int? = nil, planAfterNow: Bool = false) {
        self.values = values; self.labels = labels; self.hue = hue; self.target = target; self.now = now; self.planAfterNow = planAfterNow
    }
    public var body: some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                guard values.count > 1 else { return }
                var all: [Double] = values
                if let target { all.append(target) }
                let lo: Double = all.min() ?? 0
                let hi: Double = max(all.max() ?? 1, lo + 0.5)
                let pad: Double = (hi - lo) * 0.12
                let inset: CGFloat = 8
                let span: Double = hi - lo + pad * 2
                let h: CGFloat = size.height - inset * 2
                let w: CGFloat = size.width - inset * 2
                let last: CGFloat = CGFloat(values.count - 1)
                func y(_ v: Double) -> CGFloat {
                    let f: Double = 1 - (v - lo + pad) / span
                    return inset + h * CGFloat(f)
                }
                func x(_ i: Int) -> CGFloat { inset + w * CGFloat(i) / last }
                if let target {
                    var t = Path(); t.move(to: CGPoint(x: 0, y: y(target))); t.addLine(to: CGPoint(x: size.width, y: y(target)))
                    ctx.stroke(t, with: .color(VK.ink3), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                let cut = planAfterNow ? min(max(now ?? values.count - 1, 0), values.count - 1) : values.count - 1
                let past = (0...cut).map { CGPoint(x: x($0), y: y(values[$0])) }
                if cut < values.count - 1 {
                    let plan = (cut..<values.count).map { CGPoint(x: x($0), y: y(values[$0])) }
                    ctx.stroke(vkSmoothPath(plan), with: .color(hue.opacity(0.5)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
                }
                if past.count > 1 {
                    let p = vkSmoothPath(past)
                    var fill = p
                    let end: CGFloat = past[past.count - 1].x, start: CGFloat = past[0].x
                    fill.addLine(to: CGPoint(x: end, y: size.height))
                    fill.addLine(to: CGPoint(x: start, y: size.height))
                    fill.closeSubpath()
                    ctx.fill(fill, with: .linearGradient(Gradient(colors: [hue.opacity(0.28), hue.opacity(0)]),
                                                         startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                    var glow = ctx; glow.addFilter(.blur(radius: 6))
                    glow.stroke(p, with: .color(hue.opacity(0.8)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    ctx.stroke(p, with: .color(hue), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                }
                if let n = now, values.indices.contains(n) {
                    let c = CGPoint(x: x(n), y: y(values[n]))
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(hue))
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2.2, y: c.y - 2.2, width: 4.4, height: 4.4)), with: .color(.white))
                }
            }
            if labels.contains(where: { !$0.isEmpty }) {
                HStack(spacing: 0) {
                    ForEach(labels.indices, id: \.self) { i in
                        Text(labels[i]).font(.caption2).foregroundStyle(VK.ink3).lineLimit(1).fixedSize()
                        if i < labels.count - 1 { Spacer(minLength: 0) }
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
