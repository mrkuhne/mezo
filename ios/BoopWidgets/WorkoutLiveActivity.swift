import ActivityKit
import AppIntents
import BoopDesign
import SwiftUI
import WidgetKit

/// The running workout on the Lock Screen and in the Dynamic Island, as spike shot 10 (`ebreszto-10-zarolt-edzes`):
/// dark glass card, the Mozgás glow for the countdown and the main button, serif exercise, Outfit numbers, mono labels.
struct WorkoutLiveActivity: Widget {
    /// Back to the running workout — the app's `RestEndSignal.route`.
    private static let url = URL(string: "boop://workout")

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            if context.state.porcelan == true {
                // Atlas · Porcelán (`ios/BoopLive/Porcelan/PWorkoutCard.swift`): the porcelain ground, light or deep ink
                PWorkoutCard(attributes: context.attributes, state: context.state, stale: context.isStale)
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .activityBackgroundTint(PC.ground)
                    .activitySystemActionForegroundColor(PC.ink)
                    .widgetURL(Self.url)
            } else {
                WorkoutCard(attributes: context.attributes, state: context.state, stale: context.isStale)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .activityBackgroundTint(Color.black.opacity(0.55))
                    .activitySystemActionForegroundColor(.white)
                    .widgetURL(Self.url)
            }
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    if context.state.porcelan == true {
                        // the island is always black: the card wears the night porcelain there
                        PWorkoutCard(attributes: context.attributes, state: context.state, stale: context.isStale)
                            .environment(\.colorScheme, .dark)
                    } else {
                        WorkoutCard(attributes: context.attributes, state: context.state, stale: context.isStale)
                    }
                }
            } compactLeading: {
                if context.state.porcelan == true { PWIcon(key: "edzes", size: 22) } else { OrbDot(size: 18) }
            } compactTrailing: {
                if context.state.porcelan == true {
                    PWorkoutCompactTrailing(state: context.state, stale: context.isStale).environment(\.colorScheme, .dark)
                } else {
                    CompactTrailing(state: context.state, stale: context.isStale)
                }
            } minimal: {
                if context.state.porcelan == true { PWIcon(key: "edzes", size: 22) } else { OrbDot(size: 18) }
            }
            .widgetURL(Self.url)
            .keylineTint(context.state.porcelan == true ? PWorkoutCard.hue.strong : WorkoutCard.glow)
        }
    }
}

/// The small Mozgás orb.
private struct OrbDot: View {
    let size: CGFloat
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: Hue.mozgas.orb.reversed(), center: UnitPoint(x: 0.35, y: 0.3),
                                 startRadius: 0, endRadius: size * 0.7))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

private struct CompactTrailing: View {
    let state: WorkoutActivityAttributes.ContentState
    let stale: Bool
    var body: some View {
        if let ends = state.restEndsAt, !stale {
            Text(timerInterval: Date.now...max(ends, Date.now), countsDown: true)
                .font(.nkNumber(15)).monospacedDigit()
                .foregroundStyle(WorkoutCard.glow)
                .frame(maxWidth: 44)
        } else {
            Text("\(state.setIndex)/\(state.setCount)")
                .font(.nkNumber(15)).monospacedDigit()
                .foregroundStyle(.white)
        }
    }
}

struct WorkoutCard: View {
    static let glow = Hue.mozgas.glow
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState
    let stale: Bool

    private var resting: Bool { state.resting(stale: stale) }
    /// The rest ran out with nobody touching the phone: the next set is up.
    private var restOver: Bool { state.restOver(stale: stale) }

    var body: some View {
        // The Lock Screen gives a card at most 160 pt: every size here is budgeted to fit it with the buttons.
        VStack(alignment: .leading, spacing: 5) {
            header
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.exercise)
                        .font(.nkSerif(20)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                    Text(subline).font(.system(size: 12)).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
                }
                Spacer(minLength: 8)
                if let target {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(target).font(.nkNumber(21)).foregroundStyle(.white).lineLimit(1)
                        Text("cél").font(.system(size: 10)).foregroundStyle(.white.opacity(0.55))
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Cél: \(target)")
                }
            }
            if let ends = state.restEndsAt, resting { restRow(ends) }
            if restOver {
                Text("Lejárt a pihenő").font(.nkMono(11)).tracking(1.5).foregroundStyle(Self.glow)
            }
            buttons
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            OrbDot(size: 13)
            Text("EDZÉS · \(state.done) / \(state.total) SOROZAT")
                .font(.nkMono(10)).tracking(1.5).foregroundStyle(.white.opacity(0.8))
            Spacer(minLength: 4)
            if !attributes.dayName.isEmpty {
                Text(attributes.dayName).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(state.progressSpoken)
    }

    private var subline: String { state.subline(stale: stale) }
    private var target: String? { state.target }

    private func restRow(_ ends: Date) -> some View {
        let start = ends.addingTimeInterval(-(state.restTotal ?? 90))
        return HStack(spacing: 14) {
            Text("PIHENŐ").font(.nkMono(10)).tracking(1.5).foregroundStyle(.white.opacity(0.7))
            Text(timerInterval: start...ends, countsDown: true)
                .font(.nkNumber(26)).monospacedDigit().foregroundStyle(Self.glow)
                .frame(width: 72, alignment: .leading)
            ProgressView(timerInterval: start...ends, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.linear).tint(Self.glow)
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

    private func pill(_ text: String, filled: Bool) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(filled ? Color.black.opacity(0.85) : .white)
            .lineLimit(1).minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(Capsule().fill(filled ? Self.glow : Color.white.opacity(0.14)))
    }
}
