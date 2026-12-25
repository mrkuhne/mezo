import ActivityKit
import AppIntents
import BoopDesign
import SwiftUI
import WidgetKit

// The running workout on the Lock Screen and in the Dynamic Island, in Atlas · Porcelán (rebuild row 31,
// `mezo-r36n9.421.77`). The same state, words and buttons as the shipping card (`WidgetCopy.swift`); Edzés's rose on
// the marks (progress, countdown, the target), the one action colour on the main button. No character: sets during a
// workout are deliberately without one (`kanon.md` §6).

struct PWorkoutCard: View {
    static let hue = PCHue.load
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState
    let stale: Bool

    var body: some View {
        // The Lock Screen gives a card at most 160 pt: every size here is budgeted to fit it with the buttons.
        VStack(alignment: .leading, spacing: 6) {
            header
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.exercise).font(PW.display(20)).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(state.subline(stale: stale)).font(PW.text(12)).foregroundStyle(PC.ink2).lineLimit(1)
                }
                Spacer(minLength: 4)
                if let target = state.target {
                    PWPill(text: target, hue: Self.hue, font: PW.number(15, .semibold))
                        .accessibilityLabel("Cél: \(target)")
                }
            }
            if let ends = state.restEndsAt, state.resting(stale: stale) { restRow(ends) }
            if state.restOver(stale: stale) {
                Text("Lejárt a pihenő").font(PW.text(13, .semibold)).foregroundStyle(Self.hue.text)
            }
            buttons
        }
    }

    /// The dumbbell says „Edzés", the bar says how far: the words stay for VoiceOver.
    private var header: some View {
        HStack(spacing: 8) {
            PWIcon(key: "edzes", size: 30).frame(height: 16)
            if !attributes.dayName.isEmpty {
                Text(attributes.dayName).font(PW.text(12, .semibold)).foregroundStyle(PC.ink2).lineLimit(1)
            }
            Spacer(minLength: 4)
            PWBar(done: state.done, total: state.total, hue: Self.hue).frame(width: 54, height: 6)
            Text("\(state.done) / \(state.total)").font(PW.number(13, .semibold)).foregroundStyle(Self.hue.text).lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(attributes.dayName.isEmpty ? state.progressSpoken : "\(state.progressSpoken), \(attributes.dayName)")
    }

    private func restRow(_ ends: Date) -> some View {
        let start = ends.addingTimeInterval(-(state.restTotal ?? 90))
        return HStack(spacing: 10) {
            PWIcon(key: "clock", size: 20)
            Text(timerInterval: start...ends, countsDown: true)
                .font(PW.number(26, .semibold)).foregroundStyle(Self.hue.text)
                .frame(width: 72, alignment: .leading)
            ProgressView(timerInterval: start...ends, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.linear).tint(Self.hue.strong)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Pihenő")
    }

    @ViewBuilder private var buttons: some View {
        switch state.buttons(stale: stale) {
        case .rest:
            HStack(spacing: 10) {
                Button(intent: AddRestIntent()) { pill("+15 mp", filled: false) }
                    .buttonStyle(.plain).accessibilityLabel("Még 15 másodperc pihenő")
                Button(intent: SkipRestIntent()) { pill("Tovább", filled: true) }
                    .buttonStyle(.plain).accessibilityLabel("Pihenő vége, tovább")
            }
        case .next:
            Button(intent: SkipRestIntent()) { pill("Tovább", filled: true) }
                .buttonStyle(.plain).accessibilityLabel("Pihenő vége, tovább")
        case .log(let target):
            Button(intent: LogPlannedSetIntent()) { pill("Kész · \(target)", filled: true) }
                .buttonStyle(.plain).accessibilityLabel("Kész, \(target) rögzítése")
        case .none:
            EmptyView()
        }
    }

    /// Raised = tappable. The main button is the filled action, the other a raised white capsule.
    private func pill(_ text: String, filled: Bool) -> some View {
        Text(text)
            .font(PW.text(15, .semibold))
            .foregroundStyle(filled ? PC.onAction : PC.ink)
            .lineLimit(1).minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background {
                if filled { Capsule().fill(PC.action) } else {
                    PCRaised(radius: 18).overlay { Capsule().strokeBorder(PC.shade(0.10), lineWidth: 1) }
                }
            }
    }
}

/// How far the workout is: one bar, one hue.
struct PWBar: View {
    let done: Int
    let total: Int
    let hue: PCHue
    var body: some View {
        GeometryReader { g in
            let share = total > 0 ? min(1, max(0, CGFloat(done) / CGFloat(total))) : 0
            ZStack(alignment: .leading) {
                // not `PC.well`: on the dark ground (the Lock Screen at night, the island) the well is the ground's own colour
                Capsule().fill(PC.ink.opacity(0.12))
                Capsule().fill(hue.strong).frame(width: max(g.size.height, g.size.width * share))
                    .opacity(done > 0 ? 1 : 0)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The Dynamic Island's right side while it is small: the countdown, else the set.
struct PWorkoutCompactTrailing: View {
    let state: WorkoutActivityAttributes.ContentState
    let stale: Bool
    var body: some View {
        if let ends = state.restEndsAt, !stale {
            Text(timerInterval: Date.now...max(ends, Date.now), countsDown: true)
                .font(PW.number(15, .semibold))
                .foregroundStyle(PWorkoutCard.hue.strong)
                .frame(maxWidth: 44)
        } else {
            Text("\(state.setIndex)/\(state.setCount)")
                .font(PW.number(15, .semibold))
                .foregroundStyle(PC.ink)
        }
    }
}
