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

    @Test func testDecode_record_percentOptional() throws {
        let json = """
        {"available":true,"experts":["edzo","doki"],"opinionCount":0,"closed":[],"opinions":[],"records":[
          {"expertKey":"edzo","total":12,"hits":9,"percent":75,"recent":[true,true,false,true,true,true,false,true,true,true]},
          {"expertKey":"doki","total":4,"hits":3,"recent":[true,false,true,true]}]}
        """
        let page = try JSONDecoder().decode(SzakertokPageData.self, from: Data(json.utf8))
        #expect(page.records.count == 2)
        #expect(page.records[0].percent == 75 && page.records[0].recent.count == 10)
        #expect(page.records[1].percent == nil && page.records[1].total == 4 && page.records[1].hits == 3)
    }

    @Test func testDecode_predictionCards_keepNoteValueAndRecent() throws {
        let json = """
        {"available":true,"day":"2026-12-11","cards":[
          {"kind":"PREDICTION_NEW","expertKey":"edzo","answered":false,"predictionId":"p1","title":"Boop · az Edződ jósol",
           "body":"Holnap gyengébb leszel.","value":"< 6","metricLabel":"óra alvás","note":"Holnapután reggel kiderül."},
          {"kind":"PREDICTION_RESULT","expertKey":"edzo","answered":false,"predictionId":"p2","value":"Bejött","note":"mért: 5,7 óra",
           "recent":[true,false,true],"total":3,"hits":2}]}
        """
        let cards = try JSONDecoder().decode(SzakertokToday.self, from: Data(json.utf8)).cards
        #expect(cards[0].kind == .predictionNew && cards[0].value == "< 6" && cards[0].note == "Holnapután reggel kiderül.")
        #expect(cards[1].kind == .predictionResult && cards[1].recent == [true, false, true] && cards[1].hits == 2)
        #expect(cards[1].id == "PREDICTION_RESULT|p2")
    }

    @Test func testDecode_waitingCardAndPageStatus() throws {
        let status = #"{"needed":4,"waiting":true,"metrics":[{"key":"sleep_avg","label":"alvás","covered":2},{"key":"energy","label":"energia","covered":0},{"label":"x"}]}"#
        let json = """
        {"available":true,"day":"2026-12-11","cards":[{"kind":"WAITING","expertKey":"boop","answered":false,"value":"2/4","dataStatus":\(status)}]}
        """
        let card = try JSONDecoder().decode(SzakertokToday.self, from: Data(json.utf8)).cards[0]
        #expect(card.kind == .waiting)
        let s = try #require(card.dataStatus)
        #expect(s.needed == 4 && s.waiting && s.metrics.count == 2 && s.best == 2)
        #expect(s.line == "Adatra vár: két hétből 4 nap kell, most 2.")
        #expect(s.metrics[0].spoken(needed: s.needed) == "alvás: 14 napból 2, 4 kell")
        let page = try JSONDecoder().decode(SzakertokPageData.self, from: Data(#"{"available":true,"dataStatus":\#(status)}"#.utf8))
        #expect(page.dataStatus?.needed == 4)
        #expect(try JSONDecoder().decode(SzakertokPageData.self, from: Data(#"{"available":true}"#.utf8)).dataStatus == nil)
    }

    @Test func testDecode_readyCard_pagePredictionsAndClosedMeans() throws {
        let today = try JSONDecoder().decode(SzakertokToday.self, from: Data(#"{"available":true,"day":"2026-12-11","cards":[{"kind":"WAITING","expertKey":"boop","answered":false,"ready":true,"value":"Az első kísérlet és jóslat úton van"},{"kind":"WAITING","expertKey":"boop"}]}"#.utf8))
        #expect(today.cards.map(\.ready) == [true, false])
        let json = """
        {"available":true,"closed":[{"id":"e1","expertKey":"edzo","title":"Séta","totalDays":14,"yesMean":7.4,"noMean":6.6}],
         "predictions":[{"id":"p1","expertKey":"edzo","status":"pending","value":"< 6","metricLabel":"óra alvás","note":"Holnap reggel kiderül."},
                        {"id":"p2","expertKey":"doki","status":"hit"},{"id":"p3","expertKey":"doki","status":"maybe"},{"expertKey":"doki","status":"miss"}]}
        """
        let page = try JSONDecoder().decode(SzakertokPageData.self, from: Data(json.utf8))
        #expect(page.closed.first?.yesMean == 7.4 && page.closed.first?.noMean == 6.6)
        #expect(page.predictions.map(\.id) == ["p1", "p2"])
        #expect(page.predictions.first?.status == .pending && page.predictions.first?.value == "< 6")
        #expect(try JSONDecoder().decode(SzakertokPageData.self, from: Data(#"{"available":true}"#.utf8)).predictions.isEmpty)
    }

    // MARK: Boop's weekly predictions (mezo-r36n9.457)

    @Test func testDecode_weeklyCard_halves() throws {
        let json = """
        {"available":true,"day":"2026-12-14","cards":[{"kind":"WEEKLY","expertKey":"boop","answered":false,
          "result":{"predictionId":"w1","sentence":"A heti alvásátlagod 7 óra fölött lesz.","value":"> 7","note":"7,1 óra lett","hit":true,"feedback":"up"},
          "prediction":{"predictionId":"w2","sentence":"Legalább 4 edzés lesz.","value":"> 3","metricLabel":"edzés a héten","baseline":"múlt héten 3","note":"hétfő reggel kiderül"},
          "more":1}]}
        """
        let card = try JSONDecoder().decode(SzakertokToday.self, from: Data(json.utf8)).cards[0]
        #expect(card.kind == .weekly && card.expert == .boop)
        #expect(card.result?.predictionId == "w1" && card.result?.hit == true && card.result?.feedback == .up)
        #expect(card.result?.note == "7,1 óra lett")
        #expect(card.prediction?.baseline == "múlt héten 3" && card.prediction?.hit == nil && card.prediction?.feedback == nil)
        #expect(card.more == 1)
    }

    @Test func testDecode_prediction_withoutNewFields_defaults() throws {
        let json = #"{"available":true,"predictions":[{"id":"p1","expertKey":"edzo","status":"pending","value":"< 6,5"}]}"#
        let p = try JSONDecoder().decode(SzakertokPageData.self, from: Data(json.utf8)).predictions[0]
        #expect(p.weekly == false && p.baseline == nil && p.feedback == nil)
    }

    @Test func testDecode_weeklyPrediction_unknownFeedbackIgnored() throws {
        let json = #"{"available":true,"predictions":[{"id":"w1","expertKey":"boop","status":"hit","weekly":true,"baseline":"múlt héten 6,9","feedback":"meh"}]}"#
        let p = try JSONDecoder().decode(SzakertokPageData.self, from: Data(json.utf8)).predictions[0]
        #expect(p.weekly && p.baseline == "múlt héten 6,9" && p.feedback == nil)
    }
}

