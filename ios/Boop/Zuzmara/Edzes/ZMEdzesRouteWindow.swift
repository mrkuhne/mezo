import SwiftUI
import BoopCore
import BoopDesign

// Today's exercises as a route up the Edzés window (Atlas · Zúzmara, mezo-r36n9.439): numbered stations on the dashed
// track that climbs from the clearing to the summit, the done ones a white check, the next one haloed, the track lit as
// far as he got. A station opens what „Indítás" opens (the briefing, the running player, or the day's result).

/// One exercise of today's plan as a station: what it is and how far it got.
struct ZMEdzesStation: Equatable, Identifiable {
    var id: UUID
    var number: Int
    var name: String
    var muscle: String
    var sets: Int
    var doneSets: Int
    var done: Bool
}

enum ZMEdzesStations {
    /// Today's plan as stations. The running session (on the phone) knows the sets best; otherwise the server's open or
    /// finished workout. An exercise skipped in the gym counts as passed.
    static func build(_ workout: TodayWorkout?, session: WorkoutSession?) -> [ZMEdzesStation] {
        guard let workout else { return [] }
        let logged = (workout.open?.sets ?? []) + (workout.completed?.sets ?? [])
        let finished = workout.completed != nil
        return workout.exercises.enumerated().map { i, e in
            let planned = max(e.sets.count, e.workingCount)
            if let s = session?.exercises[e.id] {
                return ZMEdzesStation(id: e.id, number: i + 1, name: e.name, muscle: e.muscle, sets: max(s.setCount, 1),
                                      doneSets: min(s.logged.count, max(s.setCount, 1)), done: s.isDone)
            }
            let mine = logged.filter { $0.exerciseId == e.id }
            let skipped = !mine.isEmpty && mine.allSatisfy(\.skipped)
            let done = mine.filter { !$0.skipped }.count
            return ZMEdzesStation(id: e.id, number: i + 1, name: e.name, muscle: e.muscle, sets: max(planned, 1),
                                  doneSets: min(done, max(planned, 1)),
                                  done: skipped || (planned > 0 && done >= planned) || (finished && done > 0))
        }
    }

    /// The station to go to next: the first one not passed; nil when every one is.
    static func next(_ stations: [ZMEdzesStation]) -> Int? { stations.firstIndex { !$0.done } }
}

/// The exercise a station tap asked for, handed to the briefing that opens next (it selects that one). Read once.
@MainActor enum ZMEdzesFocus {
    static var exercise: UUID?
    static func take() -> UUID? { defer { exercise = nil }; return exercise }
}

/// The route drawn over a window of any size: the lit part of the track and the stations. `selected` (the briefing)
/// rings one station; nil = the next one is haloed.
struct ZMEdzesRouteLayer: View {
    let stations: [ZMEdzesStation]
    var selected: Int? = nil
    let onTap: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var drawn = false

    private var next: Int? { ZMEdzesStations.next(stations) }

    var body: some View {
        GeometryReader { g in
            let spots = ZMEdzesRoute.stations(stations.count, in: g.size)
            let lit: CGFloat = {
                guard !stations.isEmpty else { return 0 }
                guard let n = next else { return 1 }
                return spots[n].at
            }()
            let d = min(34, max(26, (spots.count > 1 ? hypot(spots[1].point.x - spots[0].point.x, spots[1].point.y - spots[0].point.y) : 40) * 0.72))
            ZStack(alignment: .topLeading) {
                ZMEdzesRoute.path(in: g.size)
                    .trimmedPath(from: 0, to: drawn ? lit : 0)
                    .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                ForEach(Array(stations.enumerated()), id: \.element.id) { i, s in
                    station(s, index: i, size: d)
                        .position(spots[i].point)
                }
            }
        }
        .onAppear { withAnimation(ZMMotion.resolve(.easeOut(duration: 0.9), reduce: reduce)) { drawn = true } }
    }

    private func station(_ s: ZMEdzesStation, index i: Int, size d: CGFloat) -> some View {
        let isNext = selected == nil && i == next
        let isSelected = selected == i
        return Button { onTap(i) } label: {
            ZStack {
                if isNext || isSelected {
                    Circle().fill(.white.opacity(0.24)).frame(width: d * 1.45, height: d * 1.45)
                    Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1).frame(width: d * 1.45, height: d * 1.45)
                }
                if s.done {
                    Circle().fill(.white)
                    ZMGlyphView(.check, size: d * 0.46, weight: 2.2).foregroundStyle(Color(zmHex: 0x2B4760))
                } else {
                    Circle().fill(Color(zmHex: 0x10243A).opacity(isNext || isSelected ? 0.82 : 0.62))
                    Circle().strokeBorder(.white, lineWidth: isNext || isSelected ? 2 : 1.4)
                    Text("\(s.number)").font(.system(size: d * 0.44, weight: .semibold)).monospacedDigit().foregroundStyle(.white)
                }
            }
            .frame(width: d, height: d)
            .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
            .frame(width: max(44, d), height: max(44, d))
            .contentShape(Circle())
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityLabel("\(s.number). \(s.name)")
        .accessibilityValue(s.done ? "Megvan" : (s.doneSets > 0 ? "\(s.doneSets) / \(s.sets) sorozat" : "\(s.sets) sorozat\(isNext ? ", ez következik" : "")"))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// The page's window on a training day: the scene, the route on it and, top right, the day's sets done of all.
struct ZMEdzesRouteWindow: View {
    let stations: [ZMEdzesStation]
    let onTap: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var type

    private var sets: (done: Int, all: Int) {
        (stations.reduce(0) { $0 + $1.doneSets }, stations.reduce(0) { $0 + $1.sets })
    }

    var body: some View {
        ZMWindow(.edzes, height: type.isAccessibilitySize ? 300 : 236, veil: 0.18) {
            Color.clear
        }
        .overlay { ZMEdzesRouteLayer(stations: stations, onTap: onTap).padding(.horizontal, 4).padding(.vertical, 6) }
        .overlay(alignment: .topLeading) {
            Text("\(sets.done) / \(sets.all)")
                .font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(Color(zmHex: 0x10243A).opacity(0.55)))
                .padding(14)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityLabel("Ma \(sets.done) sorozat megvan a \(sets.all)-ből")
        }
        .accessibilityElement(children: .contain)
        .zmSilentTitle("A mai gyakorlatok")
    }
}
