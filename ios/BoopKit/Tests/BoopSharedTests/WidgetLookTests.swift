import Foundation
import Testing
import BoopShared

/// The character's sex field on its way to the widgets (rebuild row 31, `mezo-r36n9.421.77`).
struct WidgetLookTests {
    @Test func nothingStoredOrUnreadableDataIsNoFigure() {
        #expect(WidgetLook.decode(nil) == WidgetLook(sex: nil))
        #expect(WidgetLook.decode(Data("not json".utf8)) == .shipping)
    }

    @Test func theItemSurvivesTheRoundTrip() throws {
        let look = WidgetLook(sex: "F")
        #expect(WidgetLook.decode(try WidgetLook.encode(look)) == look)
    }

    /// An offline launch (the profile has not loaded) must not take the character off the widget.
    @Test func anUnknownSexKeepsTheStoredFigure() {
        #expect(WidgetLook.next(sex: nil, stored: WidgetLook(sex: "M")) == WidgetLook(sex: "M"))
        #expect(WidgetLook.next(sex: nil, stored: .shipping) == .shipping)
    }

    @Test func aKnownSexReplacesTheStoredOne() {
        #expect(WidgetLook.next(sex: "F", stored: WidgetLook(sex: "M")) == WidgetLook(sex: "F"))
    }

    /// Items an older version wrote also hold the old look switch: they still give the figure.
    @Test func anItemOfTheOldVersionKeepsItsFigure() {
        #expect(WidgetLook.decode(Data(#"{"porcelan":true,"sex":"F"}"#.utf8)) == WidgetLook(sex: "F"))
        #expect(WidgetLook.decode(Data(#"{"porcelan":false}"#.utf8)) == .shipping)
    }
}
