import Foundation
import Testing
import BoopCore
@testable import Boop

/// Átépítés 17b: what the new look's Aznapi mozgás page and Egyedi edzés list say.
@MainActor
struct PTobbiTextTests {
    func day(_ json: String) throws -> DayMovement {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(DayMovement.self, from: Data(json.utf8))
    }

    var gymAndRun: DayMovement { get throws { try day(NapiMozgasFixtures.gymAndRun(date: "2026-12-08")) } }
    var runOnly: DayMovement { get throws { try day(NapiMozgasFixtures.runOnly(date: "2026-12-05")) } }

    // MARK: The day

    /// The day first, the month short and never parted from its day.
    @Test func theDayIsTheTitle() {
        #expect(PTobbiText.dayTitle("2026-12-08", today: "2026-12-23") == "Kedd, dec.\u{00A0}8.")
        #expect(PTobbiText.dayTitle("2026-12-23", today: "2026-12-23") == "Ma, dec.\u{00A0}23.")
        #expect(PTobbiText.dayTitle("2026-12-22", today: "2026-12-23") == "Tegnap, dec.\u{00A0}22.")
        #expect(PTobbiText.dayTitle("2026-09-30", today: "2026-12-23") == "Szerda, szept.\u{00A0}30.")
    }

    /// Number, unit and meaning in one line each; the unit is spoken in full.
    @Test func theDayInThreeLines() throws {
        let f = PTobbiText.dayFacts(try gymAndRun)
        #expect(f.map(\.text) == ["2 ó 18 p mozgás", "1010 kcal égetés", "2 edzés"])
        #expect(f.map(\.spoken) == ["2 óra 18 perc mozgás", "1010 kilokalória égetés", "2 edzés"])
    }

    /// An estimated burn says so in the number itself, not in a label under it.
    @Test func anEstimateSaysAbout() throws {
        let f = PTobbiText.dayFacts(try runOnly)
        #expect(f[1].text == "kb. 480 kcal égetés")
        #expect(f[1].spoken == "körülbelül 480 kilokalória égetés")
    }

    @Test func aDayWithoutBurnHasNoBurnLine() throws {
        let f = PTobbiText.dayFacts(try day(NapiMozgasFixtures.empty(date: "2026-12-09")))
        #expect(f.map(\.symbol) == ["clock.fill", "dumbbell.fill"])
    }

    @Test func spokenDurations() {
        #expect(PTobbiText.spokenDuration(45) == "45 perc")
        #expect(PTobbiText.spokenDuration(120) == "2 óra")
        #expect(PTobbiText.spokenDuration(138) == "2 óra 18 perc")
    }

    /// Both loads as a word and a bar; without a ratio the moved weight alone, and nothing on a sport-only day.
    @Test func theTwoLoads() throws {
        let rows = PTobbiText.loads(try gymAndRun)
        #expect(rows.map(\.name) == ["Izomterhelés", "Szívterhelés"])
        #expect(rows.map(\.value) == ["erős", "erős"])
        #expect(rows.map(\.level) == [0.66, 0.58])
        #expect(PTobbiText.loads(try runOnly).isEmpty)
        var d = try gymAndRun
        d.muscular.ratio = nil; d.cardio = nil
        let alone = PTobbiText.loads(d)
        #expect(alone.map(\.name) == ["Megmozgatva"])
        #expect(alone[0].value == "8,4 t")
        #expect(alone[0].level == nil)
    }

    /// One whole sentence, no arrow, no plus or minus sign.
    @Test func eatingAgainstBurningIsASentence() {
        func line(_ eaten: Int, _ burned: Int) -> String? {
            PTobbiText.eatenBurned(.init(kind: .eatenBurned, eatenKcal: eaten, burnedKcal: burned, proteinG: nil, proteinTargetG: nil))
        }
        #expect(line(2420, 1010) == "Evés 2420 kcal, a mozgás 1010 kcal-t égetett el, így 1410 kcal maradt.")
        #expect(line(800, 1010) == "Evés 800 kcal, a mozgás 1010 kcal-t égetett el: 210 kcal-lal többet, mint amennyit ettél.")
        #expect(line(900, 900) == "Evés 900 kcal, a mozgás 900 kcal-t égetett el: pontosan annyit, amennyit ettél.")
        for text in [line(2420, 1010), line(800, 1010), line(900, 900)].compactMap({ $0 }) {
            #expect(!text.contains("→") && !text.contains("+") && !text.contains("−"))
        }
        #expect(PTobbiText.eatenBurned(.init(kind: .eatenBurned, eatenKcal: nil, burnedKcal: 10, proteinG: nil, proteinTargetG: nil)) == nil)
    }

    @Test func crossEffectsKeepTheirOrderAndTheProteinLine() throws {
        let e = PTobbiText.crossEffects(try gymAndRun)
        #expect(e.map(\.symbol) == ["flame.fill", "protein"])
        #expect(e[1].text == MovementCopy.proteinLine(proteinG: 96, targetG: 150))
        #expect(e[0].spoken.contains("kilokalória") && !e[0].spoken.contains("kcal"))
        #expect(PTobbiText.crossEffects(try runOnly).isEmpty)
    }

    /// The old one-line formula, a sentence a paragraph, nothing lost.
    @Test func theFormulaSplitsIntoItsSentences() throws {
        let d = try gymAndRun
        let parts = PTobbiText.formula(d)
        #expect(parts == ["Izom: szettek × ismétlés × súly.", "Szív: percek × pulzuszóna."])
        #expect(parts.joined(separator: " ") == MovementCopy.formulaLine(d))
    }

    // MARK: One workout

    @Test func aGymCardSaysTimeEnergyAndWeight() throws {
        let gym = try #require(try gymAndRun.blocks.first { $0.kind == .gym })
        #expect(PTobbiText.name(gym) == "Hát–bicepsz")
        #expect(PTobbiText.symbol(gym) == "dumbbell.fill")
        #expect(PTobbiText.cardFacts(gym).map(\.text) == ["1 ó 26 p", "360 kcal", "8,4 t"])
        #expect(PTobbiText.cardSpoken(gym) == "Hát–bicepsz, Edzőterem, 4 csillag, 1 óra 26 perc, 360 kilokalória, 8,4 tonna megmozgatva")
        #expect(PTobbiText.overline(gym).hasPrefix("Edzőterem · "))
    }

    @Test func aSportCardSaysDistanceTimeAndEnergy() throws {
        let run = try #require(try gymAndRun.blocks.first { $0.kind == .health })
        #expect(PTobbiText.name(run) == "Futás")
        #expect(PTobbiText.kind(run) == "Órával mérve")
        #expect(PTobbiText.symbol(run) == "figure.run")
        #expect(PTobbiText.scene(run) == "futas")
        #expect(PTobbiText.cardFacts(run).map(\.text) == ["52 p", "650 kcal", "7,2 km"])
    }

    /// Everything the old card's grid held is on the workout's page.
    @Test func theCellsCarryTheOldGrid() throws {
        let d = try gymAndRun
        let gym = try #require(d.blocks.first { $0.kind == .gym })
        #expect(PTobbiText.cells(gym).map(\.label) == ["aktív idő", "teljes idő", "Huawei mérte", "megmozgatott súly"])
        #expect(PTobbiText.cells(gym).map(\.value) == ["1:26:19", "1:26:20", "360 kcal", "8,4 t"])
        let run = try #require(d.blocks.first { $0.kind == .health })
        #expect(PTobbiText.cells(run).map(\.label) == ["táv", "tempó", "időtartam", "Apple Watch mérte", "átlag / csúcspulzus"])
        #expect(PTobbiText.cells(run).map(\.value) == ["7,2 km", "7:13 /km", "52 p", "650 kcal", "142 / 171"])
    }

    /// The old cards' rule: a gym block always says it, a sport only when a watch measured it without a pulse.
    @Test func whenTheMissingHeartIsSaid() throws {
        let d = try gymAndRun
        let gym = try #require(d.blocks.first { $0.kind == .gym })
        #expect(PTobbiText.saysHeartMissing(gym))
        let run = try #require(d.blocks.first { $0.kind == .health })
        #expect(!PTobbiText.saysHeartMissing(run))
        let huaweiRun = try #require(try runOnly.blocks.first)
        #expect(PTobbiText.saysHeartMissing(huaweiRun))
    }

    @Test func aGymSceneFollowsItsMuscles() throws {
        let gym = try #require(try gymAndRun.blocks.first { $0.kind == .gym })
        #expect(PTobbiText.scene(gym) == "hat")
    }

    // MARK: Own workouts

    @Test func theListStateIsTheOldContainersTwoOptionals() {
        #expect(PTobbiText.state(workouts: nil, problem: nil) == .loading)
        #expect(PTobbiText.state(workouts: nil, problem: "Nincs net") == .problem("Nincs net"))
        #expect(PTobbiText.state(workouts: [], problem: nil) == .loaded([]))
        let w = WireCustomWorkout(id: "a", name: "", exercises: [])
        #expect(PTobbiText.state(workouts: [w], problem: nil) == .loaded([EdzesFulBuild.customWorkout(w)]))
    }

    @Test func anEmptyWorkoutHasNoNumbers() {
        #expect(PTobbiText.workoutFacts(WireCustomWorkout(id: "a", name: "Üres", exercises: [])).isEmpty)
    }

    /// The card counts the exercises and adds up their working sets.
    @Test func aWorkoutSaysItsExercisesAndSets() throws {
        let json = """
        {"id":"a","name":"Húzó nap","exercises":[
          {"name":"Evezés","muscle":"BACK","warmupSets":0,"workingSets":4,"repMin":8,"repMax":12,"targetRIR":2,"type":"COMPOUND"},
          {"name":"Bicepsz","muscle":"BICEPS","warmupSets":0,"workingSets":3,"repMin":8,"repMax":12,"targetRIR":2,"type":"ISOLATION"}]}
        """
        let w = try JSONDecoder().decode(WireCustomWorkout.self, from: Data(json.utf8))
        try #require(w.exercises.count == 2)
        #expect(PTobbiText.workoutFacts(w).map(\.text) == ["2 gyakorlat", "7 sorozat"])
        #expect(PTobbiText.workoutFacts(w).map(\.symbol) == ["checklist", "square.stack.fill"])
    }

    /// Yesterday stays yesterday across the new year; a day that cannot be read is shown as it came.
    @Test func theTitleAcrossTheNewYearAndOnBadInput() {
        #expect(PTobbiText.dayTitle("2026-12-31", today: "2027-01-01") == "Tegnap, dec.\u{00A0}31.")
        #expect(PTobbiText.dayTitle("2027-01-01", today: "2027-01-01") == "Ma, jan.\u{00A0}1.")
        #expect(PTobbiText.dayTitle("nem nap", today: "2026-12-23") == "nem nap")
    }

    /// An estimated energy says so on the card, in writing and aloud; under a tonne the weight is in kilos.
    @Test func aCardSaysAboutAndKilos() throws {
        var gym = try #require(try gymAndRun.blocks.first { $0.kind == .gym })
        gym.energy = .init(kcal: 300, source: .estimate)
        gym.volumeKg = 640
        let f = PTobbiText.cardFacts(gym)
        #expect(f[1].text == "kb. 300 kcal")
        #expect(f[1].spoken == "körülbelül 300 kilokalória")
        #expect(f[2].text == NapiMozgasPage.weight(640))
        #expect(f[2].spoken.hasSuffix("kiló megmozgatva"))
    }
}
