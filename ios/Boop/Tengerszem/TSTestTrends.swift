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
        VStack(alignment: .leading, spacing: TS.stack) {
            Button {
                withAnimation(still ? nil : TSMotion.component) { open.wrappedValue.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(g.title).tsPanelTitle().multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: open.wrappedValue ? "minus" : "plus").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3).accessibilityHidden(true)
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
        .padding(TS.pad)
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
            VStack(alignment: .leading, spacing: TS.stack) {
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
        return VStack(alignment: .leading, spacing: TS.stack) {
            figures(m)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(m, enough: enough))
            if enough {
                TSRidge(values, tint: TSDirection(good: TSDirection.isGood(m.status)).tint(neutral: TS.dusk), band: m.band, highlight: last, height: 76,
                        valueText: { i in values[i].map { "\(Self.fmt($0, m)) \(m.unit)" } ?? "" })
                    .accessibilityHidden(true)
            } else {
                // not enough for a curve: a quiet dashed line, the words are in the spoken label
                Image(systemName: "ellipsis").font(TSType.body).foregroundStyle(TS.ink3)
                    .frame(maxWidth: .infinity, minHeight: TS.touch / 2).accessibilityHidden(true)
            }
        }
        .padding(TS.pad)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
    }

    private func figures(_ m: TestState.Metric) -> some View {
        let ax = typeSize.isAccessibilitySize
        let worse = m.status?.icon == "exclamationmark.circle.fill"
        let dir = TSDirection(good: TSDirection.isGood(m.status))
        let layout = ax ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return layout {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: m.icon.replacingOccurrences(of: ".fill", with: ""))
                    .font(TSType.body).foregroundStyle(dir == .neutral ? TS.ink2 : dir.text)
                    .frame(width: 38, height: 38)
                    .background { TSPebble(seed: m.id.count).fill(dir == .neutral ? TS.track : dir.fill.opacity(worse ? 0.4 : 0.22)) }
                    .overlay { if worse { TSPebble(seed: m.id.count).stroke(TS.rose, lineWidth: 1.5) } }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                VStack(alignment: .leading, spacing: 4) {
                    Text(m.title).font(TSType.labelStrong).foregroundStyle(TS.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !ax { Spacer(minLength: 8) }
            if let v = m.value {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(v).font(TSType.numberS).foregroundStyle(dir.text).contentTransition(.numericText())
                    Text(m.unit).font(TSType.small).foregroundStyle(TS.ink2)
                }
            } else {
                Text("–").font(TSType.numberS).foregroundStyle(TS.ink2)
            }
        }
    }

    /// The old card's spoken line, plus the band it is judged against.
    private func spoken(_ m: TestState.Metric, enough: Bool) -> String {
        var s = m.accessibility
        if let b = m.band { s += ". Szokásos sáv: \(Self.fmt(b.lowerBound, m)) – \(Self.fmt(b.upperBound, m)) \(m.unit)" }
        if let st = m.status { s += ". " + st.text }
        if m.value == nil { s += ". Nincs mai adat" }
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
