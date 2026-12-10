import Foundation

/// Whether the suggested next questions above the composer show while he scrolls the chat (mezo-r36n9.335). Pulling
/// the chat up through older lines with his finger makes them step aside so they never cover the text he is reading;
/// scrolling down brings them back, and near the bottom they always show. They hide only while his finger drags and
/// only after `hideAfter` points, so a fling's rubber-band bounce or its coasting never makes them vanish; they come
/// back after `showAfter` points down, however the chat moves.
public struct FollowUpVisibility: Equatable, Sendable {
    public private(set) var shown = true
    private var anchor: Double?

    /// Within this distance of the bottom they always show.
    public static let nearBottom = 60.0
    /// How far he has to drag up before they step aside.
    public static let hideAfter = 60.0
    /// How far the chat has to move down before they come back.
    public static let showAfter = 24.0

    public init() {}

    /// `offset` grows as he scrolls down; `distanceToBottom` is how far the view is from resting on the newest line;
    /// `dragging` is true while his finger is on the chat.
    public mutating func scrolled(offset: Double, distanceToBottom: Double, dragging: Bool = true) {
        if distanceToBottom <= Self.nearBottom {
            shown = true
            anchor = offset
            return
        }
        guard let start = anchor else { anchor = offset; return }
        if shown {
            if !dragging { anchor = offset; return }
            if offset < start - Self.hideAfter { shown = false; anchor = offset } else { anchor = max(start, offset) }
        } else {
            if offset > start + Self.showAfter { shown = true; anchor = offset } else { anchor = min(start, offset) }
        }
    }
}
