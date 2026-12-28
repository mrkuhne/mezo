import ActivityKit
import AppIntents
import BoopDesign
import SwiftUI
import WidgetKit

/// The running workout on the Lock Screen and in the Dynamic Island, in Atlas · Porcelán.
struct WorkoutLiveActivity: Widget {
    /// Back to the running workout — the app's `RestEndSignal.route`.
    private static let url = URL(string: "boop://workout")

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            // `ios/BoopLive/Porcelan/PWorkoutCard.swift`: the deep ink ground, dark on a light phone too
            PWorkoutCard(attributes: context.attributes, state: context.state, stale: context.isStale)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .environment(\.colorScheme, .dark)
                .activityBackgroundTint(PC.ground)
                .activitySystemActionForegroundColor(PC.ink)
                .widgetURL(Self.url)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    // the island is always black: the card wears the night porcelain there
                    PWorkoutCard(attributes: context.attributes, state: context.state, stale: context.isStale)
                        .environment(\.colorScheme, .dark)
                }
            } compactLeading: {
                PWIcon(key: "edzes", size: 22)
            } compactTrailing: {
                PWorkoutCompactTrailing(state: context.state, stale: context.isStale).environment(\.colorScheme, .dark)
            } minimal: {
                PWIcon(key: "edzes", size: 22)
            }
            .widgetURL(Self.url)
            .keylineTint(PWorkoutCard.hue.strong)
        }
    }
}
