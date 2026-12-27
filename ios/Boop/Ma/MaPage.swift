import SwiftUI
import BoopCore
import BoopDesign

extension ScoreRing {
}

/// "yyyy-MM-dd" in the device's zone, Gregorian (the wire's day).
func maDayString(_ date: Date) -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current
    let c = cal.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

/// "07:42" in the device's zone.
func maClock(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "HH:mm"
    return f.string(from: date)
}
