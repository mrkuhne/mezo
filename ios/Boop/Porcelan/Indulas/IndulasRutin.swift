import Foundation
import BoopCore

/// Page 18's Rutin, pre-filled with what the first run already asked: the goal, its tempo and target, the lifestyle
/// and the sleep anchor. Everything else is the wizard's own default, asked on its own pages.
func indulasRutinDraft(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, activity: TDActivity, wake: Bool,
                       anchor: Date, calendar: Calendar = .current) -> RutinDraft {
    var d = RutinDraft()
    switch trajectory {
    case .cut: d.goal = .cut
    case .maintain: d.goal = .maintain
    case .bulk: d.goal = .leanBulk
    }
    d.paceIndex = trajectory == .maintain ? 1 : (TDTempo.allCases.firstIndex(of: tempo) ?? 1)
    d.targetWeightKg = trajectory == .maintain ? nil : targetKg
    d.activity = activity.level - 1
    let c = calendar.dateComponents([.hour, .minute], from: anchor)
    let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
    d.anchor = wake ? "WAKE" : "BED"
    if wake { d.wake = minute } else { d.bed = minute }
    return d
}
