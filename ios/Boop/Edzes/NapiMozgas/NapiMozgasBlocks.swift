import BoopCore
import BoopDesign
import SwiftUI

let clockFormat: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    f.timeZone = EdzesFulBuild.calendar.timeZone
    return f
}()

/// „20:31–21:57”, or nil when the block carries no clock time.
func movementSpan(_ b: MovementBlock) -> String? {
    guard let s = b.startAt else { return nil }
    guard let e = b.endAt else { return clockFormat.string(from: s) }
    return "\(clockFormat.string(from: s))–\(clockFormat.string(from: e))"
}

