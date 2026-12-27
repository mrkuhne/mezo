import SwiftUI
import BoopCore
import BoopDesign

/// The player's Rekordok sheet (spec 2026-11-30 §5.8–5.9, mezo-r36n9.235): the day's record, the all-time best, the
/// block's days on one weight scale, and the all-time numbers. What it says is decided in `RecordsSheetModel`.
struct RecordsSheet: View {
    let name: String
    let hue: Hue
    let model: RecordsSheetModel
    /// Loads the all-time numbers; they load again here after a failure.
    let onAppearLoad: () async -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        Group {
            // Átépítés 17: the Porcelán face (`Porcelan/EdzesAloldalak/PRecordsSheet.swift`), same model.
            PRecordsFace(name: name, model: model)
        }
        .task { await onAppearLoad() }
    }

// MARK: 4 · the all-time numbers

    private static let failedLine = "Ezek most nem töltődtek be."

}

#if DEBUG
/// Example states for the simulator; every number is invented.
/// `-previewEdzesSheet records -previewRekord nap|elso|kozos|tolt|hiba|regi|ures`: the sheet in that state.
/// `-previewEdzesStep rest -previewRekordVerdict nap|ossz`: the rest card with a day or an all-time record.
/// `-previewEdzesCeremony none -previewRekord zaras`: the closing rows with both labels.
/// `-previewEdzesPlayer YES -previewRekordBar YES`: today's preview gets invented bars, to tap through every case: the
/// first exercise has a Monday record at last time's weight and an all-time best 5 kg above it, the others share one
/// all-time best at last time's weight.
enum RecordsDemo {
    static func withBars(_ session: WorkoutSession) -> WorkoutSession? {
        guard UserDefaults.standard.bool(forKey: "previewRekordBar"),
              session.all.first?.recordBaseline == nil else { return nil }
        let exercises = session.all.enumerated().map { i, e in
            let kg = e.bestKg ?? 20, reps = e.bestReps ?? 8
            let bar = RecordSet(weightKg: kg, reps: reps, date: "2026-11-23")
            let baseline = i == 0
                ? RecordBaseline(scope: .day, source: .day,
                                 allTimeBest: RecordSet(weightKg: kg + 5, reps: reps, date: "2026-09-14"),
                                 days: [RecordDay(templateSessionId: UUID(), dayLabel: "Hét", isCurrent: true, best: bar),
                                        RecordDay(templateSessionId: UUID(), dayLabel: "Csü", isCurrent: false,
                                                  best: RecordSet(weightKg: kg - 5, reps: reps + 1, date: "2026-11-26"))])
                : RecordBaseline(scope: .shared, source: .shared, allTimeBest: bar)
            return PlannedExercise(id: e.id, name: e.name, muscle: e.muscle, type: .compound, sets: e.planned,
                                   warmupCount: 0, workingCount: e.planned.count, repMin: 6, repMax: 12, targetRIR: 2,
                                   lastWeek: LastWeekSet(weightKg: kg, reps: reps, rir: 2), note: e.note,
                                   technique: e.technique, challenge: e.challenge ?? false,
                                   challengeBest: e.challengeBest, catalogId: e.catalogId, recordBaseline: baseline)
        }
        var barred = session
        barred.apply(plan: TodayWorkout(templateSessionId: session.templateSessionId, exercises: exercises))
        return barred
    }

    private static let state = UserDefaults.standard.string(forKey: "previewRekord")
    private static let verdict = UserDefaults.standard.string(forKey: "previewRekordVerdict")

    static var model: RecordsSheetModel? { state.flatMap { model($0) } }

    static func model(_ state: String) -> RecordsSheetModel? {
        func best(_ kg: Double, _ reps: Int, _ date: String) -> RecordSet { RecordSet(weightKg: kg, reps: reps, date: date) }
        func day(_ label: String, _ best: RecordSet?, current: Bool = false) -> RecordDay {
            RecordDay(templateSessionId: UUID(), dayLabel: label, isCurrent: current, best: best)
        }
        let allTime = best(87.5, 6, "2026-09-14"), thursday = day("Csü", best(75, 9, "2026-11-26"))
        let week = RecordBaseline(scope: .day, source: .day, allTimeBest: allTime,
                                  days: [day("Hét", best(82.5, 8, "2026-11-23"), current: true), thursday,
                                         day("Szo", nil)])
        let numbers = RecordsLoad.loaded([
            ExerciseRecord(name: "Evezés", muscle: "back", type: .compound, bestSet: allTime, bestE1rm: 105,
                           bestE1rmSet: allTime, bestSessionVolumeKg: 2640, bestSessionVolumeDate: "2026-10-19",
                           totalVolume: 48000, totalSets: 78, totalReps: 620, sessionCount: 24)
        ])
        let shown: (RecordBaseline?, RecordsLoad)
        switch state {
        case "nap": shown = (week, numbers)
        case "elso":
            shown = (RecordBaseline(scope: .day, source: .firstOnDay, allTimeBest: allTime,
                                    days: [day("Hét", nil, current: true), thursday]), numbers)
        case "kozos": shown = (RecordBaseline(scope: .shared, source: .shared, allTimeBest: allTime), numbers)
        case "tolt": shown = (week, .loading)
        case "hiba": shown = (week, .failed)
        case "regi": shown = (nil, numbers)
        case "ures": shown = (RecordBaseline(scope: .shared, source: .shared), .loaded([]))
        default: return nil
        }
        return RecordsSheetModel(
            exercise: SessionExercise(id: UUID(), name: "Evezés", muscle: "back", planned: [], recordBaseline: shown.0),
            records: shown.1, today: "2026-11-30")
    }

    static func rest(_ set: SessionSet) -> SessionSet {
        guard let verdict else { return set }
        var set = set
        set.verdict = .record
        let day = verdict == "nap"
        set.kg = day ? 85 : 90
        set.reps = day ? 8 : 6
        set.recordMark = day ? RecordMark(level: .day, previousKg: 82.5, previousReps: 8, dayLabel: "Hét")
                             : RecordMark(level: .allTime, previousKg: 87.5, previousReps: 6)
        return set
    }

    static var closing: [WorkoutRecord]? {
        guard state == "zaras" else { return nil }
        return [WorkoutRecord(name: "Evezés", value: "85 kg × 8", before: "82,5 kg × 8", label: "Hétfői rekord"),
                WorkoutRecord(name: "Húzódzkodás súllyal", value: "12,5 kg × 8", before: "10 kg × 8",
                              label: "Összesített csúcs")]
    }
}
#endif
