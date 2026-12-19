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
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCWordmark(compact: true)
                Spacer(minLength: 8)
                Color.clear.frame(width: 40, height: 40)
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
                    chart(w)
                    days(w)
                    if i == starts.count - 1 {
                        Text("A régebbi méréseid a trendben élnek tovább.").font(PCFont.footnote).foregroundStyle(PC.ink3)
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

    private func summary(_ m: PSulyWeekSummary, loading: Bool) -> some View {
        PCWell(padding: 20, radius: PC.tileRadius, tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("átlag").font(PCFont.label).foregroundStyle(hue.text)
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text(m.averageKg.map(sulyKg) ?? "–").font(PCFont.number(44, .semibold, relativeTo: .largeTitle))
                                .foregroundStyle(m.averageKg == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                            if m.averageKg != nil { Text("kg").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3) }
                        }
                    }
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 4) {
                        if let c = m.change, abs(c) >= 0.05 {
                            HStack(spacing: 3) {
                                PCSymbol(c < 0 ? "arrow.down.right" : "arrow.up.right").font(.subheadline.weight(.bold))
                                Text(sulyKg(abs(c)) + " kg").font(PCFont.number(19, .semibold, relativeTo: .title3))
                            }
                            .foregroundStyle(PC.ink2)
                            Text("az előző héthez").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        }
                        Text(m.weighIns == 0 ? "nem mértél" : "\(m.weighIns) mérés").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                }
                PCRule(inset: 0)
                HStack(alignment: .top, spacing: 8) {
                    energyStat("bevitt / nap", m.eatenAverage, hue: .food, loading: loading)
                    energyStat("elégetett / nap", m.burnedAverage, hue: .load, loading: loading)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("edzés").font(PCFont.label).foregroundStyle(PC.ink2)
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(m.workouts == 0 ? "–" : "\(m.workouts)×").font(PCFont.number(22, .semibold, relativeTo: .title3))
                                .foregroundStyle(m.workouts == 0 ? PC.ink3 : PC.ink)
                        }
                        if m.workoutKcal > 0 {
                            Text("\(PSulyWeekBuild.kcal(m.workoutKcal)) kcal").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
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

    private func energyStat(_ label: String, _ v: Int?, hue: PCHue, loading: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(PCFont.label).foregroundStyle(PC.ink2)
            if v == nil && loading {
                PCBone(width: 56, height: 22)
            } else {
                Text(v.map(PSulyWeekBuild.kcal) ?? "–").font(PCFont.number(22, .semibold, relativeTo: .title3))
                    .foregroundStyle(v == nil ? PC.ink3 : hue.text).lineLimit(1).minimumScaleFactor(0.6)
            }
            Text("kcal").font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: The chart

    private func chart(_ w: PSulyWeek) -> some View {
        let todayIndex = w.days.firstIndex(where: \.isToday)
        let days: [PCEnergyWeek.Day] = (0..<7).map { k in
            let d = k < w.days.count ? w.days[k] : nil
            return PCEnergyWeek.Day(label: PSulyWeekBuild.shortDays[k], weight: d?.weight,
                                    eaten: d?.energy.eaten.map(Double.init), burned: d?.energy.burned.map(Double.init),
                                    workout: d?.energy.workout.map(Double.init), lit: k == todayIndex)
        }
        return PCWell(padding: 16, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 12) {
                PCEnergyWeek(days: days, hue: hue).frame(height: 230)
                PCEnergyKey()
            }
        }
        .accessibilityHidden(true)   // every number is spoken by the day rows below
    }

    // MARK: The days

    @ViewBuilder private func days(_ w: PSulyWeek) -> some View {
        if w.days.isEmpty {
            PSulyQuiet(text: "Ez a hét még nem kezdődött el.")
        } else {
            PCTray {
                VStack(spacing: 0) {
                    ForEach(Array(w.days.reversed().enumerated()), id: \.element.id) { i, d in
                        if i > 0 { PCRule() }
                        dayRow(d)
                    }
                }
            }
        }
    }

    private func dayRow(_ d: PSulyDay) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.weekday + (d.isToday ? " · ma" : "")).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(sulyShortDate(d.date)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(d.weight.map(sulyKg) ?? "–").font(PCFont.number(22, .semibold, relativeTo: .title3))
                            .foregroundStyle(d.weight == nil ? PC.ink3 : PC.ink)
                        if d.weight != nil { Text("kg").font(PCFont.footnote).foregroundStyle(PC.ink3) }
                    }
                    if d.logs.count > 1 { Text("\(d.logs.count) mérés").font(PCFont.footnote).foregroundStyle(PC.ink3) }
                }
            }
            if let note = d.logs.first?.note {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    PCSymbol("pencil").font(.footnote).foregroundStyle(hue.text)
                    Text(note).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            if d.energy.eaten != nil || d.energy.burned != nil {
                HStack(spacing: 16) {
                    metric("fork.knife", d.energy.eaten, hue: .food)
                    metric("flame.fill", d.energy.burned, hue: .load)
                    if let w = d.energy.workout {
                        HStack(spacing: 5) {
                            PCSymbol("dumbbell.fill").font(.footnote).foregroundStyle(PCHue.load.text)
                            Text(PSulyWeekBuild.kcal(w)).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                            if let name = d.energy.workouts.first {
                                Text(name + (d.energy.workouts.count > 1 ? " +\(d.energy.workouts.count - 1)" : ""))
                                    .font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(1)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PSulyWeekBuild.spoken(d))
    }

    private func metric(_ symbol: String, _ v: Int?, hue: PCHue) -> some View {
        HStack(spacing: 5) {
            PCSymbol(symbol).font(.footnote).foregroundStyle(hue.text)
            Text(v.map(PSulyWeekBuild.kcal) ?? "–").font(PCFont.number(15, .semibold, relativeTo: .subheadline))
                .foregroundStyle(v == nil ? PC.ink3 : PC.ink)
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
                Text(name).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                if let range { Text(range).font(PCFont.footnote).foregroundStyle(PC.ink3) }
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
