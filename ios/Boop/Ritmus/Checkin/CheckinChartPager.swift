import SwiftUI
import BoopCore
import BoopDesign

/// One answer of the day on a chart page; tap → the check-in's detail.
struct CheckinChartDot: Identifiable, Equatable {
    let id: UUID
    let hour: Double
    let value: Int
}

/// The summary's charts (mezo-r36n9.340 spec §5.7): a screen-to-screen pager, no card — Hangulat · Feszültség ·
/// **Energia (opens here)** · Fejtisztaság · …; each page ~84 % wide, the neighbours peeking faintly; a name strip under
/// it (the current one lit, tap to jump).
struct CheckinChartPager: View {
    let series: [ItemSeries]
    let dots: [String: [CheckinChartDot]]
    /// Boop's predicted energy for the day, 0…1 per hour (empty = none).
    let predicted: [Double]
    let labels: [String: String]
    @Binding var selected: UUID?
    @State private var page: String? = CheckinSeries.start
    @State private var dotIn = false

    var body: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(series, id: \.key) { s in
                        CheckinChartPage(series: s, label: labels[s.key] ?? s.key, look: CheckinPalette.look(s.key),
                                         dots: dotIn ? dots[s.key] ?? [] : Array((dots[s.key] ?? []).dropLast()),
                                         predicted: s.key == "energy" ? predicted : [], selected: $selected)
                            .containerRelativeFrame(.horizontal) { w, _ in w * 0.84 }
                            .scrollTransition(.interactive, axis: .horizontal) { c, phase in
                                c.opacity(phase.isIdentity ? 1 : 0.32).scaleEffect(phase.isIdentity ? 1 : 0.9)
                            }
                            .id(s.key)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 32, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .frame(height: 300)
            nameStrip
        }
        .onAppear { withAnimation(.spring(response: 0.55, dampingFraction: 0.55).delay(0.6)) { dotIn = true } }
    }

    private var nameStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 18) {
                    ForEach(series, id: \.key) { s in
                        Button { withAnimation { page = s.key } } label: {
                            Text(labels[s.key] ?? s.key).font(.footnote.weight(s.key == page ? .bold : .medium))
                                .foregroundStyle(s.key == page ? CheckinPalette.look(s.key).strong : VK.ink3)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(s.key == page ? .isSelected : [])
                        .id(s.key)
                    }
                }
                .padding(.horizontal, 40)
            }
            .scrollIndicators(.hidden)
            .onChange(of: page) { _, id in withAnimation { proxy.scrollTo(id, anchor: .center) } }
            .onAppear { proxy.scrollTo(page, anchor: .center) }
        }
    }
}

/// One page: the item's own glow on the ground, today's latest value big, today's answers over 06–22, the week's
/// average dashed (energy also draws Boop's prediction).
struct CheckinChartPage: View {
    let series: ItemSeries
    let label: String
    let look: CheckinLook
    let dots: [CheckinChartDot]
    let predicted: [Double]
    @Binding var selected: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label.uppercased()).font(.caption.weight(.semibold)).tracking(1.2).foregroundStyle(look.strong)
                    Text(series.trend).font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer()
                Text(series.latest.map(String.init) ?? "–").font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(VK.ink).contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            GeometryReader { g in plot(w: g.size.width, h: g.size.height) }
                .frame(height: 170)
            HStack {
                ForEach(["06", "10", "14", "18", "22"], id: \.self) { Text($0); if $0 != "22" { Spacer() } }
            }
            .font(.caption2).foregroundStyle(VK.ink3)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background {
            RadialGradient(colors: [look.strong.opacity(0.22), .clear], center: .top, startRadius: 0, endRadius: 220)
                .blur(radius: 6)
        }
    }

    private func plot(w: CGFloat, h: CGFloat) -> some View {
        let x = { (hour: Double) in CGFloat((min(22, max(6, hour)) - 6) / 16) * w }
        let y = { (v: Double) in h - CGFloat((v - 1) / 9) * h }
        return ZStack(alignment: .topLeading) {
            ForEach([1.0, 5.5, 10.0], id: \.self) { v in
                Path { p in p.move(to: CGPoint(x: 0, y: y(v))); p.addLine(to: CGPoint(x: w, y: y(v))) }
                    .stroke(VK.hairline, lineWidth: 1)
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
                .stroke(look.strong.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
                .accessibilityHidden(true)
            }
            if let avg = series.weekAverage {
                Path { p in p.move(to: CGPoint(x: 0, y: y(avg))); p.addLine(to: CGPoint(x: w, y: y(avg))) }
                    .stroke(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2, 4]))
                Text("heti átlag \(String(format: "%.1f", avg).replacingOccurrences(of: ".", with: ","))")
                    .font(.caption2).foregroundStyle(VK.ink3)
                    .offset(x: max(0, w - 92), y: max(0, y(avg) - 16))
            }
            Path { p in
                for (k, d) in dots.enumerated() {
                    let c = CGPoint(x: x(d.hour), y: y(Double(d.value)))
                    if k == 0 { p.move(to: c) } else { p.addLine(to: c) }
                }
            }
            .stroke(LinearGradient(colors: [look.light, look.strong], startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            ForEach(dots) { d in
                Button { withAnimation(.easeInOut(duration: 0.25)) { selected = selected == d.id ? nil : d.id } } label: {
                    ZStack {
                        Circle().fill(look.strong).frame(width: 30, height: 30)
                            .shadow(color: look.strong.opacity(0.7), radius: d.id == selected ? 12 : 8)
                            .overlay(Circle().strokeBorder(.white.opacity(d.id == selected ? 0.9 : 0), lineWidth: 2))
                        Text("\(d.value)").font(.footnote.weight(.bold)).foregroundStyle(.white)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .position(x: x(d.hour), y: y(Double(d.value)))
                .accessibilityLabel("\(label): \(d.value), \(String(format: "%02d:%02d", Int(d.hour), Int((d.hour - Double(Int(d.hour))) * 60)))")
                .accessibilityAddTraits(d.id == selected ? .isSelected : [])
            }
        }
    }
}
