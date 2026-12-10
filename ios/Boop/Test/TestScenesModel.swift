import Foundation

/// The three scenes of the Test tab, in their fixed order (owner 2026-12-10: Alvás, Súly, Testadatok — equal weight).
enum TestScene: String, CaseIterable, Identifiable {
    case sleep, weight, body
    var id: String { rawValue }
}

/// What the Testadatok scene says, worked out from the store's plain values (mezo-r36n9.342).
struct TestBodyScene: Equatable {
    /// „2 183" or „–" before the first day's energy arrives.
    let base: String
    /// „Tanult alap · mai keret 2 049 kcal".
    let sourceLine: String?
    /// The quiet line under it: no goal yet, sleep need, missing data, how old the data is.
    let footnote: String?
    /// True when data is missing: the button starts the guided setup instead of opening the page.
    let wizard: Bool
    var primaryLabel: String { wizard ? "Kitöltöm lépésről lépésre" : "Megnyitom" }
}

func testBodyScene(baseKcal: Int?, targetKcal: Int?, learned: Bool, hasGoal: Bool, missing: Int, needMin: Int?,
                   ageText: String?) -> TestBodyScene {
    var notes: [String] = []
    if !hasGoal { notes.append("Még nincs célod") }
    if let needMin { notes.append("alvásigény \(tdNeedText(needMin))") }
    if missing > 0 { notes.append("\(missing) adat hiányzik") }
    if let ageText { notes.append(ageText) }
    return TestBodyScene(
        base: baseKcal.map(tdKcal) ?? "–",
        sourceLine: targetKcal.map { (learned ? "Tanult alap" : "Képlet szerint") + " · mai keret \(tdKcal($0)) kcal" },
        footnote: notes.isEmpty ? nil : notes.joined(separator: " · "),
        wizard: missing > 0)
}
