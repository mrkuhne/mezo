import Foundation
import Testing
@testable import BoopShared

struct WidgetLookTests {
    @Test func nothingStoredIsTheShippingLook() {
        #expect(WidgetLook.decode(nil) == WidgetLook(porcelan: false, sex: nil))
        #expect(WidgetLook.decode(Data("not json".utf8)) == .shipping)
    }

    @Test func theSwitchAndTheFigureSurviveTheRoundTrip() throws {
        let look = WidgetLook(porcelan: true, sex: "F")
        #expect(WidgetLook.decode(try WidgetLook.encode(look)) == look)
    }

    @Test func theSwitchOffStoresNothingOfTheProfile() {
        #expect(WidgetLook.next(on: false, sex: "F", stored: WidgetLook(porcelan: true, sex: "F")) == .shipping)
    }

    @Test func anUnknownFigureKeepsTheStoredOne() {
        // a launch with no net, or before the profile has loaded: the character stays on the widget
        #expect(WidgetLook.next(on: true, sex: nil, stored: WidgetLook(porcelan: true, sex: "M")) == WidgetLook(porcelan: true, sex: "M"))
        #expect(WidgetLook.next(on: true, sex: nil, stored: .shipping) == WidgetLook(porcelan: true, sex: nil))
    }

    @Test func aKnownFigureReplacesTheStoredOne() {
        #expect(WidgetLook.next(on: true, sex: "F", stored: WidgetLook(porcelan: true, sex: "M")) == WidgetLook(porcelan: true, sex: "F"))
    }

    @Test func anItemWithoutAFigureStillReadsTheSwitch() {
        #expect(WidgetLook.decode(Data(#"{"porcelan":true}"#.utf8)) == WidgetLook(porcelan: true, sex: nil))
    }
}
