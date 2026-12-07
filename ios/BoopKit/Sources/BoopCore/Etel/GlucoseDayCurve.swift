import Foundation

// The Kaja page's estimated glucose day line (mezo-r36n9.288.8, spec §5.6): every meal with a known band adds its plate's
// bump at its time; overlapping bumps add up. No number ever reaches the screen — this is a shape, labelled „becsült”.

/// Height of a band's bump (0…1 of the chart): low 0.28, mid 0.55, high 0.95.
public func glucoseBumpHeight(_ band: GlucoseLevel) -> Double {
    switch band { case .low: 0.28; case .mid: 0.55; case .high: 0.95 }
}

/// One bump `t` hours after a meal: a 0.7 h sine rise, then an exponential fall; nothing after 3 h.
public func glucoseBump(_ t: Double, height: Double) -> Double {
    guard t >= 0, t <= 3 else { return 0 }
    if t <= 0.7 { return height * sin(t / 0.7 * .pi / 2) }
    return height * exp(-1.4 * (t - 0.7))
}

/// Sampled day curve from `from` to `to` (hours of the day) every `step` h. Capped at 1.1. A meal whose band is unknown
/// leaves `nil` points within half an hour of it — a gap, never a flat line.
public func glucoseDayCurve(meals: [(at: Double, band: GlucoseLevel?)], from: Double, to: Double,
                            step: Double) -> [Double?] {
    guard step > 0, to >= from else { return [] }
    let count = Int(((to - from) / step).rounded()) + 1
    return (0..<count).map { i in
        let h = from + Double(i) * step
        if meals.contains(where: { $0.band == nil && abs(h - $0.at) <= 0.5 }) { return nil }
        let sum = meals.reduce(0.0) { acc, m in
            guard let band = m.band else { return acc }
            return acc + glucoseBump(h - m.at, height: glucoseBumpHeight(band))
        }
        return min(1.1, sum)
    }
}
