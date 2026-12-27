// The rule of the stars of the ceremonial pages (mezo-r36n9.240): how each of the five is filled, and how it is spoken.
// The stars themselves are drawn by the pages (`PZarasStars`).

public enum StarFill: Equatable, Sendable {
    case outline, half, full

    /// How star `index` (0…4) is drawn for a result in halves.
    public static func of(_ stars: Double, at index: Int) -> StarFill {
        let v = stars - Double(index)
        return v >= 1 ? .full : v >= 0.5 ? .half : .outline
    }
}

/// How VoiceOver reads a result out of five.
public func starsSpoken(_ stars: Double) -> String {
    if stars == 0.5 { return "Fél csillag az ötből" }
    let whole = Int(stars)
    return stars == Double(whole) ? "\(whole) csillag az ötből" : "\(whole) és fél csillag az ötből"
}
