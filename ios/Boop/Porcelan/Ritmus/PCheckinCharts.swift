import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — the payoff's charts (the old `CheckinChartPager`'s content): a free carousel of white tiles, one
/// item each, opening on Energia; under it the items' names on one raised tray, the shown one pressed in, in Ma's hue
/// (a tap jumps there). On a page: the item's name and its week's trend, today's latest value, today's answers over
/// 06–22, the week's average dashed, and for energy Atlas's prediction. A dot is a button: it opens that check-in.
struct PCheckinCharts: View {
    let series: [ItemSeries]
    let dots: [String: [CheckinChartDot]]
    /// Atlas's predicted energy for the day, 0…1 per hour (empty = none).
    let predicted: [Double]
    let labels: [String: String]
    @Binding var selected: UUID?
    @State private var page: String? = CheckinSeries.start
    @State private var dotIn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: PC.gap) {
                    ForEach(series, id: \.key) { s in
                        PCheckinChartPage(series: s, label: labels[s.key] ?? s.key,
                                          dots: dotIn || reduceMotion ? dots[s.key] ?? [] : Array((dots[s.key] ?? []).dropLast()),
                                          predicted: s.key == "energy" ? predicted : [], selected: $selected)
                            .containerRelativeFrame(.horizontal) { w, _ in w * 0.86 }
                            .id(s.key)
                    }
                }
                .scrollTargetLayout()
                .padding(.vertical, 14)   // room for the tiles' shadows
            }
            .contentMargins(.horizontal, PC.margin, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .padding(.vertical, -14)
            .sensoryFeedback(.selection, trigger: page)
            names
        }
        .onAppear {
            if reduceMotion { dotIn = true } else { withAnimation(.spring(response: 0.55, dampingFraction: 0.55).delay(0.6)) { dotIn = true } }
        }
    }

    /// The items' names on one raised tray; the shown one pressed in.
    private var names: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(series, id: \.key) { s in
                        let on = s.key == page
                        Button { withAnimation(reduceMotion ? nil : PCMotion.component) { page = s.key } } label: {
                            Text(labels[s.key] ?? s.key).font(.system(.footnote, design: .rounded).weight(.semibold))
                                .foregroundStyle(on ? PCHue.recovery.text : PC.ink2)
                                .padding(.horizontal, 12).frame(minHeight: 34)
                                .background { if on { PCPressed(radius: 17, tint: .recovery) } }
                                .contentShape(Capsule())
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .id(s.key)
                    }
                }
                .padding(.horizontal, 6)
                .background { PCRaised(radius: PC.tileRadius) }
                .padding(.horizontal, PC.margin).padding(.vertical, 10)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .padding(.vertical, -10)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .onChange(of: page) { _, id in withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(id, anchor: .center) } }
            .onAppear { proxy.scrollTo(page, anchor: .center) }
        }
    }
}

/// One chart page: a white tile (its dots are buttons).
struct PCheckinChartPage: View {
    let series: ItemSeries
    let label: String
    let dots: [CheckinChartDot]
    let predicted: [Double]
    @Binding var selected: UUID?
    private let hue = PCHue.recovery

    var body: some View {
        PCTile(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(label.uppercased()).font(PCFont.label).tracking(1.4).foregroundStyle(hue.text)
                        Text(series.trend).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Text(series.latest.map(String.init) ?? "–").font(PCFont.number(40, .semibold, relativeTo: .largeTitle))
                        .foregroundStyle(PC.ink).contentTransition(.numericText())
                }
                .accessibilityElement(children: .combine)
                GeometryReader { g in plot(w: g.size.width, h: g.size.height) }
                    .frame(height: 160)
                HStack {
                    ForEach(["06", "10", "14", "18", "22"], id: \.self) { Text($0); if $0 != "22" { Spacer() } }
                }
                .font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink3)
                .accessibilityHidden(true)
            }
        }
    }

    private func plot(w: CGFloat, h: CGFloat) -> some View {
        let x = { (hour: Double) in CGFloat((min(22, max(6, hour)) - 6) / 16) * w }
        let y = { (v: Double) in h - CGFloat((v - 1) / 9) * h }
        return ZStack(alignment: .topLeading) {
            ForEach([1.0, 5.5, 10.0], id: \.self) { v in
                Path { p in p.move(to: CGPoint(x: 0, y: y(v))); p.addLine(to: CGPoint(x: w, y: y(v))) }
                    .stroke(PC.hairline, lineWidth: 1)
            }
            if !predicted.isEmpty {
                Path { p in
                    var started = false
                    for k in 0...32 {
                        let hour = 6 + Double(k) / 2
                        guard let f = EnergyCurveGeometry.predicted(predicted, at: hour) else { continue }
                        let pt = CGPoint(x: x(hour), y: y(1 + 9 * f))
                        if started { p.addLine(to: pt) } else { p.move(to: pt); started = true }
                    }
                }
                .stroke(hue.strong.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
                .accessibilityHidden(true)
            }
            if let avg = series.weekAverage {
                Path { p in p.move(to: CGPoint(x: 0, y: y(avg))); p.addLine(to: CGPoint(x: w, y: y(avg))) }
                    .stroke(PC.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2, 4]))
                Text("heti átlag \(String(format: "%.1f", avg).replacingOccurrences(of: ".", with: ","))")
                    .font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink3)
                    .offset(x: max(0, w - 92), y: max(0, y(avg) - 16))
            }
            Path { p in
                for (k, d) in dots.enumerated() {
                    let c = CGPoint(x: x(d.hour), y: y(Double(d.value)))
                    if k == 0 { p.move(to: c) } else { p.addLine(to: c) }
                }
            }
            .stroke(hue.strong, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            ForEach(dots) { d in
                let on = d.id == selected
                Button { withAnimation(.easeInOut(duration: 0.25)) { selected = on ? nil : d.id } } label: {
                    ZStack {
                        Circle().fill(on ? hue.text : hue.strong).frame(width: 30, height: 30)
                            .shadow(color: PC.shade(0.22), radius: 3, x: 1, y: 2)
                            .overlay(Circle().strokeBorder(PC.tile, lineWidth: on ? 3 : 2))
                        Text("\(d.value)").font(.system(.footnote, design: .rounded).weight(.bold)).foregroundStyle(PC.onAction)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .position(x: x(d.hour), y: y(Double(d.value)))
                .accessibilityLabel("\(label): \(d.value), \(String(format: "%02d:%02d", Int(d.hour), Int((d.hour - Double(Int(d.hour))) * 60)))")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
