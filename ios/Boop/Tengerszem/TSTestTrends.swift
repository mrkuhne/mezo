import SwiftUI
import BoopCore
import BoopDesign

/// The Test page's deep dive in the Tengerszem look (`mezo-r36n9.432`): the host's three metric groups
/// (Testösszetétel · Szív és légzés · Erőnlét és hőmérséklet) as folds, each value as a ridge over its usual-range
/// mist band — the same series, band, value, unit and status the old trend cards drew (`TestGroupCarousel` /
/// `VKTrendCard`). The first group is open; the folds are this view's only state.
struct TSTestTrends: View {
    let groups: [TestState.Group]
    /// Health is still being read: the open folds show fog instead of "nothing measured".
    let loading: Bool
    /// `-testScroll comp|heart|other` opens that fold too.
    var focus: String? = nil

    /// Folds whose state differs from the default (the first open, the rest closed).
    @State private var toggled: Set<String> = []
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSPanel("Hosszú távon") {
                Text("Minden értéket a saját szokásodhoz mérek: a görbék mögötti halvány sáv a szokásos tartományod.")
                    .font(TSType.label).foregroundStyle(TS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(groups.enumerated()), id: \.element.id) { i, g in
                group(g, open: isOpen(g.id, first: i == 0))
                    .id(g.id)
            }
        }
        .onAppear {
            if let focus, let i = groups.firstIndex(where: { $0.id == focus }), i > 0 { toggled.insert(focus) }
        }
    }

    /// One metric group as a glass panel whose small caps title is the fold's button.
    private func group(_ g: TestState.Group, open: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                withAnimation(still ? nil : TSMotion.component) { open.wrappedValue.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(g.title).tsPanelTitle().multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3)
                        .rotationEffect(.degrees(open.wrappedValue ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: TS.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle(tick: false))
            .accessibilityLabel(g.title)
            .accessibilityValue(open.wrappedValue ? "nyitva" : "zárva")
            .accessibilityHint(open.wrappedValue ? "Összecsukja" : "Kinyitja")
            .accessibilityAddTraits(.isHeader)
            if open.wrappedValue { groupBody(g) }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rCard, style: .continuous), .pane)
    }

    private func isOpen(_ id: String, first: Bool) -> Binding<Bool> {
        Binding(get: { first != toggled.contains(id) },
                set: { open in if open == first { toggled.remove(id) } else { toggled.insert(id) } })
    }

    @ViewBuilder private func groupBody(_ g: TestState.Group) -> some View {
        if loading {
            TSSkeleton(g.title) {
                VStack(alignment: .leading, spacing: 12) {
                    TSBone(180, height: 16)
                    TSBone(110, height: 12)
                    TSBone(height: 76, radius: 12)
                }
            }
        } else if g.metrics.contains(where: \.measured) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(g.metrics) { m in metric(m) }
            }
        } else {
            // the group's own quiet sentence, as the old one-line card said it
            TSEmpty("Még nincs mérés", line: g.empty)
        }
    }

    // MARK: one value: the reading, its status, the ridge and its band

    private func metric(_ m: TestState.Metric) -> some View {
        let values = m.series
        let enough = values.compactMap { $0 }.count > 1
        let last = values.lastIndex(where: { $0 != nil })
        return VStack(alignment: .leading, spacing: 10) {
            figures(m)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(m, enough: enough))
            if enough {
                TSRidge(values, tint: TS.rose, band: m.band, highlight: last, height: 76,
                        valueText: { i in values[i].map { "\(Self.fmt($0, m)) \(m.unit)" } ?? "" })
                    .accessibilityHidden(true)
                if let b = m.band { bandKey(b, m).accessibilityHidden(true) }
            } else {
                Text("Még nincs elég adat").font(TSType.small).foregroundStyle(TS.ink2)
                    .accessibilityHidden(true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
    }

    private func figures(_ m: TestState.Metric) -> some View {
        let ax = typeSize.isAccessibilitySize
        let layout = ax ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: m.icon.replacingOccurrences(of: ".fill", with: ""))
                    .font(TSType.body).foregroundStyle(TS.blushText)
                    .frame(width: 38, height: 38)
                    .background { TSPebble(seed: m.id.count).fill(TS.blush.opacity(0.30)) }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                VStack(alignment: .leading, spacing: 4) {
                    Text(m.title).font(TSType.labelStrong).foregroundStyle(TS.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let st = m.status { TSTestStatus(status: st) }
                }
            }
            if !ax { Spacer(minLength: 8) }
            if let v = m.value {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(v).font(TSType.numberS).foregroundStyle(TS.ink).contentTransition(.numericText())
                    Text(m.unit).font(TSType.small).foregroundStyle(TS.ink2)
                }
            } else {
                Text("Nincs mai adat").font(TSType.label).foregroundStyle(TS.ink2)
            }
        }
    }

    private func bandKey(_ b: ClosedRange<Double>, _ m: TestState.Metric) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(TS.rose.opacity(0.22))
                .frame(width: 16, height: 8)
            Text("szokásos sáv: \(Self.fmt(b.lowerBound, m)) – \(Self.fmt(b.upperBound, m)) \(m.unit)")
                .font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The old card's spoken line, plus the band it is judged against.
    private func spoken(_ m: TestState.Metric, enough: Bool) -> String {
        var s = m.accessibility
        if let b = m.band { s += ". Szokásos sáv: \(Self.fmt(b.lowerBound, m)) – \(Self.fmt(b.upperBound, m)) \(m.unit)" }
        if !enough { s += ". Még nincs elég adat a görbéhez" }
        return s
    }

    /// A series value written the way the host wrote the shown value: signed for a deviation (wrist temperature
    /// against your median), one Hungarian decimal where the value has one, whole numbers otherwise.
    static func fmt(_ v: Double, _ m: TestState.Metric) -> String {
        if let s = m.value, let c = s.first, "+−±".contains(c) { return testSigned(v) }
        let decimal = m.value.map { $0.contains(",") }
            ?? m.series.contains { x in x.map { $0 != $0.rounded() } ?? false }
        return decimal ? testNum(v) : "\(Int(v.rounded()))"
    }
}
