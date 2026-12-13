import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Inner weather (Atlas · Zúzmara round 2 §1, mezo-r36n9.439): the pure answer → weather mappings. Invented values.
struct ZMDayWeatherTests {
    private func near(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 1e-9 } ?? false }

    private func checkIn(_ minute: Int, slot: String, _ values: [String: Int]) -> LedgerCheckIn {
        LedgerCheckIn(id: UUID(), slot: slot, capturedAt: Date(timeIntervalSince1970: 1_800_000_000 + Double(minute) * 60), values: values)
    }

    // MARK: answers → weather

    @Test func noAnswersIsCalm() {
        #expect(ZMDayWeather.weather(from: [:]) == .calm)
    }

    @Test func eachItemDrivesItsField() {
        let low = ZMDayWeather.weather(from: ["energy": 1, "mood": 1, "stress": 1, "mental": 1, "body": 1, "rested": 1,
                                              "motivation": 1, "connection": 1, "day": 1])
        #expect(near(low.sun, 0))       // energy 1: the sun behind the ridge
        #expect(near(low.clouds, 1))    // mood 1: overcast, snowing
        #expect(near(low.wind, 0))      // stress 1: still air
        #expect(near(low.fog, 1))       // clarity 1: thick fog
        #expect(near(low.sparkle, 0))   // very tired: heavy flakes
        #expect(near(low.dawn, 0))      // not rested: night
        #expect(near(low.trail, 0))
        #expect(near(low.lights, 0))
        #expect(near(low.glow, 0))

        let high = ZMDayWeather.weather(from: ["energy": 10, "mood": 10, "stress": 10, "mental": 10, "body": 10, "rested": 10,
                                               "motivation": 10, "connection": 10, "day": 10])
        #expect(near(high.sun, 1))
        #expect(near(high.clouds, 0))   // clear blue
        #expect(near(high.wind, 1))     // blowing snow
        #expect(near(high.fog, 0))      // sharp
        #expect(near(high.sparkle, 1))  // fresh: frost sparkle
        #expect(near(high.dawn, 1))
        #expect(near(high.trail, 1))    // the trail lit to the summit
        #expect(near(high.lights, 1))   // the cabin's windows lit
        #expect(near(high.glow, 1))     // alpenglow
    }

    @Test func midAnswerIsLinear() {
        let w = ZMDayWeather.weather(from: ["energy": 4, "mood": 7])
        #expect(near(w.sun, 1.0 / 3))
        #expect(near(w.clouds, 1.0 / 3))
    }

    @Test func outOfRangeAnswersClamp() {
        let w = ZMDayWeather.weather(from: ["energy": 0, "stress": 14])
        #expect(near(w.sun, 0))
        #expect(near(w.wind, 1))
    }

    @Test func bodyOnlyItemsLeaveTheSceneAlone() {
        let w = ZMDayWeather.weather(from: ["hunger": 9, "craving": 8, "soreness": 7, "pain": 6, "digestion": 2])
        #expect(w == .calm)
    }

    @Test func unansweredItemsKeepTheBase() {
        let base = ZMWeather(sun: 0.3, clouds: 0.7, wind: 0.4, fog: 0.6, dawn: 0.2, trail: 0.5, lights: 0.5, glow: 0.5, sparkle: 0.5)
        let w = ZMDayWeather.weather(from: ["stress": 1], base: base)
        #expect(near(w.wind, 0))
        #expect(w.sun == 0.3 && w.clouds == 0.7 && w.fog == 0.6)
        #expect(w.dawn == 0.2 && w.trail == 0.5 && w.lights == 0.5 && w.glow == 0.5 && w.sparkle == 0.5)
        #expect(ZMDayWeather.weather(from: ["stress": 1]).dawn == nil)   // calm has no night, trail, lights, glow
    }

    // MARK: the day

    @Test func noCheckInMeansNoWeather() {
        #expect(ZMDayWeather.weather(of: []) == nil)
        #expect(ZMDayWeather.answers(of: []) == nil)
    }

    @Test func aCheckInWithoutSceneAnswersIsCalm() {
        #expect(ZMDayWeather.weather(of: [checkIn(0, slot: "07:00", ["hunger": 5])]) == .calm)
    }

    @Test func laterAnswersOverrideEarlierOnes() {
        let morning = checkIn(0, slot: "07:00", ["energy": 3, "mood": 8, "rested": 2])
        let noon = checkIn(300, slot: "12:00", ["energy": 9, "stress": 7])
        // given out of order: capture time decides
        let answers = ZMDayWeather.answers(of: [noon, morning])
        #expect(answers == ["energy": 9, "mood": 8, "rested": 2, "stress": 7])
        let w = ZMDayWeather.weather(of: [noon, morning])
        #expect(near(w?.sun, 8.0 / 9))      // noon's energy
        #expect(near(w?.clouds, 2.0 / 9))   // the morning's mood still holds
        #expect(near(w?.dawn, 1.0 / 9))
        #expect(near(w?.wind, 6.0 / 9))
    }

    // MARK: the weather word

    @Test func calmIsClear() {
        #expect(ZMDayWeather.sky(.calm) == .derult)
        #expect(ZMDayWeather.word(.calm) == "Derült")
    }

    @Test func lowMoodIsOvercast() {
        #expect(ZMDayWeather.word(ZMDayWeather.weather(from: ["mood": 2])) == "Borult, havazik")
    }

    @Test func windUnderABrightSkyIsSunnyAndWindy() {
        #expect(ZMDayWeather.word(ZMDayWeather.weather(from: ["stress": 9, "energy": 8, "mood": 8])) == "Napos, szeles")
    }

    @Test func windUnderALowSunIsWindy() {
        #expect(ZMDayWeather.word(ZMDayWeather.weather(from: ["stress": 9, "energy": 3, "mood": 6])) == "Szeles")
    }

    @Test func lowClarityIsFoggy() {
        #expect(ZMDayWeather.word(ZMDayWeather.weather(from: ["mental": 2, "mood": 6])) == "Ködös")
    }

    @Test func poorRestIsTwilight() {
        #expect(ZMDayWeather.word(ZMDayWeather.weather(from: ["rested": 2, "mood": 7])) == "Szürkület")
    }

    @Test func middlingAnswersAreChangeable() {
        let w = ZMDayWeather.weather(from: ["energy": 5, "mood": 5, "stress": 5, "mental": 5, "rested": 5])
        #expect(ZMDayWeather.word(w) == "Változékony")
    }

    @Test func theThresholdIsFourOrSeven() {
        #expect(ZMDayWeather.sky(ZMDayWeather.weather(from: ["mood": 4])) == .borult)
        #expect(ZMDayWeather.sky(ZMDayWeather.weather(from: ["mood": 5])) == .valtozekony)
        #expect(ZMDayWeather.sky(ZMDayWeather.weather(from: ["stress": 7, "energy": 4])) == .szeles)
        #expect(ZMDayWeather.sky(ZMDayWeather.weather(from: ["stress": 6, "energy": 4])) != .szeles)
    }

    @Test func theStrongestRoughFieldNamesTheDay() {
        // fog (clarity 1 → 0.5 past the middle) beats wind (stress 8 → 0.28)
        #expect(ZMDayWeather.sky(ZMDayWeather.weather(from: ["mental": 1, "stress": 8])) == .kodos)
        // a tie goes by the order clouds, wind, fog, dawn
        #expect(ZMDayWeather.sky(ZMDayWeather.weather(from: ["mood": 2, "stress": 9])) == .borult)
        #expect(ZMDayWeather.sky(ZMDayWeather.weather(from: ["stress": 9, "mental": 2, "energy": 3])) == .szeles)
        #expect(ZMDayWeather.sky(ZMDayWeather.weather(from: ["mental": 2, "rested": 2])) == .kodos)
    }

    @Test func everyWordIsDistinct() {
        let words = ZMSky.allCases.map(\.word)
        #expect(words == ["Derült", "Napos, szeles", "Szeles", "Ködös", "Borult, havazik", "Szürkület", "Változékony"])
    }

    // MARK: glyphs

    @Test func compositeToGlyph() {
        #expect(ZMDayWeather.kind(.calm) == .clear)
        #expect(ZMDayWeather.kind(ZMDayWeather.weather(from: ["mood": 1])) == .snow)
        #expect(ZMDayWeather.kind(ZMDayWeather.weather(from: ["stress": 9, "energy": 3, "mood": 6])) == .wind)
        #expect(ZMDayWeather.kind(ZMDayWeather.weather(from: ["stress": 10, "mood": 3])) == .drift)   // wind with snow
        #expect(ZMDayWeather.kind(ZMDayWeather.weather(from: ["mental": 1])) == .fog)
        #expect(ZMDayWeather.kind(ZMDayWeather.weather(from: ["rested": 1])) == .night)
        #expect(ZMDayWeather.kind(ZMDayWeather.weather(from: ["mood": 5])) == .haze)
    }

    @Test func loadVerdictToGlyph() {
        #expect(ZMDayWeather.kind(verdict: "laza") == .clear)
        #expect(ZMDayWeather.kind(verdict: "rendben") == .haze)
        #expect(ZMDayWeather.kind(verdict: "szoros") == .wind)
        #expect(ZMDayWeather.kind(verdict: "tulSok") == .drift)
        #expect(ZMDayWeather.kind(verdict: "túl sok") == .drift)
        #expect(ZMDayWeather.kind(verdict: "valami más") == .haze)
    }

    // MARK: the review override

    @Test func overrideParses() {
        let w = ZMWeather(parsing: "sun=0.2,clouds=0.9,wind=0.8,fog=0.3,dawn=0.5,trail=1,lights=1,glow=0.7,sparkle=0")
        #expect(w == ZMWeather(sun: 0.2, clouds: 0.9, wind: 0.8, fog: 0.3, dawn: 0.5, trail: 1, lights: 1, glow: 0.7, sparkle: 0))
        let partial = ZMWeather(parsing: "wind=3, fog=-1")
        #expect(partial?.wind == 1 && partial?.fog == 0 && partial?.sun == ZMWeather.calm.sun)
        #expect(ZMWeather(parsing: "") == nil)
        #expect(ZMWeather(parsing: "szél=erős") == nil)
    }
}
