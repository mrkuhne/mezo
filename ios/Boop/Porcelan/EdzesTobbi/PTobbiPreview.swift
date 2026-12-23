#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

/// `-previewTobbi <what>`: the two pages of Átépítés 17b straight from launch, in every state, on invented data.
///
/// `mozgas` (the gym + run day; `-pnmDay futas` the run-only day, `ures` a day without a workout) · `mozgas-tolt` ·
/// `mozgas-offline` · `mozgas-hiba` · `mozgas-regi` (the cached day, marked) · `lista` · `lista-sok` · `lista-ures` ·
/// `lista-tolt` · `lista-hiba`. With `-pnmOpen 0|1|info|naptar` the movement page opens a workout or a sheet.
struct PTobbiPreviewRoot: View {
    let what: String
    @State private var date = "2026-12-08"
    @State private var toast: String?

    var body: some View {
        NavigationStack {
            Group {
                if what.hasPrefix("lista") { list } else { movement }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .vkToast($toast)
        .pcWidePage()
    }

    private var movement: some View {
        PNapiMozgasView(date: date, state: movementState, marks: ["2026-12-05", "2026-12-08", "2026-12-10"],
                        onBack: { toast = "Vissza" }, onPick: { date = $0 }, onRetry: { toast = "Újra" })
    }

    private var movementState: NapiMozgasStore.State {
        switch what {
        case "mozgas-tolt": return .loading
        case "mozgas-offline": return .offline
        case "mozgas-hiba": return .failed
        default: break
        }
        let json = switch UserDefaults.standard.string(forKey: "pnmDay") {
        case "futas": NapiMozgasFixtures.runOnly(date: date)
        case "ures": NapiMozgasFixtures.empty(date: date)
        default: date == "2026-12-08" ? NapiMozgasFixtures.gymAndRun(date: date)
            : date == "2026-12-05" ? NapiMozgasFixtures.runOnly(date: date) : NapiMozgasFixtures.empty(date: date)
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let day = try? decoder.decode(DayMovement.self, from: Data(json.utf8)) else { return .failed }
        return .loaded(day, stale: what == "mozgas-regi")
    }

    private var list: some View {
        let wire = what == "lista-sok" ? Self.many : what == "lista-ures" ? [] : Array(Self.many.prefix(2))
        let state: PEgyediState = switch what {
        case "lista-tolt": .loading
        case "lista-hiba": .problem("Nincs net — a saját edzéseid akkor jönnek, ha újra elérem a szervert.")
        default: .loaded(wire.map(EdzesFulBuild.customWorkout))
        }
        return PEgyediPage(state: state, wire: wire, onBack: { toast = "Vissza" },
                           onStart: { toast = "Indul: \($0.name)" }, onOpen: { toast = "Megnyitva: \($0.name)" },
                           onNew: { toast = "Új saját edzés" }, onRetry: { toast = "Újra" })
    }

    private static let many: [WireCustomWorkout] = {
        let plans: [(String, [(String, String, Int)])] = [
            ("Gyors felsőtest", [("Fekvenyomás", "chest", 3), ("Evezés", "lats", 3), ("Vállból nyomás", "delts", 3), ("Bicepsz", "biceps", 2)]),
            ("Láb otthon", [("Guggolás", "quads", 4), ("Kitörés", "glutes", 3), ("Vádli", "calves", 3)]),
            ("Húzó nap", [("Húzódzkodás", "lats", 4), ("Döntött törzsű evezés", "lats", 3), ("Bicepsz rúddal", "biceps", 3)]),
            ("Utazós törzs", [("Plank", "abs", 3), ("Lábemelés", "abs", 3)]),
            ("Váll és kar", [("Oldalemelés", "delts", 4), ("Tricepsz letolás", "triceps", 3), ("Kalapács bicepsz", "biceps", 3)]),
            ("Üres vázlat", []),
            ("Teljes test, rövid", [("Felhúzás", "hamstrings", 3), ("Fekvenyomás", "chest", 3), ("Lehúzás", "lats", 3)]),
        ]
        let rows: [[String: Any]] = plans.enumerated().map { i, p in
            ["id": String(format: "c5000000-0000-4000-8000-0000000000%02d", i), "name": p.0,
             "exercises": p.1.map { e in
                 ["name": e.0, "muscle": e.1, "warmupSets": 0, "workingSets": e.2, "repMin": 8, "repMax": 12, "targetRIR": 2,
                  "restSeconds": 120, "technique": "normal"] as [String: Any]
             }]
        }
        guard let data = try? JSONSerialization.data(withJSONObject: rows),
              let decoded = try? JSONDecoder().decode([WireCustomWorkout].self, from: data) else { return [] }
        return decoded
    }()
}
#endif
