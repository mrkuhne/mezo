import Foundation
import Testing
@testable import BoopCore

private let mealId = "5b0e8a52-1c3d-4e0e-9a52-7d9d4c1a0b01"

@MainActor
struct KajaClientTests {
    let stub = StubTransport()
    let tokens = MemoryTokenStore()

    func food() throws -> FoodClient {
        try tokens.write("t0")
        let tz = TimeZone(identifier: "Europe/Budapest")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        return FoodClient(client: makeClient(tokens: tokens, transport: stub, timeZone: tz), calendar: cal)
    }

    @Test func decodesAFullDay() async throws {
        stub.on("getKajaDay", .json(200, #"""
        {"date":"2026-12-07","locked":false,"kcalToUnlock":0,"score":72,
         "quality":{"word":"jó","fraction":0.78},"glucose":{"word":"egy kiugrás","spikes":1},
         "energy":{"eatenKcal":1840,"activeKcal":620,"netKcal":1220},
         "macros":{"p":120,"c":190,"f":60,"targetP":160,"targetC":300,"targetF":85},
         "goals":[{"key":"fiber","group":"TARGET","unit":"g","value":22,"target":35,"autoTarget":35,"own":false}],
         "contributors":[{"key":"fiber","sign":1,"points":8.8,"max":14.0,"valueText":"22 g a 35 g-os célból","mealIds":["\#(mealId)"]}],
         "meals":[{"id":"\#(mealId)","at":"2026-12-07T08:15:00+01:00","name":"Zabkása","slot":"breakfast","kcal":420,"p":24,"c":55,"f":12,"score":71,"glucoseBand":"mid","hasPhoto":false}],
         "week":[{"date":"2026-12-07","score":72,"locked":false}]}
        """#))
        let day = try await food().kajaDay("2026-12-07")
        #expect(stub.sent.first?.path == "/api/fuel/kaja/2026-12-07")
        #expect(day.score == 72)
        #expect(day.energy.netKcal == 1220)
        #expect(day.goal("fiber")?.group == .target)
        #expect(day.contributors.first?.mealIds == [UUID(uuidString: mealId)!])
        #expect(day.meals.first?.glucoseBand == .mid)
    }

    @Test func decodesALockedDayWithEveryOptionalAbsent() async throws {
        stub.on("getKajaDay", .json(200, #"""
        {"date":"2026-12-07","locked":true,"kcalToUnlock":640,
         "energy":{"eatenKcal":400},"macros":{"p":20,"c":40,"f":10,"targetP":160,"targetC":300,"targetF":85},
         "goals":[],"contributors":[],"meals":[],"week":[]}
        """#))
        let day = try await food().kajaDay("2026-12-07")
        #expect(day.locked)
        #expect(day.score == nil)
        #expect(day.quality == nil)
        #expect(day.energy.activeKcal == nil)
    }

    /// Final review I-3: Ma and Napló read only the score, so they skip the week strip.
    @Test func scoreOnlyReadAsksForNoWeek() async throws {
        stub.on("getKajaDay", .json(200, #"""
        {"date":"2026-12-07","locked":false,"kcalToUnlock":0,"score":60,
         "energy":{"eatenKcal":1400},"macros":{"p":90,"c":150,"f":50,"targetP":160,"targetC":300,"targetF":85},
         "goals":[],"contributors":[],"meals":[],"week":[]}
        """#))
        stub.on("getKajaDay", .json(200, #"""
        {"date":"2026-12-07","locked":false,"kcalToUnlock":0,"score":60,
         "energy":{"eatenKcal":1400},"macros":{"p":90,"c":150,"f":50,"targetP":160,"targetC":300,"targetF":85},
         "goals":[],"contributors":[],"meals":[],"week":[]}
        """#))
        _ = try await food().kajaDay("2026-12-07", week: false)
        #expect(stub.sent.first?.path == "/api/fuel/kaja/2026-12-07?week=false")
        _ = try await food().kajaDay("2026-12-07")
        #expect(stub.sent.last?.path == "/api/fuel/kaja/2026-12-07")
    }

    @Test func setsAndResetsAGoal() async throws {
        stub.on("setKajaGoal", .json(200, #"{"key":"kcal","group":"ENERGY","unit":"kcal","target":2400,"autoTarget":2650,"own":true}"#))
        let g = try await food().setKajaGoal("kcal", 2400, date: "2026-12-07")
        #expect(g.own && g.target == 2400 && g.autoTarget == 2650)
        #expect(stub.sent.first?.path.hasPrefix("/api/fuel/kaja/goals/kcal") == true)
    }
}
