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

    @Test func scrollingDownBringsThemBackMidConversation() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 300)
        scroll(&v, to: bottom - 800)
        #expect(!v.shown)
        scroll(&v, to: bottom - 750)
        #expect(v.shown)
    }

    @Test func theTurnIsMeasuredFromTheFurthestPoint() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 300)
        scroll(&v, to: bottom - 900)  // hidden, furthest up so far
        scroll(&v, to: bottom - 1_200)
        scroll(&v, to: bottom - 1_190) // a 10-point drift back is not a turn
        #expect(!v.shown)
        scroll(&v, to: bottom - 1_150)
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

    @Test func coastingDownBringsThemBack() {
        var v = FollowUpVisibility()
        scroll(&v, to: bottom - 600)
        scroll(&v, to: bottom - 1_000)
        #expect(!v.shown)
        v.scrolled(offset: bottom - 950, distanceToBottom: 950, dragging: false)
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
}
