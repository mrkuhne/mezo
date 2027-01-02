import SwiftUI
import BoopCore
import BoopDesign

/// **One quality factor in Porcelán** (row 12, `mezo-r36n9.421.17`): the same inputs, words and routes as
/// `KajaFactorPage` — every factor to switch to, the factor on the days up to the shown one (a tapped day moves the
/// page to it), its points against its most, the meals that gave or took them, how to do better, and what it measures.
/// Pushed under the Étel page or one of its reading pages, so it draws its own way back.
struct PEtelFactorPage: View {
    let factor: KVFactor
    let model: KVModel
    var days: [String] = []
    var week: [String: [KVFactor]] = [:]
    var dayMeals: [String: [KVMeal]] = [:]
    var onSwitch: (KVFactor) -> Void = { _ in }
    var onMore: () -> Void = {}
    let onClose: () -> Void
    let onMeal: (UUID) -> Void

    /// The tapped day on the strip (nil = the day the Étel page shows); the detail below follows it.
    @State private var picked: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var day: String { picked ?? model.date }
    private var isShownDay: Bool { day == model.date }
    /// This factor on the picked day: the page's own on the shown day, otherwise the loaded day's (missing = no data).
    private var cur: KVFactor {
        if isShownDay { return factor }
        return week[day]?.first { $0.key == factor.key } ?? KVFactor(missing: factor.key)
    }
    private var dayLabel: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let o = DateFormatter(); o.locale = Locale(identifier: "hu_HU"); o.dateFormat = "MMM d., EEEE"
        return f.date(from: day).map { o.string(from: $0) } ?? day
    }
    private var copy: KVFactorCopy { KVFactorCopy.of(factor.key, isLimit: factor.isLimit) }
    private var meals: [KVMeal] {
        let pool = isShownDay ? model.meals : (dayMeals[day] ?? [])
        return cur.mealIds.compactMap { id in pool.first { $0.id == id } }
    }
    private var fraction: Double { cur.max > 0 ? min(abs(cur.points) / cur.max, 1) : 0 }
    /// The factor's mark, as on its row of the Étel page (`PEtelFactorRow`): a take in red, a limit kept quiet, a gift teal.
    private var mark: PCHue { cur.points < 0 ? .petelAlert : (factor.isLimit ? .neutral : .recovery) }
    private var anim: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.25) }

    var body: some View {
        PEtelBackPage(title: factor.name, scene: "alma", onClose: onClose) {
            PEtelFactorPicker(factors: KVFactor.all(model.factors), selected: factor.key, onPick: onSwitch)
                .padding(.horizontal, -PC.margin)
            PEtelFactorStrip(factor: factor, days: days, week: week, shown: model.date, selected: day, onMore: onMore,
                             onPick: { d in withAnimation(anim) { picked = d == model.date ? nil : d } })
                .padding(.horizontal, -PC.margin)
            VStack(alignment: .leading, spacing: 12) {
                if !isShownDay {
                    HStack(spacing: 10) {
                        Text(dayLabel).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                        Spacer(minLength: 8)
                        PCRoundButton("arrow.uturn.backward", label: "Vissza a naphoz", size: 40) {
                            withAnimation(anim) { picked = nil }
                        }
                    }
                }
                head
            }
            if !meals.isEmpty { mealGroup }
            tips
            about
        }
    }

    // MARK: The factor on the day

    private var head: some View {
        PEtelWhyHead(value: cur.hasData ? fraction * 100 : nil, hue: mark, tint: .food,
                     valueText: cur.hasData ? KVFactorRow(factor: cur).signed : "–", unit: "pont",
                     word: cur.note,
                     sentence: !cur.hasData ? "Ha rögzítesz hozzá ételt vagy adatot, beleszámít a napba."
                        : factor.isLimit ? "Legfeljebb \(Int(cur.max.rounded())) pontot vonhat le."
                                         : "Legfeljebb \(Int(cur.max.rounded())) pontot adhat.",
                     name: factor.name)
    }

    // MARK: The meals that moved it

    private var mealGroup: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard(factor.isLimit ? (isShownDay ? "Ami ma lehúzta" : "Ami aznap lehúzta")
                                       : (isShownDay ? "Ami ma adta" : "Ami aznap adta"), icon: "fork.knife", hue: .food) {
                ForEach(Array(meals.enumerated()), id: \.element.id) { i, m in
                    if i > 0 { PCRule(inset: 56) }
                    Button { onMeal(m.id) } label: {
                        PCShelfRow(symbol: m.icon, hue: .food, title: m.name, line: "\(KVModel.time(m.hour)) · \(m.kcal) kcal", opens: true)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(m.name), \(KVModel.time(m.hour))")
                            .accessibilityHint("Megnyitja az étkezést")
                            .accessibilityAddTraits(.isButton)
                    }
                    .buttonStyle(PCPress())
                }
            }
        }
    }

    // MARK: How to do better, and what it measures

    private var tips: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard(factor.isLimit ? "Hogyan kerüld" : "Hogyan javíts rajta", icon: "checklist", hue: .food, pressed: true, inset: true) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(copy.tips, id: \.self) { t in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Circle().fill(PCHue.food.strong).frame(width: 7, height: 7)
                                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                                .accessibilityHidden(true)
                            Text(t).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 10) {
            PCGroupHead("Mit mér és miért")
            Text(copy.what).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
            if !copy.why.isEmpty {
                Text(copy.why).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                PCSymbol("info.circle").accessibilityHidden(true)
                Text("Forrás: az ételeid összetevői · európai táplálkozási ajánlás")
            }
            .font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
    }
}

// MARK: - Every factor to switch to

/// Every factor as a raised disc with its clay icon; the one shown is pressed into the table in the Étel hue with its
/// name, as the chosen page is in the bottom menu. A tap switches the page to that factor.
struct PEtelFactorPicker: View {
    let factors: [KVFactor]
    let selected: String
    let onPick: (KVFactor) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(factors) { f in
                        let on = f.key == selected
                        Button { onPick(f) } label: {
                            HStack(spacing: 6) {
                                PCSymbol(f.icon, size: 19).foregroundStyle(on ? PCHue.food.text : PC.ink2)
                                    .frame(width: 30, height: 30)
                                if on {
                                    Text(f.name).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.leading, 8).padding(.trailing, on ? 16 : 8).frame(height: 46)
                            .background { if on { PCPressed(radius: 23, tint: .food) } else { PCRaised(radius: 23) } }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(PCPress())
                        .id(f.key)
                        .accessibilityLabel(f.name)
                        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.horizontal, PC.margin).padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
            .onChange(of: selected) { _, k in withAnimation(.smooth) { proxy.scrollTo(k, anchor: .center) } }
        }
    }
}

// MARK: - The factor on the days up to the shown one

/// The chosen factor on each loaded day: a drawn column per day (its points against that day's most), the points above
/// it, the weekday and the date under it; the picked day's date is pressed in, in the Étel hue. No card: the strip
/// runs to both screen edges, the seven clear days in the middle, the neighbours fading to show it scrolls. It opens on
/// the shown day and loads older days as it nears the start — the old chart's behaviour (`KVFactorWeekChart`), its
/// numbers from the shared `KVFactorWeek`.
struct PEtelFactorStrip: View {
    let factor: KVFactor
    let days: [String]
    let week: [String: [KVFactor]]
    let shown: String
    var selected: String? = nil
    var onMore: () -> Void = {}
    var onPick: (String) -> Void = { _ in }
    @State private var lead: String?
    @State private var keep: String?

    /// The strip's head: which days it shows, and their average.
    @ViewBuilder private func head(_ title: String, _ avg: Double?) -> some View {
        Text(title).font(PCFont.group).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        if let avg {
            Text(KVFactorWeek.averageText(avg)).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .monospacedDigit().foregroundStyle(PC.ink3).lineLimit(1).fixedSize()
                .contentTransition(.numericText())
        }
    }

    var body: some View {
        let rows = KVFactorWeek.rows(days: days, week: week, key: factor.key)
        let loaded = !days.isEmpty && rows.contains { week[$0.id] != nil }
        let start = lead.flatMap { id in rows.firstIndex { $0.id == id } } ?? max(rows.count - 7, 0)
        let visible = rows.isEmpty ? [] : Array(rows[start..<min(start + 7, rows.count)])
        let avg = KVFactorWeek.average(visible)
        let title = KVFactorWeek.rangeTitle(visible, newest: days.last)
        VStack(alignment: .leading, spacing: 10) {
            // side by side; under each other where the two do not fit (large text)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) { head(title, avg) }
                VStack(alignment: .leading, spacing: 4) { head(title, avg) }
            }
            .padding(.horizontal, PC.margin)
            GeometryReader { geo in
                let w = geo.size.width / 9
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .bottom, spacing: 0) {
                        ForEach(rows) { d in
                            Button { onPick(d.id) } label: {
                                column(d, isShown: d.id == shown, isPicked: d.id == (selected ?? shown))
                                    .padding(.horizontal, 5).frame(width: w).contentShape(Rectangle())
                            }
                            .buttonStyle(PCPress())
                            .id(d.id)
                            .onAppear {
                                guard d.id == rows.first?.id, days.count < 63, keep == nil else { return }
                                keep = lead ?? rows[max(rows.count - 7, 0)].id
                                onMore()
                            }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, w, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $lead.hapticPage(.step), anchor: .leading)
                .defaultScrollAnchor(.trailing)
                .scrollIndicators(.hidden)
                // The strip opens on the last seven days: named here, so that his first swipe is felt too.
                .onAppear { if lead == nil, rows.count > 7 { lead = rows[rows.count - 7].id } }
                // Older days arrive at the front: hold the strip on the day it showed, then allow the next load.
                .onChange(of: days.first) {
                    guard let k = keep else { return }
                    lead = k
                    Task { try? await Task.sleep(for: .milliseconds(400)); keep = nil }
                }
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black.opacity(0.3), location: 0.07),
                                             .init(color: .black, location: 1.0 / 9 + 0.02), .init(color: .black, location: 8.0 / 9 - 0.02),
                                             .init(color: .black.opacity(0.3), location: 0.93), .init(color: .clear, location: 1)],
                                     startPoint: .leading, endPoint: .trailing))
                .overlay {
                    if !loaded {
                        HStack(alignment: .bottom, spacing: 14) {
                            ForEach([90, 130, 110, 160, 120, 150, 100], id: \.self) { PCBone(height: CGFloat($0), radius: 12) }
                        }
                        .padding(.horizontal, 28)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Töltöm a napokat")
                    }
                }
            }
            .frame(height: 236)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(KVFactorWeek.spoken(visible, title: title))
        .accessibilityHint("Húzd jobbra vagy balra a korábbi napokért")
    }

    private func column(_ d: KVFactorWeek.Day, isShown: Bool, isPicked: Bool) -> some View {
        let v = d.value
        let frac = v.map { $0.max > 0 ? min(abs($0.points) / $0.max, 1) : 0 } ?? 0
        let bad = factor.isLimit && (v?.points ?? 0) < 0
        let hue: PCHue = bad ? .petelAlert : (factor.isLimit ? .neutral : .recovery)
        return VStack(spacing: 6) {
            Text(KVFactorWeek.text(v)).font(PCFont.number(13, .semibold, relativeTo: .caption))
                .foregroundStyle(v == nil ? PC.ink3 : (bad ? PC.worse : ((v?.points ?? 0) > 0 ? PC.better : PC.ink2)))
                .lineLimit(1).minimumScaleFactor(0.7)
            GeometryReader { g in
                ZStack(alignment: .bottom) {
                    Capsule().fill(PC.ink3.opacity(0.14))
                    if v != nil {
                        // a plain fill: the bar's height animates, and a gradient never fills a shape that changes size
                        Capsule().fill(hue.strong)
                            .frame(height: max(g.size.height * frac, frac > 0 ? 10 : 0))
                    }
                }
            }
            .frame(width: 14)
            .frame(maxHeight: .infinity)
            Text(d.label).font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(isPicked || isShown ? PC.ink : PC.ink3)
            Text(d.number).font(.system(.footnote, design: .rounded).weight(isPicked ? .bold : .regular)).monospacedDigit()
                .foregroundStyle(isPicked ? PCHue.food.text : PC.ink2)
                .frame(width: 32, height: 26)
                .background { if isPicked { PCPressed(radius: 13, tint: .food) } }
        }
        .frame(maxWidth: .infinity)
    }
}
