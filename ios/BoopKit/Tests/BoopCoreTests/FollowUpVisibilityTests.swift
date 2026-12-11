import Testing
@testable import BoopCore

/// mezo-r36n9.335 — the suggested next questions step aside while he scrolls back through the chat.
struct FollowUpVisibilityTests {
    /// Offsets grow downward; `bottom` is the offset where the last line rests above the composer.
    let bottom = 2_000.0

    func scroll(_ v: inout FollowUpVisibility, to offset: Double) {
        v.scrolled(offset: offset, distanceToBottom: bottom - offset)
    }

    @Test func shownAtTheStart() {
        #expect(FollowUpVisibility().shown)
    }

    @Test func scrollingUpHidesThem() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom)
        scroll(&v, to: bottom - 100)
        scroll(&v, to: bottom - 200)
        #expect(!v.shown)
    }

    @Test func aSmallNudgeUpDoesNotHide() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 200)
        scroll(&v, to: bottom - 210)
        #expect(v.shown)
    }

    /// mezo-r36n9.383: scrolling down mid-conversation keeps them out of the way; only the bottom brings them back.
    @Test func scrollingDownMidConversationKeepsThemHidden() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 300)
        scroll(&v, to: bottom - 800)
        #expect(!v.shown)
        scroll(&v, to: bottom - 750)
        scroll(&v, to: bottom - 400)
        scroll(&v, to: bottom - 100)
        #expect(!v.shown)
        scroll(&v, to: bottom - 40)
        #expect(v.shown)
    }

    @Test func aShortDragUpDoesNotHideYet() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 200)
        scroll(&v, to: bottom - 245)
        #expect(v.shown)
    }

    /// A hard fling down overshoots and springs back up by itself: no finger, so they stay.
    @Test func aFlingsBounceAndCoastNeverHide() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 900)
        for offset in stride(from: bottom - 600, through: bottom - 900, by: -50) {
            v.scrolled(offset: offset, distanceToBottom: bottom - offset, dragging: false)
        }
        #expect(v.shown)
        // The finger comes back and pulls up: measured from where it landed, not from before the bounce.
        scroll(&v, to: bottom - 930)
        #expect(v.shown)
        scroll(&v, to: bottom - 980)
        #expect(!v.shown)
    }

    @Test func coastingDownMidConversationKeepsThemHidden() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 600)
        scroll(&v, to: bottom - 1_000)
        #expect(!v.shown)
        v.scrolled(offset: bottom - 500, distanceToBottom: 500, dragging: false)
        #expect(!v.shown)
        v.scrolled(offset: bottom, distanceToBottom: 0, dragging: false)
        #expect(v.shown)
    }

    @Test func nearTheBottomTheyAlwaysShow() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 800)
        scroll(&v, to: bottom - 1_000)
        #expect(!v.shown)
        // A rubber-band at the bottom moves up a little: still shown.
        scroll(&v, to: bottom - 30)
        #expect(v.shown)
        scroll(&v, to: bottom - 50)
        #expect(v.shown)
    }

    /// mezo-r36n9.387: the caller widens "near the bottom" by the suggestions' room, so they return once the last line shows.
    @Test func aWiderBottomBringsThemBackEarlier() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 300)
        scroll(&v, to: bottom - 800)
        #expect(!v.shown)
        v.scrolled(offset: bottom - 300, distanceToBottom: 300, nearBottom: 216)
        #expect(!v.shown)
        v.scrolled(offset: bottom - 200, distanceToBottom: 200, nearBottom: 216)
        #expect(v.shown)
    }

    /// mezo-r36n9.390: a fast flick up — a short touch, then the coast (counted as his motion) — hides them.
    @Test func aFastFlickUpHidesThem() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 300)
        scroll(&v, to: bottom - 330) // the finger leaves after 30 points
        for offset in stride(from: bottom - 400, through: bottom - 1_200, by: -100) {
            scroll(&v, to: offset)   // the coast
        }
        #expect(!v.shown)
    }
}
