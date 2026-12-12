import Foundation

/// The three daily scores of the new Ma page (spec §5.4, `mezo-r36n9.288.3`), in the owner's names.
public enum ScoreKind: String, CaseIterable, Sendable, Identifiable {
    case terheles, regeneracio, alvas
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .terheles: "Terhelés"
        case .regeneracio: "Regeneráció"
        case .alvas: "Alvás"
        }
    }
}

/// One ring as the page draws it. `percent` nil = no data (never 0); Terhelés may exceed 100.
public struct ScoreRing: Sendable, Equatable, Identifiable {
    public let kind: ScoreKind
    public let percent: Int?
    /// Terhelés target band in percent.
    public let band: ClosedRange<Int>?
    /// The line under the Ma ring.
    public let caption: String
    /// The whole ring as one VoiceOver sentence.
    public let accessibility: String

    public var id: String { kind.rawValue }
    /// The arc's share of the circle, capped at a full turn.
    public var fraction: Double? { percent.map { min(Double($0) / 100, 1) } }
    public var over: Bool { (percent ?? 0) > 100 }
}

private let noData = "Nincs mai adat"

/// 466 → „7 ó 46 p", 45 → „45 p".
public func sleepDuration(_ minutes: Int) -> String {
    minutes >= 60 ? "\(minutes / 60) ó \(minutes % 60) p" : "\(minutes) p"
}

/// The three rings of a day's brief, always in the order Terhelés, Regeneráció, Alvás. No brief → three no-data rings.
public func dailyScores(_ brief: Brief?) -> [ScoreRing] {
    [terhelesRing(brief), regeneracioRing(brief), alvasRing(brief)]
}

private func terhelesRing(_ brief: Brief?) -> ScoreRing {
    guard let t = brief?.terheles, t.state != .nodata, let score = t.score else {
        return ScoreRing(kind: .terheles, percent: nil, band: nil, caption: noData,
                         accessibility: "Terhelés: ma még nincs adat")
    }
    if let lo = t.targetMin, let hi = t.targetMax, lo <= hi {
        let where_: String = switch t.state {
        case .under: "a cél alatt"
        case .over: "a cél felett"
        default: "a célsávban"
        }
        return ScoreRing(kind: .terheles, percent: score, band: lo...hi,
                         caption: "Mai cél \(lo)–\(hi) %",
                         accessibility: "Terhelés: \(score) százalék, \(where_), mai cél \(lo)–\(hi) százalék")
    }
    return ScoreRing(kind: .terheles, percent: score, band: nil, caption: "Ma még nincs cél",
                     accessibility: "Terhelés: \(score) százalék, mai cél még nincs")
}

private func regeneracioRing(_ brief: Brief?) -> ScoreRing {
    guard let brief else {
        return ScoreRing(kind: .regeneracio, percent: nil, band: nil, caption: noData,
                         accessibility: "Regeneráció: ma még nincs adat")
    }
    let m = brief.metric(.forma)
    guard let score = m.score else {
        return ScoreRing(kind: .regeneracio, percent: nil, band: nil, caption: noData,
                         accessibility: "Regeneráció: ma még nincs adat")
    }
    // „Becslés, 2 adatból" is cut off under the small ring of Ma; the score's own page shows it whole
    let caption = brief.regeneracio?.state == .estimate ? "Becslés"
        : (m.caption?.isEmpty == false ? m.caption : nil) ?? (m.headline.isEmpty ? "" : m.headline)
    return ScoreRing(kind: .regeneracio, percent: score, band: nil, caption: caption,
                     accessibility: "Regeneráció: \(score) százalék. \(caption)")
}

private func alvasRing(_ brief: Brief?) -> ScoreRing {
    let sleep = brief?.day.sleep
    guard let score = brief?.metric(.alvas).score else {
        return ScoreRing(kind: .alvas, percent: nil, band: nil, caption: noData,
                         accessibility: "Alvás: ma még nincs adat")
    }
    let caption = sleep.map { sleepDuration($0.totalMin) } ?? ""
    return ScoreRing(kind: .alvas, percent: score, band: nil, caption: caption,
                     accessibility: "Alvás: \(score) százalék" + (caption.isEmpty ? "" : ", \(caption)"))
}
