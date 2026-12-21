import Foundation
import BoopCore

// Testadatok és célok (`mezo-r36n9.288.29`, Átépítés 25 `mezo-r36n9.421.31`): what a body-value editor starts from and
// what its save sends. One pure value shared by both looks' sheets (`TDEditSheet`, `PTDEditSheet`), so the defaults,
// the rounding and the payload can never drift apart.

/// The editable body values of one sheet: filled from the profile (or a recent Apple Health body fat), turned into
/// the one `TDProfileEdit` the editor saves.
struct TDEditDraft: Equatable {
    var male = true
    var birth = Calendar.current.date(from: DateComponents(year: 1990, month: 1, day: 1)) ?? Date()
    var height = 175.0
    var fat = 18.0
    var fatOn = true
    var activity: TDActivity = .mixed

    init() {}

    /// The sheet's starting values: his saved ones, else a recent Health body fat, else the defaults above. The body-fat
    /// editor always opens with the value switched on.
    init(profile p: TDProfile?, healthFat: Double?, editor: TDEditor) {
        male = p?.sex != "F"
        if let b = p?.birthDate.flatMap(tdDate) { birth = b }
        if let h = p?.heightCm { height = h.rounded() }
        if let f = p?.bodyFatPct { fat = f } else if let h = healthFat { fat = h }
        fatOn = p?.bodyFatPct != nil || editor == .bodyFat
        if let a = p?.activityLevel.flatMap(TDActivity.init(rawValue:)) { activity = a }
    }

    /// The one change the editor saves (the anchor is not a profile value: it lives in the season's draft).
    func edit(for editor: TDEditor) -> TDProfileEdit {
        var edit = TDProfileEdit()
        switch editor {
        case .sex: edit.sex = male ? "M" : "F"
        case .birth: edit.birthDate = tdDayString(birth)
        case .height: edit.heightCm = height
        case .bodyFat: if fatOn { edit.bodyFatPct = (fat * 10).rounded() / 10 } else { edit.clearBodyFat = true }
        case .activity: edit.activityLevel = activity.rawValue
        case .anchor: break
        }
        return edit
    }
}
