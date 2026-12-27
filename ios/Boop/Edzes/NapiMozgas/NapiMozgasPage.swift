import BoopCore
import BoopDesign
import SwiftUI

/// „Aznapi mozgás” (mezo-r36n9.326, spec 2026-12-09): one day's workouts — a hero with the week strip and three
/// stats, the shared summary, the cross effects, then one block per workout (the first gym block open).
struct NapiMozgasPage: View {
    let marks: Set<String>
    let onBack: () -> Void
    let onPick: (String) -> Void
    @State private var store: NapiMozgasStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(date: String, marks: Set<String>, train: TrainClient?, cache: ServerCache?,
         onBack: @escaping () -> Void, onPick: @escaping (String) -> Void) {
        self.marks = marks; self.onBack = onBack; self.onPick = onPick
        _store = State(initialValue: NapiMozgasStore(date: date, train: train, cache: cache))
    }

    var body: some View {
        // Átépítés 17b (mezo-r36n9.421.75): the new look's face on the same store; every caller lands here.
        PNapiMozgasPage(store: store, marks: marks, onBack: onBack, onPick: onPick)
    }

    // MARK: Pure rules (pinned by NapiMozgasPageTests)

    static func showsLoadBar(_ d: DayMovement) -> Bool { d.muscular.ratio != nil && d.muscular.level != nil }

    /// „8,4 t” from kilograms; under a tonne „640 kg”.
    static func weight(_ kg: Int) -> String {
        kg >= 1000 ? String(format: "%.1f t", Double(kg) / 1000).replacingOccurrences(of: ".", with: ",") : "\(kg) kg"
    }

}

// MARK: - Összesítő

enum NapiMozgasSummaryCard {

    struct Line: Equatable { var name: String; var sets: Int; var level: Double }

    /// One line per shown name (several muscle keys share one Hungarian name, e.g. lats and traps → „Hát”): sets
    /// summed, the strongest level kept, strongest first.
    static func lines(_ muscles: [DayMovement.Muscle]) -> [Line] {
        var byName: [String: Line] = [:]
        for m in muscles {
            let raw = muscleName(m.muscle)
            let name = raw.prefix(1).uppercased() + raw.dropFirst()
            var line = byName[name] ?? Line(name: name, sets: 0, level: 0)
            line.sets += m.sportOnly ? 0 : m.sets
            line.level = max(line.level, m.level)
            byName[name] = line
        }
        return byName.values.sorted { $0.level == $1.level ? $0.name < $1.name : $0.level > $1.level }
    }

}

