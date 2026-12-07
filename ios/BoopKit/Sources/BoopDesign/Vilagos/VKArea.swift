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
            let H = g.size.height - 40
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
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(i < labels.count ? labels[i] : ""): \(label(values[i]))")
                    }
                }
                if let average {
                    let y = 20 + H * (1 - average / top)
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
    let value: String?, unit: String, label: String, trend: Int, hot: Bool
    /// `trend`: 1 up (better), −1 down (worse), 0 none. `hot`: the row's main number, in the hue.
    public init(value: String?, unit: String = "", label: String, trend: Int = 0, hot: Bool = false) {
        self.value = value; self.unit = unit; self.label = label; self.trend = trend; self.hot = hot
    }
}

/// Up to three numbers side by side in one card, thin rules between them.
public struct VKStatRow: View {
    let stats: [VKStat]
    let hue: Color
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ stats: [VKStat], hue: Color) { self.stats = stats; self.hue = hue }
    public var body: some View {
        VKCard(padding: 16) {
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
                                    .foregroundStyle(s.trend > 0 ? VK.better : VK.worse)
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
        VKCard(padding: 16) {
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
