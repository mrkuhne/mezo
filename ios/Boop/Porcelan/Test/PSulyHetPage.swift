import SwiftUI
import UIKit
import BoopCore
import BoopDesign

/// **„A hét"** — the Súly page's week page (row 24, `mezo-r36n9.421.16`; owner 2026-12-19). It replaces the old
/// Napló tab's endless list: one week per screen, swiped (or stepped with the two arrows) back through the twelve
/// weeks the weigh-ins reach. A week: its average and the step from the week before; one chart with the weight on
/// top and, by day, what he ate beside what he burned (the workout's part solid); then the days, newest first, each
/// with its weight, its note, and its three energy numbers. The energy of a week is read when its page is shown.
struct PSulyHetPage: View {
    let store: SulyStore?
    let hue: PCHue
    let onBack: () -> Void
    @Environment(\.openAccount) private var openAccount
    @Environment(\.openBell) private var openBell
    @Environment(CsengoModel.self) private var csengo: CsengoModel?

    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.foodClient) private var food
    @Environment(\.trainClient) private var train
    @State private var index = 0
    @State private var energy = PSulyEnergyLoader()
    private let calendar = sulyCalendar()

    var body: some View {
        let today = sulyTodayString(calendar)
        let starts = PSulyWeekBuild.weekStarts(today: today, calendar: calendar)
        let logs = store?.snapshot?.logs ?? []
        let week = { (i: Int, energy: [String: PSulyDayEnergy]) -> PSulyWeek in
            PSulyWeekBuild.week(start: starts[i], index: i, today: today, logs: logs, energy: energy, calendar: calendar)
        }
        PCPage(tab: .test, lean: nil) {
            HStack(spacing: 8) {
                // the same head as the Súly page: back on the left, the bell and the settings on the right
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCBellButton(count: csengo?.count ?? 0) { openBell() }
                PCRoundButton("gearshape", label: "Beállítások", size: 40, weight: .regular) { openAccount() }
            }
            .frame(height: 48)
        } content: {
            PWeekPager(count: starts.count, index: $index, title: { i in
                let w = week(i, [:]); return (w.title, i <= 1 ? w.range : nil)
            }) { i in
                let w = week(i, energy.byDate)
                VStack(spacing: PC.gap * 2) {
                    summary(PSulyWeekBuild.summary(w, previous: i + 1 < starts.count ? week(i + 1, [:]) : nil),
                            loading: !energy.done.contains(w.start))
                    days(w)
                    if i == starts.count - 1 {
                        Text("A régebbi méréseid a trendben élnek tovább.").font(PText.small).foregroundStyle(PC.ink3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .task {
                    await energy.load(start: w.start, today: today, calendar: calendar, testadatok: testadatok, vitals: vitals,
                                      food: food, train: train)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: The week's numbers

    /// The week's card, built of rows: the average (the one big figure) with the step from the week before, then one
    /// self-explaining line each for what he ate, what he burned and his workouts. No caption under a value.
    private func summary(_ m: PSulyWeekSummary, loading: Bool) -> some View {
        PCWell(padding: 20, radius: PC.tileRadius, tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(m.averageKg.map { "\(sulyKg($0)) kg" } ?? "Nem mértél").font(PCFont.number(34, .semibold, relativeTo: .largeTitle))
                        .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                    if m.averageKg != nil { Text("átlag").font(PText.strong).foregroundStyle(PC.ink3) }
                    Spacer(minLength: 8)
                    if let c = m.change, abs(c) >= 0.05 {
                        HStack(spacing: 3) {
                            PCSymbol(c < 0 ? "arrow.down.right" : "arrow.up.right").font(.subheadline.weight(.bold))
                            Text("\(sulyKg(abs(c))) kg").font(PCFont.number(19, .semibold, relativeTo: .title3))
                        }
                        .foregroundStyle(PC.ink2)
                    }
                }
                .padding(.bottom, 14)
                PCRule(inset: 0)
                row("fork.knife", .food, m.eatenAverage.map { "\(PSulyWeekBuild.kcal($0)) kcal bevitel naponta" }, loading: loading)
                PCRule(inset: 0)
                row("flame.fill", .load, m.burnedAverage.map { "\(PSulyWeekBuild.kcal($0)) kcal égetés naponta" }, loading: loading)
                if m.workouts > 0 {
                    PCRule(inset: 0)
                    PFactRow(symbol: "dumbbell.fill", hue: .load) {
                        Text("\(m.workouts) edzés" + (m.workoutKcal > 0 ? ", \(PSulyWeekBuild.kcal(m.workoutKcal)) kcal" : ""))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([m.averageKg.map { "Heti átlag \(sulyKg($0)) kilogramm" } ?? "Ezen a héten nem mértél",
                             PSulyWeekBuild.changeText(m.change), m.weighIns > 0 ? "\(m.weighIns) mérés" : nil,
                             m.eatenAverage.map { "naponta átlag \($0) kilokalória bevitel" },
                             m.burnedAverage.map { "naponta átlag \($0) kilokalória elégetve" },
                             m.workouts > 0 ? "\(m.workouts) edzés, \(m.workoutKcal) kilokalória" : nil,
                             loading ? "a kalóriákat töltöm" : nil]
            .compactMap { $0 }.joined(separator: ", "))
    }

    @ViewBuilder private func row(_ symbol: String, _ hue: PCHue, _ text: String?, loading: Bool) -> some View {
        PFactRow(symbol: symbol, hue: hue) {
            if let text { Text(text) } else if loading { PCBone(width: 180, height: 18) } else { Text("nincs adat").foregroundStyle(PC.ink3) }
        }
    }

    // MARK: The days

    /// The days in order, Monday first (owner 2026-12-19, „C"): each a row with its weight and, under it, two thin bars on
    /// one scale for the week, what he ate and what he burned, with their numbers; the workout and his note when there
    /// is one. Read like a table; the old chart over it left.
    @ViewBuilder private func days(_ w: PSulyWeek) -> some View {
        if w.days.isEmpty {
            PSulyQuiet(text: "Ez a hét még nem kezdődött el.")
        } else {
            let top = Double(max(w.days.flatMap { [$0.energy.eaten ?? 0, $0.energy.burned ?? 0] }.max() ?? 0, 1))
            PCTray {
                VStack(spacing: 0) {
                    ForEach(Array(w.days.enumerated()), id: \.element.id) { i, d in
                        if i > 0 { PCRule() }
                        dayRow(d, top: top)
                    }
                }
            }
        }
    }

    private func dayRow(_ d: PSulyDay, top: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(d.isToday ? "Ma" : "\(d.weekday), \(sulyShortDate(d.date))").font(PText.strong).foregroundStyle(PC.ink)
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(d.weight.map(sulyKg) ?? "–").font(PCFont.number(22, .semibold, relativeTo: .title3))
                        .foregroundStyle(d.weight == nil ? PC.ink3 : PC.ink)
                    if d.weight != nil { Text("kg").font(PText.small).foregroundStyle(PC.ink3) }
                }
            }
            if d.energy.eaten != nil || d.energy.burned != nil {
                VStack(spacing: 6) {
                    bar("fork.knife", d.energy.eaten, top: top, hue: .food)
                    bar("flame.fill", d.energy.burned, top: top, hue: .load)
                }
            }
            if let wk = d.energy.workout {
                HStack(spacing: 6) {
                    PCSymbol("dumbbell.fill").font(.footnote).foregroundStyle(PCHue.load.text)
                    Text((d.energy.workouts.first.map { $0 + (d.energy.workouts.count > 1 ? " +\(d.energy.workouts.count - 1)" : "") + ", " } ?? "")
                         + PSulyWeekBuild.kcal(wk) + " kcal")
                        .font(PText.small).foregroundStyle(PC.ink2).lineLimit(1)
                }
            }
            if let note = d.logs.first?.note {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    PCSymbol("pencil").font(.footnote).foregroundStyle(hue.text)
                    Text(note).font(PText.quiet).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PSulyWeekBuild.spoken(d))
    }

    /// One thin bar on the week's scale with its glyph in front and its number after it.
    private func bar(_ symbol: String, _ v: Int?, top: Double, hue: PCHue) -> some View {
        HStack(spacing: 8) {
            PCSymbol(symbol).font(.caption).foregroundStyle(hue.text).frame(width: 16)
            GeometryReader { g in
                Capsule().fill(hue.strong.opacity(v == nil ? 0 : 0.85))
                    .frame(width: v.map { max(6, g.size.width * CGFloat(Double($0) / top)) } ?? 0, height: 8)
                    .frame(maxHeight: .infinity)
            }
            .frame(height: 12)
            Text(v.map(PSulyWeekBuild.kcal) ?? "–").font(PCFont.number(14, .medium, relativeTo: .footnote))
                .foregroundStyle(v == nil ? PC.ink3 : PC.ink2).frame(width: 52, alignment: .trailing)
        }
    }

}

// MARK: - Week by week

/// A page per week: the week's name between two arrows in one raised bar, the page under it swiped sideways (right
/// = an older week, as time runs left to right). Only the shown week is built; a sideways swipe is a UIKit pan that
/// begins only when the finger moves more sideways than down, so the page keeps scrolling up and down. Shared by the
/// Súly week page and the Alvás nights page. Reduce Motion steps without the slide.
struct PWeekPager<Page: View>: View {
    let count: Int
    @Binding var index: Int
    let title: (Int) -> (String, String?)
    @ViewBuilder let page: (Int) -> Page
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var older = true

    var body: some View {
        VStack(spacing: PC.gap * 2) {
            bar
            page(index)
                .id(index)
                .transition(reduceMotion ? .opacity
                            : .asymmetric(insertion: .move(edge: older ? .leading : .trailing).combined(with: .opacity),
                                          removal: .opacity))
                .contentShape(Rectangle())
                .gesture(PSidewaysSwipe { go(index + $0) })
        }
    }

    private var bar: some View {
        let (name, range) = title(index)
        return HStack(spacing: 4) {
            arrow("chevron.left", label: "Előző hét", enabled: index < count - 1) { go(index + 1) }
            VStack(spacing: 1) {
                Text(name).font(PText.title).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                if let range { Text(range).font(PText.small).foregroundStyle(PC.ink3) }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint("Oldalra húzva másik hétre lapozol")
            arrow("chevron.right", label: "Következő hét", enabled: index > 0) { go(index - 1) }
        }
        .padding(6)
        .background { PCRaised(radius: 30) }
    }

    private func arrow(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.bold)).foregroundStyle(enabled ? PC.ink : PC.ink3.opacity(0.4))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func go(_ i: Int) {
        guard (0..<count).contains(i), i != index else { return }
        older = i > index
        if reduceMotion { index = i } else { withAnimation(.snappy(duration: 0.32)) { index = i } }
    }
}

/// A sideways swipe that never takes a vertical scroll: it begins only when the finger moves clearly more sideways
/// than up or down. +1 = swiped right (towards the past), −1 = swiped left.
struct PSidewaysSwipe: UIGestureRecognizerRepresentable {
    let onSwipe: (Int) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return false }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y) * 1.5
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        guard pan.state == .ended else { return }
        let t = pan.translation(in: pan.view)
        if abs(t.x) > 50 { onSwipe(t.x > 0 ? 1 : -1) }
    }
}
