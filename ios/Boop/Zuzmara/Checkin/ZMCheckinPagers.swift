import SwiftUI
import BoopCore
import BoopDesign

// The payoff's lower half in Atlas · Zúzmara: the chart pager (two tones: glacier for the answers, steel for the
// predictions and averages), one check-in's detail, and the info pager with „Amit most kiszámoltunk" as boxed numbers.
// Same data and behaviour as `CheckinChartPager` / `CheckinInfoPager` / `VKCheckInDetail`.

// MARK: - the chart pager

struct ZMCheckinChartPager: View {
    let series: [ItemSeries]
    let dots: [String: [CheckinChartDot]]
    /// Atlas's predicted energy for the day, 0…1 per hour (empty = none).
    let predicted: [Double]
    let labels: [String: String]
    @Binding var selected: UUID?
    @State private var page: String? = CheckinSeries.start
    @State private var dotIn = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 10) {
                    ForEach(series, id: \.key) { s in
                        ZMCheckinChartPage(series: s, label: labels[s.key] ?? s.key,
                                           dots: dotIn ? dots[s.key] ?? [] : Array((dots[s.key] ?? []).dropLast()),
                                           predicted: s.key == "energy" ? predicted : [], selected: $selected)
                            .containerRelativeFrame(.horizontal) { w, _ in w * 0.86 }
                            .scrollTransition(.interactive, axis: .horizontal) { c, phase in
                                c.opacity(phase.isIdentity ? 1 : 0.4).scaleEffect(phase.isIdentity ? 1 : 0.94)
                            }
                            .id(s.key)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .frame(height: 316)
            nameStrip
        }
        .onAppear {
            if reduce { dotIn = true } else { withAnimation(.spring(response: 0.55, dampingFraction: 0.7).delay(0.6)) { dotIn = true } }
        }
    }

    private var nameStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 18) {
                    ForEach(series, id: \.key) { s in
                        Button { withAnimation(ZMMotion.component) { page = s.key } } label: {
                            Text(labels[s.key] ?? s.key).font(.footnote.weight(s.key == page ? .bold : .medium))
                                .foregroundStyle(s.key == page ? ZM.glacier : ZM.ink3)
                                .frame(minHeight: 44).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(s.key == page ? .isSelected : [])
                        .id(s.key)
                    }
                }
                .padding(.horizontal, 28)
            }
            .scrollIndicators(.hidden)
            .onChange(of: page) { _, id in withAnimation { proxy.scrollTo(id, anchor: .center) } }
            .onAppear { proxy.scrollTo(page, anchor: .center) }
        }
    }
}

private struct ZMCheckinChartPage: View {
    let series: ItemSeries
    let label: String
    let dots: [CheckinChartDot]
    let predicted: [Double]
    @Binding var selected: UUID?

    var body: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        ZMLabel(label, ink: .accent)
                        Text(series.trend).font(.subheadline).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    ZMNumeral(series.latest.map(String.init) ?? "–", size: 44)
                }
                .accessibilityElement(children: .combine)
                GeometryReader { g in plot(w: g.size.width, h: g.size.height) }
                    .frame(height: 170)
                HStack {
                    ForEach(["06", "10", "14", "18", "22"], id: \.self) { Text($0); if $0 != "22" { Spacer() } }
                }
                .font(.caption2).foregroundStyle(ZM.ink3)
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
                    .stroke(ZM.hairline, lineWidth: 1)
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
                .stroke(ZM.steel, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
                .accessibilityHidden(true)
            }
            if let avg = series.weekAverage {
                Path { p in p.move(to: CGPoint(x: 0, y: y(avg))); p.addLine(to: CGPoint(x: w, y: y(avg))) }
                    .stroke(ZM.steel.opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: [2, 4]))
                Text("heti átlag \(String(format: "%.1f", avg).replacingOccurrences(of: ".", with: ","))")
                    .font(.caption2).foregroundStyle(ZM.ink3)
                    .offset(x: max(0, w - 92), y: max(0, y(avg) - 16))
            }
            Path { p in
                for (k, d) in dots.enumerated() {
                    let c = CGPoint(x: x(d.hour), y: y(Double(d.value)))
                    if k == 0 { p.move(to: c) } else { p.addLine(to: c) }
                }
            }
            .stroke(ZM.glacier, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            ForEach(dots) { d in
                let on = d.id == selected
                Button { withAnimation(ZMMotion.component) { selected = on ? nil : d.id } } label: {
                    ZStack {
                        Circle().fill(on ? ZM.glacier : ZM.milk).frame(width: 28, height: 28)
                            .overlay(Circle().strokeBorder(ZM.glacier, lineWidth: 2))
                        Text("\(d.value)").font(.footnote.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(on ? ZM.onSlate : ZM.ink)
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

// MARK: - one check-in's detail

/// A check-in's answers in three columns, the optional sentence, then „Az órád ekkor": pulzus · HRV · lépés · alvás.
struct ZMCheckinDetail: View {
    let heading: String
    let pending: Bool
    let answers: [CheckInDetailAnswer]
    let note: String?
    let snapshot: CheckInSnapshotFigures

    var body: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    ZMLabel(heading, ink: .secondary)
                    Spacer(minLength: 0)
                    if pending { Text("még a telefonon").font(.footnote).foregroundStyle(ZM.ink3) }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: 3), alignment: .leading, spacing: 12) {
                    ForEach(answers.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(answers[i].value ?? "—").font(.system(.title2, weight: .light).monospacedDigit()).foregroundStyle(ZM.ink)
                            Text(answers[i].label).font(.footnote).foregroundStyle(ZM.ink3).lineLimit(1).minimumScaleFactor(0.8)
                            if let detail = answers[i].detail {
                                Text(detail).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let note, !note.isEmpty {
                    Text("„\(note)”").font(.zmVoice).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
                }
                Rectangle().fill(ZM.hairline).frame(height: 1)
                ZMLabel("Az órád ekkor", ink: .secondary)
                HStack(alignment: .top, spacing: 0) {
                    cell(.heart, snapshot.hr.map(String.init) ?? "—", "pulzus")
                    cell(.pulse, snapshot.hrv.map { String(Int($0.rounded())) } ?? "—", Self.hrvLabel(hrv: snapshot.hrv, usual: snapshot.hrvUsual))
                    cell(.steps, snapshot.steps ?? "—", "lépés")
                    cell(.sleep, Self.sleep(snapshot.sleepMinutes), "alvás")
                }
            }
        }
    }

    private func cell(_ glyph: ZMGlyph, _ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                ZMGlyphView(glyph, size: 14, weight: 1.5).foregroundStyle(ZM.glacier)
                Text(value).font(.body.weight(.medium)).monospacedDigit().foregroundStyle(ZM.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            Text(label).font(.caption).foregroundStyle(ZM.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    static func hrvLabel(hrv: Double?, usual: Double?) -> String {
        if let hrv, let usual, hrv < usual { return "HRV · lejjebb" }
        return "HRV"
    }

    static func sleep(_ minutes: Int?) -> String {
        guard let minutes else { return "—" }
        return "\(minutes / 60)ó \(minutes % 60)p"
    }
}

// MARK: - the info pager

struct ZMCheckinInfoPager: View {
    let cards: [CheckinSummaryModel.InfoCard]
    let choosing: Bool
    let deciding: Set<String>
    let chooseLighter: (Bool) -> Void
    let acceptProposal: (KapacitasProposal) -> Void
    let declineProposal: (KapacitasProposal) -> Void
    @State private var page: String?

    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 10) {
                    ForEach(cards) { card in
                        ZMTile(.milk, padding: 18) { content(card) }
                            .containerRelativeFrame(.horizontal) { w, _ in w * 0.86 }
                            .scrollTransition(.interactive, axis: .horizontal) { c, phase in
                                c.opacity(phase.isIdentity ? 1 : 0.4).scaleEffect(phase.isIdentity ? 1 : 0.94)
                            }
                            .id(card.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .frame(minHeight: 250)
            if cards.count > 1 {
                HStack(spacing: 6) {
                    ForEach(cards) { card in
                        let on = card.id == (page ?? cards.first?.id)
                        Capsule().fill(on ? ZM.ink : ZM.frost).frame(width: on ? 20 : 7, height: 7)
                    }
                }
                .animation(ZMMotion.component, value: page)
                .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder private func content(_ card: CheckinSummaryModel.InfoCard) -> some View {
        switch card {
        case .computed(let rows): computed(rows)
        case .learning(let l): learning(l)
        case .suggestion(let s): suggestion(s)
        }
    }

    private func head(_ title: String) -> some View {
        ZMLabel(title, ink: .accent).accessibilityAddTraits(.isHeader)
    }

    /// „Amit most kiszámoltunk": each figure in a thin-framed box (the reference's boxed list).
    private func computed(_ rows: [CheckinSummaryModel.StatRow]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            head("Amit most kiszámoltunk")
            ForEach(rows) { row in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                        Text(row.note).font(.caption).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    ZMCheckinBoxed(text: row.value, tint: tint(row.tone))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Two tones only: glacier, and the warm note for the load frame.
    private func tint(_ tone: CheckinSummaryModel.StatRow.Tone) -> Color? {
        switch tone {
        case .terheles: ZM.watch
        case .forma: ZM.good
        case .item: nil
        }
    }

    private func learning(_ l: LearningCard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            head("Atlas tanul rólad")
            Text(l.title).font(.system(.title3, weight: .semibold)).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(ZM.sunk)
                    Capsule().fill(ZM.glacier)
                        .frame(width: g.size.width * CGFloat(l.done) / CGFloat(max(1, l.needed)))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
            Text("\(l.done) / \(l.needed) nap").font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
            Text("Még \(l.needed - l.done) nap, és megmondom.").font(.subheadline).foregroundStyle(ZM.ink2)
        }
    }

    @ViewBuilder private func suggestion(_ s: CheckinSuggestion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            head("Javaslat")
            switch s {
            case .lighten(let reasons):
                Text("Könnyebb edzés ma").font(.system(.title3, weight: .semibold)).foregroundStyle(ZM.ink)
                Text(Self.lightenWhy(reasons)).font(.subheadline).foregroundStyle(ZM.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    ZMCheckinButton(title: "Marad", primary: false, width: 110) { chooseLighter(false) }
                    ZMCheckinButton(title: "Kérem") { chooseLighter(true) }
                }
                .disabled(choosing)
            case .capacity(let p):
                Text(p.title).font(.system(.title3, weight: .semibold)).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
                Text(p.why.first ?? p.move).font(.subheadline).foregroundStyle(ZM.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    ZMCheckinButton(title: "Hagyjuk", primary: false, width: 110) { declineProposal(p) }
                    ZMCheckinButton(title: p.isCalendarTodo ? "Felírom" : "Jóváhagyom") { acceptProposal(p) }
                }
                .disabled(deciding.contains(p.id))
            }
        }
    }

    /// The classic card's sentence (its words are Boop's; the Zúzmara look says Atlas).
    static func lightenWhy(_ reasons: [ReadinessLite.Reason]) -> String { CheckinInfoPager.lightenWhy(reasons) }
}
