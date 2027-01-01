import SwiftUI
import BoopCore

extension View {
    /// This page shows `day`: `perform` runs when something of it changed, wherever it was written (`DayChanges`). A page
    /// names only what it does not show. Turning to another day is no change, the page loads that by itself; a page hidden
    /// meanwhile hears of it when it is shown again.
    ///
    /// `readAt`: for a page that reads its day again after its own write, the number of reports (`DayChanges.reports`) its
    /// last read started at. What it read already is no news to it.
    func onDayChange(_ day: String?, ignoring: Set<DayKind> = [], readAt: @escaping @MainActor () -> Int = { -1 },
                     perform: @escaping @MainActor () async -> Void) -> some View {
        modifier(DayChangeReader(day: day, stamp: { days, day in days.stamp(day, ignoring: ignoring) }, readAt: readAt, perform: perform))
    }

    /// The same for a page that shows only these kinds of a day.
    func onDayChange(_ day: String?, only: Set<DayKind>, readAt: @escaping @MainActor () -> Int = { -1 },
                     perform: @escaping @MainActor () async -> Void) -> some View {
        modifier(DayChangeReader(day: day, stamp: { days, day in days.stamp(day, only: only) }, readAt: readAt, perform: perform))
    }

    /// For what gathers many days (a week, a list, a curve): one of these kinds changed on any of them.
    func onAnyDayChange(_ kinds: Set<DayKind>, readAt: @escaping @MainActor () -> Int = { -1 },
                        perform: @escaping @MainActor () async -> Void) -> some View {
        modifier(DayChangeReader(day: "", stamp: { days, _ in days.stamp(anyDay: kinds) }, readAt: readAt, perform: perform))
    }
}

private struct DayChangeReader: ViewModifier {
    let day: String?
    let stamp: @MainActor (DayChanges, String) -> Int
    let readAt: @MainActor () -> Int
    let perform: @MainActor () async -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @State private var watch = DayWatch()

    private struct Key: Equatable { let day: String, stamp: Int }
    private var key: Key? {
        guard let ritmus, let day else { return nil }
        return Key(day: day, stamp: stamp(ritmus.days, day))
    }

    func body(content: Content) -> some View {
        content.onChange(of: key, initial: true) { _, key in
            guard let key, let ritmus, watch.isNew(day: key.day, stamp: key.stamp), ritmus.days.told > readAt() else { return }
            Task { await perform() }
        }
    }
}
