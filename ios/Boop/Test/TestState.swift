import SwiftUI
import BoopCore
import BoopDesign

/// What the Test tab shows (spec §5.7, `mezo-r36n9.288.7`): the summary in the lit top panel, the two lead cards
/// (Alvás, Súly) and the trend cards of every other body value, grouped.
struct TestState {
    struct Hero {
        let headline: String
        let sentence: String
        let dial: (normal: Int, checked: Int)?
        let off: [String]
        let tone: VKHeroTone
        /// No Health permission: offer the connect flow.
        let connect: Bool
        var loading = false
        /// While the usual ranges are still learned: the days there are of the days they need (mezo-r36n9.526).
        var wait: WaitProgress? = nil
        static let waitSentence = "Hét nap után látom, mi nálad a szokásos."
    }
    struct Sleep {
        let lastNight: String?          // „7ó 12p"; nil = no night yet
        let times: String?              // „23:10 – 06:22"
        let score: Int?                 // the Alvás score 0–100
        let nights: [Double?]           // minutes, oldest first, 14 nights
        let band: ClosedRange<Double>?  // your usual length
        let status: TestStatus?
    }
    struct Weight {
        let kg: String?                 // trend weight „82,4"
        let pace: String?               // „−0,4 kg / hét"
        let paceColor: Color
        let goal: String?               // „Cél: 78 kg · fogyás"
        let series: [Double]            // the trend, 30 days
        let lastWeighIn: String?        // „ma" / „3 napja"
        var paceUp: Bool? = nil         // the trend's direction, for the arrow; nil = flat
        var latestKg: String? = nil     // the scale on the latest weigh-in day „81,6"
        var latestWhen: String? = nil   // „Ma mérve" / „Tegnap mérve" / „3 napja mérve"
        var latestDelta: String? = nil  // „+1,3 kg a trendhez" / „pont a trenden"
        var toGoal: String? = nil       // „Még 2,1 kg a célig" / „Elérted a célt" (season only)
        let note: String?               // offline age / unreachable
    }
    struct Metric: Identifiable {
        let id: String
        let icon: String
        /// What it is, without the window in the title.
        var name: String? = nil
        let title: String
        let value: String?
        let unit: String
        let status: TestStatus?
        let series: [Double?]
        let band: ClosedRange<Double>?
        let hue: Color
        let accessibility: String
        /// Ever measured in the window (a group with nothing measured shows one quiet line).
        let measured: Bool
    }
    struct Group: Identifiable {
        let id: String; let title: String; let empty: String; let metrics: [Metric]
        /// While the group's trend is not ready: the measurements there are of those it needs (mezo-r36n9.526).
        var wait: WaitProgress? = nil
        var waitSentence: String? = nil
    }

    let hero: Hero
    let sleep: Sleep
    let weight: Weight
    let groups: [Group]
}

/// A card's status line: text, colour, glyph.
struct TestStatus {
    let text: String
    let color: Color
    let icon: String
    static let normal = TestStatus(text: "Normál tartomány", color: VK.better, icon: "checkmark.circle.fill")
    static let better = TestStatus(text: "A szokásosnál jobb", color: VK.better, icon: "arrow.up.circle.fill")
    static func worse(_ t: String = "Eltér a szokásostól") -> TestStatus { TestStatus(text: t, color: VK.worse, icon: "exclamationmark.circle.fill") }
    static func learning(_ have: Int, _ need: Int, unit: String = "nap") -> TestStatus {
        TestStatus(text: "Még tanulom · \(min(have, need)) / \(need) \(unit)", color: VK.ink3, icon: "clock")
    }
    static func stale(_ t: String) -> TestStatus { TestStatus(text: t, color: VK.ink3, icon: "clock.arrow.circlepath") }
    static let none = TestStatus(text: "Nincs mérés", color: VK.ink3, icon: "minus.circle")
}

#if DEBUG
// MARK: - Spike data (`-previewTest default|off|empty|nohealth`)

extension TestState {
    static func preview(_ mode: String) -> TestState {
        func wave(_ n: Int, _ base: Double, _ amp: Double, gaps: Set<Int> = []) -> [Double?] {
            (0..<n).map { i in gaps.contains(i) ? nil : base + amp * (sin(Double(i) * 0.9) + 0.6 * sin(Double(i) * 0.37)) }
        }
        func m(_ id: String, _ icon: String, _ title: String, _ value: String?, _ unit: String, _ status: TestStatus?,
               _ series: [Double?], _ band: ClosedRange<Double>?, _ hue: Color) -> Metric {
            Metric(id: id, icon: icon, title: title, value: value, unit: unit, status: status, series: series, band: band, hue: hue,
                   accessibility: title, measured: !series.isEmpty)
        }
        if mode == "empty" || mode == "nohealth" {
            let none = mode == "nohealth"
            return TestState(
                hero: Hero(headline: none ? "Nem látom az Egészség adataidat" : "Még tanulom a szokásodat",
                           sentence: none ? "Kapcsold össze az Egészség appal, és az órád méréseit itt látod a saját szokásodhoz mérve."
                                          : "2 / 7 nap. " + Hero.waitSentence,
                           dial: nil, off: [], tone: .nodata, connect: none,
                           wait: none ? nil : .collecting(have: 2, need: 7, .day)),
                sleep: Sleep(lastNight: nil, times: nil, score: nil, nights: [], band: nil, status: none ? .none : .learning(2, 7)),
                weight: Weight(kg: nil, pace: nil, paceColor: VK.ink3, goal: nil, series: [], lastWeighIn: nil,
                               note: none ? "A súlyodat most nem érem el." : nil),
                groups: [
                    Group(id: "comp", title: "Testösszetétel", empty: "A mérleged testzsír- és izomtömeg-mérései itt jelennek meg.", metrics: []),
                    Group(id: "heart", title: "Szív és légzés", empty: "Az órád éjszakai mérései itt jelennek meg.",
                          metrics: none ? [] : [m("hrv", "waveform.path.ecg", "HRV · 30 nap", "52", "ms", .learning(2, 7), [50, 52], nil, VK.regen)]),
                ])
        }
        let off = mode == "off"
        var rhr = wave(30, 54, 2.2); rhr[29] = off ? 63 : 54
        var hrv = wave(30, 52, 5); hrv[29] = off ? 38 : 55
        var nights = wave(14, 425, 28, gaps: [5]); nights[13] = off ? 338 : 432
        func line(_ n: Int, _ start: Double, _ step: Double, _ amp: Double, _ freq: Double) -> [Double] {
            var out: [Double] = []
            for i in 0..<n { let x = Double(i); out.append(start + x * step + amp * sin(x * freq)) }
            return out
        }
        let weightSeries = line(30, 84.1, -0.058, 0.12, 0.45)
        let fat: [Double?] = line(20, 23.4, -0.08, 0.2, 1)
        let lean: [Double?] = line(20, 60.8, 0.02, 0.15, 1)
        let hero = Hero(headline: off ? "Nyugalmi pulzus magasabb, HRV alacsonyabb a szokásosnál" : "Minden a megszokott tartományban",
                        sentence: off ? "Ez gyakran fáradtság, kevés alvás vagy készülő betegség jele. Pihenj többet, és figyeld a következő napokat."
                                      : "9 mért érték, mind a saját szokásos sávodban.",
                        dial: (off ? 7 : 9, 9), off: off ? ["Nyugalmi pulzus", "HRV"] : [], tone: off ? .terheles : .regeneracio, connect: false)
        let sleep = Sleep(lastNight: off ? "5 ó 38 p" : "7 ó 12 p", times: off ? "00:52 – 06:30" : "23:10 – 06:22", score: off ? 58 : 86,
                          nights: nights, band: 400...455, status: off ? .worse("Rövidebb a szokásosnál") : .normal)
        let weight = Weight(kg: "82,4", pace: "−0,4 kg / hét", paceColor: VK.better, goal: "Cél: 78 kg · fogyás",
                            series: weightSeries, lastWeighIn: "ma", note: nil)
        let rhrS: TestStatus = off ? .worse("Magasabb a szokásosnál") : .normal
        let hrvS: TestStatus = off ? .worse("Alacsonyabb a szokásosnál") : .normal
        return TestState(
            hero: hero, sleep: sleep, weight: weight,
            groups: [
                Group(id: "comp", title: "Testösszetétel", empty: "", metrics: [
                    m("fat", "drop.fill", "Testzsír · 90 nap", "21,8", "%", .better,
                      fat, 22.2...23.4, VK.regen),
                    m("lean", "figure.strengthtraining.traditional", "Izomtömeg · 90 nap", "61,2", "kg", .stale("9 napja mérve"),
                      lean, 60.7...61.3, VK.regen),
                ]),
                Group(id: "heart", title: "Szív és légzés", empty: "", metrics: [
                    m("rhr", "heart.fill", "Nyugalmi pulzus · 30 nap", off ? "63" : "54", "/perc",
                      rhrS, rhr, 52.5...56, VK.terheles),
                    m("hrv", "waveform.path.ecg", "HRV · 30 nap", off ? "38" : "55", "ms",
                      hrvS, hrv, 48...57, VK.regen),
                    m("resp", "lungs.fill", "Légzésszám · 30 nap", "14,3", "/perc", .normal, wave(30, 14.2, 0.4), 13.9...14.6, VK.alvas2),
                    m("spo2", "drop.degreesign.fill", "Véroxigén · 30 nap", "97", "%", .normal, wave(30, 97, 0.5), 96.6...97.5, VK.alvas2),
                ]),
                Group(id: "other", title: "Erőnlét és hőmérséklet", empty: "", metrics: [
                    m("temp", "thermometer.medium", "Csuklóhőmérséklet · 30 nap", "+0,1", "°C", .normal, wave(30, 0, 0.12), -0.1...0.12, VK.terheles2),
                    m("vo2", "figure.run", "VO₂max · 90 nap", "44", "ml/kg/perc", .stale("24 napja mérve"), wave(12, 43.5, 0.6), 42.8...44.2, VK.regen),
                ]),
            ])
    }
}
#endif
