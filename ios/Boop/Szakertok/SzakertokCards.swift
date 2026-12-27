import SwiftUI
import BoopCore
import BoopDesign

// The cards of the „Szakértők” row (mezo-r36n9.362), built like the Heti tanulás scene under it. S1 drew the
// „Így van?” question (CONFIRM) and the quiet fallback (RECORD); S2 adds the experiment's tick (with the one-tap row
// for the missing measurement), the offer and the result; S3 adds the two prediction cards and the best expert's record.

// MARK: - Pieces

/// „14 napból 5 kész, 1 kihagyva, a 6. nap válaszra vár” — the dot row read as one sentence.
func szDaysLabel(_ days: [SzDayState]) -> String {
    let done = days.filter { $0 == .done }.count, missed = days.filter { $0 == .missed }.count
    var s = "\(days.count) napból \(done) kész, \(missed) kihagyva"
    if let i = days.firstIndex(of: .pending) { s += ", a \(i + 1). nap válaszra vár" }
    return s
}

/// „7,5” — hours with the decimal comma.
func szHours(_ h: Double) -> String { String(format: "%.1f", h).replacingOccurrences(of: ".", with: ",") }

