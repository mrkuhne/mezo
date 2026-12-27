import SwiftUI

// MARK: - Where you are in the block

/// One week of a training block on the timeline: how hard it asks you to work, and whether it
/// is behind you, the one you are in, or still to come.
public struct NKBlockWeek: Identifiable, Equatable, Sendable {
    public enum State: Sendable { case past, current, future }
    /// 1…n.
    public let week: Int
    /// What the week asks of you, 0…1 — the phase's own height on the curve.
    public let load: Double
    /// „Alap" · „Építés" · „Csúcs" · „Pihenőhét".
    public let phase: String
    public let state: State
    /// A deload is the one week that is deliberately *easier*, and it is drawn apart so a dip
    /// never reads as a week you missed.
    public let isDeload: Bool
    public var id: Int { week }

    public init(week: Int, load: Double, phase: String, state: State, isDeload: Bool = false) {
        self.week = week; self.load = max(0, min(1, load)); self.phase = phase
        self.state = state; self.isDeload = isDeload
    }
}

// MARK: - The player's own pieces

/// The strip across the top of the player: every set of the whole workout as one tick, grouped
/// by exercise and weighted by how many sets each has. It is the only place he can see the
/// whole session at once while lifting.
public struct NKSetStrip: View {
    /// One exercise: how many sets, how many are done, which are records, and whether it was
    /// skipped.
    public struct Group: Identifiable, Equatable, Sendable {
        public let id: String
        public let sets: Int
        public let done: Int
        public let records: Set<Int>
        public let skipped: Bool
        /// The set he is on right now, when it is in this group.
        public let current: Int?
        public init(id: String, sets: Int, done: Int, records: Set<Int> = [], skipped: Bool = false,
                    current: Int? = nil) {
            self.id = id; self.sets = sets; self.done = done; self.records = records
            self.skipped = skipped; self.current = current
        }
    }

    let groups: [Group]
    let hue: Hue
    public init(_ groups: [Group], hue: Hue) { self.groups = groups; self.hue = hue }

    public var body: some View {
        HStack(spacing: 7) {
            ForEach(groups) { group in
                HStack(spacing: 2) {
                    ForEach(0..<max(1, group.sets), id: \.self) { i in
                        Capsule().fill(colour(group, i)).frame(height: 3)
                    }
                }
                .frame(maxWidth: .infinity)
                .layoutPriority(Double(max(1, group.sets)))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private func colour(_ group: Group, _ i: Int) -> Color {
        if group.skipped { return VK.fg.opacity(0.07) }
        if group.records.contains(i) { return NK.gold }   // gold, and only for a record
        if i < group.done { return hue.glow }
        if group.current == i { return VK.fg.opacity(0.55) }
        return VK.fg.opacity(0.14)
    }

    private var label: String {
        let done = groups.filter { !$0.skipped }.reduce(0) { $0 + $1.done }
        let total = groups.filter { !$0.skipped }.reduce(0) { $0 + $1.sets }
        return "\(done) / \(total) szett kész"
    }
}

