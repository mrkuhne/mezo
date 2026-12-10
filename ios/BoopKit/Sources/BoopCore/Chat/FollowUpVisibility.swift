import Foundation

/// Whether the suggested next questions above the composer show while he scrolls the chat (mezo-r36n9.335). Scrolling
/// up through older lines makes them step aside so they never cover the text he is reading; scrolling down brings them
/// back, and near the bottom they always show. A turn counts only after `turn` points from the furthest point of the
/// current run, so a rubber-band or a streaming re-layout does not make them flicker.
public struct FollowUpVisibility: Equatable, Sendable {
    public private(set) var shown = true
    private var anchor: Double?

    /// Within this distance of the bottom they always show.
    public static let nearBottom = 60.0
    /// How far he has to scroll against the current run before they flip.
    public static let turn = 24.0

    public init() {}

    /// `offset` grows as he scrolls down; `distanceToBottom` is how far the view is from resting on the newest line.
    public mutating func scrolled(offset: Double, distanceToBottom: Double) {
        if distanceToBottom <= Self.nearBottom {
            shown = true
            anchor = offset
            return
        }
        guard let start = anchor else { anchor = offset; return }
        if shown {
            if offset < start - Self.turn { shown = false; anchor = offset } else { anchor = max(start, offset) }
        } else {
            if offset > start + Self.turn { shown = true; anchor = offset } else { anchor = min(start, offset) }
        }
    }
}
