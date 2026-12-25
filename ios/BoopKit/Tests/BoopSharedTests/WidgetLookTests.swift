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

    @Test func anItemWithoutAFigureStillReadsTheSwitch() {
        #expect(WidgetLook.decode(Data(#"{"porcelan":true}"#.utf8)) == WidgetLook(porcelan: true, sex: nil))
    }
}
