import Foundation
import Testing
@testable import BoopCore

struct SzakertokWireTests {
    @Test func testDecode_dropsUnknownKind() throws {
        let json = """
        {"available":true,"day":"2026-12-11","cards":[
          {"kind":"HOLOGRAM","expertKey":"edzo","answered":false},
          {"kind":"CONFIRM","expertKey":"szomnologus","answered":false,"claimId":"c1","title":"Boop · a Szomnológusod szerint","body":"Későn fekszel."}]}
        """
        let today = try JSONDecoder().decode(SzakertokToday.self, from: Data(json.utf8))
        #expect(today.cards.count == 1)
        #expect(today.cards[0].kind == .confirm && today.cards[0].claimId == "c1")
        #expect(today.cards[0].expert == .szomnologus)
    }

    @Test func testDecode_toleratesMissingOptionals() throws {
        let today = try JSONDecoder().decode(SzakertokToday.self, from: Data(#"{"available":true,"day":"2026-12-11","cards":[{"kind":"RECORD","expertKey":"zorp"}]}"#.utf8))
        #expect(today.cards[0].expert == .boop)
        #expect(today.cards[0].answered == false && today.cards[0].body == nil)
        let page = try JSONDecoder().decode(SzakertokPageData.self, from: Data(#"{"available":true}"#.utf8))
        #expect(page.opinions.isEmpty && page.records.isEmpty && page.opinionCount == 0)
    }

    @Test func testDecode_pageKeepsRecordsAndOpinions() throws {
        let json = """
        {"available":true,"experts":["edzo"],"opinionCount":2,"closed":[],"records":[{"expertKey":"edzo","total":12,"hits":9,"percent":75,"recent":[true,false]}],
         "opinions":[{"claimId":"c1","expertKey":"edzo","text":"Erős vagy."},{"expertKey":"edzo"}]}
        """
        let page = try JSONDecoder().decode(SzakertokPageData.self, from: Data(json.utf8))
        #expect(page.opinions.map(\.claimId) == ["c1"])
        #expect(page.records.first?.percent == 75)
    }

    @Test func testDecode_tickCardKeepsDaysAndAsk() throws {
        let json = """
        {"available":true,"day":"2026-12-11","cards":[{"kind":"TICK","expertKey":"szomnologus","answered":false,"experimentId":"e1",
          "dayIndex":3,"totalDays":14,"days":["done","missed","pending","future"],
          "ask":{"metric":"sleep_avg","label":"Hány órát aludtál?","input":"hours","day":"2026-12-11"}}]}
        """
        let card = try JSONDecoder().decode(SzakertokToday.self, from: Data(json.utf8)).cards[0]
        #expect(card.days == [.done, .missed, .pending, .future] && card.dayIndex == 3)
        #expect(card.ask == SzAskData(metric: "sleep_avg", label: "Hány órát aludtál?", input: .hours, day: "2026-12-11"))
    }

    @Test func testDecode_unreadableAsk_isDropped() throws {
        let json = #"{"available":true,"day":"2026-12-11","cards":[{"kind":"TICK","expertKey":"edzo","ask":{"input":"scale"}}]}"#
        #expect(try JSONDecoder().decode(SzakertokToday.self, from: Data(json.utf8)).cards[0].ask == nil)
    }
}
