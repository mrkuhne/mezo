import Foundation

/// Whether the suggested next questions above the composer show while he scrolls the chat (mezo-r36n9.335). Pulling
/// the chat up through older lines with his finger makes them step aside so they never cover the text he is reading;
/// they come back only when the chat is back at its newest line (mezo-r36n9.383: scrolling down mid-conversation used
/// to bring them back over the text). They hide only while his finger drags and only after `hideAfter` points, so a
/// rubber-band bounce or a programmatic scroll never makes them vanish. The caller counts a fling's coast as his motion
/// (mezo-r36n9.390: a fast flick up is mostly coast, so it has to hide them too); the bottom bounce stays inside the
/// near-bottom zone, where they always show.
public struct FollowUpVisibility: Equatable, Sendable {
    public private(set) var shown = true
    private var anchor: Double?

    /// Within this distance of the bottom they always show (the caller adds the room the suggestions take, so they come
    /// back as soon as the last line is in view — mezo-r36n9.387).
    public static let nearBottom = 60.0
    /// How far he has to drag up before they step aside.
    public static let hideAfter = 60.0

    public init() {}

    /// `offset` grows as he scrolls down; `distanceToBottom` is how far the view is from resting on the newest line;
    /// `dragging` is true while he moves the chat (finger down, or his fling coasting); `nearBottom` is how close to the bottom counts as there.
    public mutating func scrolled(offset: Double, distanceToBottom: Double, dragging: Bool = true,
                                  nearBottom: Double = Self.nearBottom) {
        if distanceToBottom <= nearBottom {
            shown = true
            anchor = offset
            return
        }
        guard shown else { return }
        guard let start = anchor, dragging else { anchor = offset; return }
        if offset < start - Self.hideAfter { shown = false; anchor = offset } else { anchor = max(start, offset) }
    }
}
