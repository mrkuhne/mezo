import Testing
import BoopCore
@testable import Boop

/// Row 4 (`mezo-r36n9.421.30`): the Porcelán Szakértők screens' pure words — Atlas's voice, the Ma card's one line, the
/// three doors' lines, the opinions' council order and a finished experiment's comparison.
struct PSzkTests {
    // MARK: Voice

    @Test func voiceDropsTheOldPrefixAndName() {
        #expect(PSzk.voice("Boop · A héted jóslata") == "A héted jóslata")
        #expect(PSzk.voice("Boop· holnap reggel érkezik") == "Holnap reggel érkezik")
        #expect(PSzk.voice("Boopot kérdezd") == "Atlast kérdezd")
        #expect(PSzk.voice("Boop szerint jó") == "Atlas szerint jó")
        #expect(PSzk.name(.boop) == "Atlas")
        #expect(PSzk.name(.edzo) == "Edző")
    }

    @Test func compareSaysTheTwoMeansInWords() {
        #expect(PSzk.compare("7,4 vs 6,6", metric: "alvásminőség") == "Alvásminőség: 7,4 az igen-napokon, 6,6 a többin")
        #expect(PSzk.compare(nil, metric: "alvásminőség") == "Kevés adat gyűlt össze, hogy mérni lehessen.")
        #expect(PSzk.compare("7,4", metric: nil) == "7,4")
    }

    // MARK: Ma card

    @Test func maLineNamesTheOneThingThatWaits() {
        #expect(PSzkPageModel.maLine([SzCardData(kind: .tick, expertKey: "szomnologus")]) == "Egy kérdés vár rád a kísérletről")
        #expect(PSzkPageModel.maLine([SzCardData(kind: .confirm, expertKey: "edzo")]) == "Egy vélemény vár a válaszodra")
        #expect(PSzkPageModel.maLine([SzCardData(kind: .experimentResult, expertKey: "edzo")]) == "Megjött a kísérlet eredménye")
        #expect(PSzkPageModel.maLine([SzCardData(kind: .weekly, expertKey: "boop")]) == "Megjött a heted jóslata")
    }

    @Test func maLineCountsSeveralAndSkipsAnswered() {
        let cards = [SzCardData(kind: .tick, expertKey: "szomnologus"), SzCardData(kind: .confirm, expertKey: "edzo"),
                     SzCardData(kind: .predictionNew, expertKey: "doki")]
        #expect(PSzkPageModel.maLine(cards) == "Ma 3 dolog vár rád")
        let answered = [SzCardData(kind: .tick, expertKey: "szomnologus", answered: true),
                        SzCardData(kind: .confirm, expertKey: "edzo", answered: true)]
        #expect(PSzkPageModel.maLine(answered) == "Ma nincs új hír")
    }

    @Test func maLineOnAWaitingDay() {
        #expect(PSzkPageModel.maLine([SzCardData(kind: .waiting, expertKey: "boop")]) == "Még gyűjtik hozzád az adatot")
        #expect(PSzkPageModel.maLine([SzCardData(kind: .waiting, expertKey: "boop", ready: true)]) == "Holnap reggel érkezik az első kísérlet")
        #expect(PSzkPageModel.maLine([SzCardData(kind: .record, expertKey: "boop")]) == "Ma nincs új hír")
    }

    // MARK: Doors

    @Test func experimentsLine() {
        let running = SzExperimentData(id: "e1", expertKey: "szomnologus", title: "Képernyő nélkül 22:30 után", dayIndex: 6)
        #expect(PSzkPageModel(page: SzakertokPageData(available: true, running: running), todayCards: []).experimentsLine
                == "Képernyő nélkül 22:30 után · 6. nap a 14-ből")
        let closed = SzExperimentData(id: "e2", expertKey: "edzo", title: "Reggeli séta", decision: "kept")
        #expect(PSzkPageModel(page: SzakertokPageData(available: true, closed: [closed]), todayCards: []).experimentsLine
                == "1 lezárt kísérlet")
        #expect(PSzkPageModel(page: SzakertokPageData(available: true), todayCards: []).experimentsLine
                == "Még nem próbáltunk ki semmit")
        let waiting = SzDataStatus(needed: 10, waiting: true, metrics: [SzDataMetric(key: "sleep", label: "alvás", covered: 6)])
        #expect(PSzkPageModel(page: SzakertokPageData(available: true, dataStatus: waiting), todayCards: []).experimentsLine
                == "Még gyűjtöm hozzá az adatot")
    }

    @Test func predictionsLine() {
        let page = SzakertokPageData(available: true,
                                     records: [SzRecordData(expertKey: "edzo", total: 12, hits: 9),
                                               SzRecordData(expertKey: "doki", total: 3, hits: 1)],
                                     predictions: [SzPredictionData(id: "p1", expertKey: "edzo", status: .pending),
                                                   SzPredictionData(id: "p2", expertKey: "doki", status: .pending),
                                                   SzPredictionData(id: "p3", expertKey: "doki", status: .hit)])
        #expect(PSzkPageModel(page: page, todayCards: []).predictionsLine == "2 jóslat fut · eddig 15-ből 10 bejött")
        #expect(PSzkPageModel(page: SzakertokPageData(available: true), todayCards: []).predictionsLine == "Még senki nem jósolt")
    }

    @Test func opinionsLineAndCouncilOrder() {
        let page = SzakertokPageData(available: true, opinions: [
            SzOpinionData(claimId: "c1", expertKey: "doki", text: "a"),
            SzOpinionData(claimId: "c2", expertKey: "edzo", text: "b"),
            SzOpinionData(claimId: "c3", expertKey: "edzo", text: "c"),
        ])
        let m = PSzkPageModel(page: page, todayCards: [])
        #expect(m.opinionsLine(answered: []) == "3 vélemény vár a válaszodra")
        #expect(m.opinionsLine(answered: ["c1", "c2", "c3"]) == "Mindegyikre válaszoltál")
        #expect(m.opinions.map(\.claimId) == ["c2", "c3", "c1"])
        #expect(PSzkPageModel(page: SzakertokPageData(available: true), todayCards: []).opinionsLine(answered: [])
                == "Most nincs nyitott vélemény")
    }
}
