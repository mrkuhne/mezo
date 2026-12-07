import SwiftUI
import BoopCore
import BoopDesign

/// What the Test tab shows (spec §5.7, `mezo-r36n9.288.7`): the summary in the lit top panel, the two lead cards
/// (Alvás, Súly) and the trend cards of every other body value, grouped.
struct TestState {
    struct Summary { let checked: Int; let normal: Int; let off: [String]; let note: String }
    struct Sleep {
        let lastNight: String?          // „7 ó 12 p"; nil = no night yet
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
        let goal: String?               // „Cél: 78 kg (fogyás)"
        let series: [Double?]           // 30 days, weigh-ins on their day
        let lastWeighIn: String?        // „ma reggel" / „3 napja"
    }
    struct Metric: Identifiable {
        let id: String
        let icon: String
        let title: String
        let value: String?
        let unit: String
        let status: TestStatus?
        let series: [Double?]
        let band: ClosedRange<Double>?
        let hue: Color
        let accessibility: String
    }
    struct Group: Identifiable { let id: String; let title: String; let metrics: [Metric] }

    let summary: Summary?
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
    static func learning(_ have: Int, _ need: Int) -> TestStatus { TestStatus(text: "Még tanulom · \(have)/\(need) nap", color: VK.ink3, icon: "clock") }
    static func stale(_ t: String) -> TestStatus { TestStatus(text: t, color: VK.ink3, icon: "clock.arrow.circlepath") }
    static let none = TestStatus(text: "Nincs mérés", color: VK.ink3, icon: "minus.circle")
}

#if DEBUG
// MARK: - Spike data (`-previewTest default|off|empty`)

extension TestState {
    static func preview(_ mode: String) -> TestState {
        func wave(_ n: Int, _ base: Double, _ amp: Double, gaps: Set<Int> = []) -> [Double?] {
            (0..<n).map { i in gaps.contains(i) ? nil : base + amp * (sin(Double(i) * 0.9) + 0.6 * sin(Double(i) * 0.37)) }
        }
        if mode == "empty" {
            let none: (String, String, String, String) -> Metric = { id, icon, title, unit in
                Metric(id: id, icon: icon, title: title, value: nil, unit: unit, status: .none, series: [], band: nil,
                       hue: VK.regen, accessibility: "\(title): nincs mérés")
            }
            return TestState(
                summary: nil,
                sleep: Sleep(lastNight: nil, times: nil, score: nil, nights: [], band: nil, status: .learning(2, 7)),
                weight: Weight(kg: nil, pace: nil, paceColor: VK.ink3, goal: nil, series: [], lastWeighIn: nil),
                groups: [
                    Group(id: "comp", title: "Testösszetétel", metrics: [none("fat", "drop.fill", "Testzsír", "%"),
                                                                          none("lean", "figure.strengthtraining.traditional", "Izomtömeg", "kg")]),
                    Group(id: "heart", title: "Szív és légzés", metrics: [none("rhr", "heart.fill", "Nyugalmi pulzus", "/perc"),
                                                                          none("hrv", "waveform.path.ecg", "HRV", "ms")]),
                ])
        }
        let off = mode == "off"
        var rhr = wave(30, 54, 2.2); rhr[29] = off ? 63 : 54
        var hrv = wave(30, 52, 5); hrv[29] = off ? 38 : 55
        var nights = wave(14, 425, 28, gaps: [5]); nights[13] = off ? 338 : 432
        return TestState(
            summary: Summary(checked: 9, normal: off ? 7 : 9, off: off ? ["Nyugalmi pulzus", "HRV"] : [],
                             note: off ? "A pulzusod magasabb, a HRV-d alacsonyabb a szokásosnál — ez gyakran fáradtság vagy készülő betegség jele."
                                       : "Pulzus, HRV, légzés, oxigén, hőmérséklet, testösszetétel és VO₂max — mind a saját szokásos sávodhoz mérve."),
            sleep: Sleep(lastNight: off ? "5 ó 38 p" : "7 ó 12 p", times: off ? "00:52 – 06:30" : "23:10 – 06:22", score: off ? 58 : 86,
                         nights: nights, band: 400...455,
                         status: off ? .worse("Rövidebb a szokásosnál") : .normal),
            weight: Weight(kg: "82,4", pace: "−0,4 kg / hét", paceColor: VK.better, goal: "Cél: 78 kg · fogyás",
                           series: (0..<30).map { i in i % 3 == 1 ? nil : 84.1 - Double(i) * 0.058 + 0.3 * sin(Double(i) * 0.45) },
                           lastWeighIn: "ma reggel"),
            groups: [
                Group(id: "comp", title: "Testösszetétel", metrics: [
                    Metric(id: "fat", icon: "drop.fill", title: "Testzsír · 90 nap", value: "21,8", unit: "%", status: .better,
                           series: (0..<20).map { 23.4 - Double($0) * 0.08 + 0.2 * sin(Double($0)) }, band: 22.2...23.4, hue: VK.regen,
                           accessibility: "Testzsír 21,8 százalék, a szokásosnál jobb"),
                    Metric(id: "lean", icon: "figure.strengthtraining.traditional", title: "Izomtömeg · 90 nap", value: "61,2", unit: "kg",
                           status: .stale("6 napja mérve"), series: (0..<20).map { 60.8 + Double($0) * 0.02 + 0.15 * sin(Double($0)) },
                           band: 60.7...61.3, hue: VK.regen, accessibility: "Izomtömeg 61,2 kilogramm, 6 napja mérve"),
                ]),
                Group(id: "heart", title: "Szív és légzés", metrics: [
                    Metric(id: "rhr", icon: "heart.fill", title: "Nyugalmi pulzus · 30 nap", value: off ? "63" : "54", unit: "/perc",
                           status: off ? .worse("Magasabb a szokásosnál") : .normal, series: rhr, band: 52.5...56, hue: VK.terheles,
                           accessibility: "Nyugalmi pulzus"),
                    Metric(id: "hrv", icon: "waveform.path.ecg", title: "HRV · 30 nap", value: off ? "38" : "55", unit: "ms",
                           status: off ? .worse("Alacsonyabb a szokásosnál") : .normal, series: hrv, band: 48...57, hue: VK.regen,
                           accessibility: "HRV"),
                    Metric(id: "resp", icon: "lungs.fill", title: "Légzésszám · 30 nap", value: "14,3", unit: "/perc", status: .normal,
                           series: wave(30, 14.2, 0.4), band: 13.9...14.6, hue: VK.alvas2, accessibility: "Légzésszám"),
                    Metric(id: "spo2", icon: "drop.degreesign.fill", title: "Véroxigén · 30 nap", value: "97", unit: "%", status: .normal,
                           series: wave(30, 97, 0.5), band: 96.6...97.5, hue: VK.alvas2, accessibility: "Véroxigén"),
                ]),
                Group(id: "other", title: "Erőnlét és hőmérséklet", metrics: [
                    Metric(id: "temp", icon: "thermometer.medium", title: "Csuklóhőmérséklet · 30 nap", value: "+0,1", unit: "°C",
                           status: .normal, series: wave(30, 0, 0.12), band: -0.1...0.12, hue: VK.terheles2,
                           accessibility: "Csuklóhőmérséklet"),
                    Metric(id: "vo2", icon: "figure.run", title: "VO₂max · 90 nap", value: "44", unit: "ml/kg/perc",
                           status: .stale("12 napja mérve"), series: wave(12, 43.5, 0.6), band: 42.8...44.2, hue: VK.regen,
                           accessibility: "VO2max 44, 12 napja mérve"),
                ]),
            ])
    }
}
#endif
