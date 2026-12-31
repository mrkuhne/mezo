import SwiftUI
import BoopCore
import BoopDesign

/// What a score page shows for one score (spec §5.3): a pure picture of the brief and the vital readings.
struct ScoreDetailContent {
    struct Value {
        let icon, title: String; let value: String?; let unit: String; let delta: String?; let deltaColor: Color; let note: String
        /// Set while the value is not ready and the server said what it has of what it needs (mezo-r36n9.526): the page
        /// draws the count in the value's place; `note` then carries the same in words.
        var wait: WaitProgress? = nil
        var waitSentence: String? = nil
        /// The drawn 3D icon (`kaja-<art>`) once it exists; the gloss over `icon` stands in until then.
        var art: String? {
            switch icon {
            case burnedEnergySymbol: String(burnedEnergyArt.dropFirst("kaja-".count))
            case "figure.walk": "ikon-steps"
            case "waveform.path.ecg": "ikon-hrv"
            case "heart.fill": "ikon-heart-rate"
            case "bed.double.fill": "ikon-sleep-time"
            case "moon.zzz.fill": "ikon-deep-sleep"
            case "figure.strengthtraining.traditional": "ikon-load"
            default: nil
            }
        }
    }
    struct Reading { let title: String; let text: String }
    struct Trend {
        let icon, title: String; let value: String?; let unit: String
        let status: (text: String, color: Color, icon: String)?
        let series: [Double?]; let band: ClosedRange<Double>?; let accessibility: String
    }

    let kind: ScoreKind
    let ring: ScoreRing
    let hue: VKHue
    let tone: VKHeroTone
    let heroWord: String
    let baseline: String
    let values: [Value]
    /// Terhelés only: the last 7 days against the usual week, full width under the two values (`mezo-r36n9.288.20`).
    let week: Value?
    /// Regeneráció only: what the score is made of (`mezo-r36n9.288.21`); nil from an older server.
    let breakdown: Brief.Regeneracio?
    let reading: Reading?
    let whyNoData: String?
    let timeline: [TimelineEntry]
    let trends: [Trend]

    init(kind: ScoreKind, brief: Brief?, vitals: [VitalKind: VitalReading], vitalsUnavailable: Bool) {
        self.kind = kind
        let ring = dailyScores(brief).first { $0.kind == kind }!
        self.ring = ring
        let all = brief.map(dayTimeline) ?? []
        let sum = kind == .regeneracio ? brief?.regeneracio : nil
        breakdown = sum
        // HRV is shown next to the breakdown only when a device really sends it
        let hasHrv = vitals[.hrv].map { $0.today != nil || $0.series.contains { $0 != nil } } ?? false
        week = switch kind {
        case .terheles: brief?.terheles.flatMap { $0.personal == nil ? nil : Self.weekValue($0) }
        case .regeneracio: sum != nil && hasHrv ? Self.vitalValue(.hrv, "waveform.path.ecg", "Nyugalmi HRV", vitals) : nil
        case .alvas: nil
        }
        switch kind {
        case .regeneracio:
            hue = .regeneracio; tone = .regeneracio
            let m = brief?.metric(.forma)
            heroWord = ring.percent == nil ? "" : (m?.headline ?? "")
            // without a server caption the ring's is the headline, which the dial already says
            baseline = ring.percent == nil ? "" : sum != nil ? (m?.caption ?? "") : ring.caption
            values = [sum.map(Self.sleepWeekValue) ?? Self.vitalValue(.hrv, "waveform.path.ecg", "Nyugalmi HRV", vitals),
                      Self.vitalValue(.restingHr, "heart.fill", vitals[.restingHr]?.name ?? "Nyugalmi pulzus", vitals)]
            whyNoData = ring.percent == nil
                ? "Ma még nincs elég adatom. Ha beírod a tegnapi alvásod a „+” gombbal, azonnal kiszámolom." : nil
            // the „why" card already says it when there is no score
            reading = ring.percent == nil ? nil
                : m.flatMap { $0.sentence.isEmpty ? nil : Reading(title: $0.headline.isEmpty ? "Boop olvasata" : $0.headline, text: $0.sentence) }
            timeline = all.filter { [.sleep, .checkin, .workout, .sport].contains($0.kind) }
            trends = (sum == nil || hasHrv ? [Self.vitalTrend(.hrv, "waveform.path.ecg", "Nyugalmi HRV", vitals)] : [])
                + [Self.vitalTrend(.restingHr, "heart.fill", vitals[.restingHr]?.name ?? "Nyugalmi pulzus", vitals)]
        case .alvas:
            hue = .alvas; tone = .alvas
            let m = brief?.metric(.alvas)
            let sleep = brief?.day.sleep
            heroWord = ring.percent == nil ? "" : (m?.headline ?? "")
            baseline = sleep.map { s in
                [s.bedtime.map { "Lefekvés \($0)" }, s.wakeup.map { "ébredés \($0)" }].compactMap { $0 }.joined(separator: " · ")
            } ?? ""
            let target = brief?.day.bedtimeTarget
            values = [
                Value(icon: "bed.double.fill", title: "Alvásidő", value: sleep.map { sleepDuration($0.totalMin) }, unit: "",
                      delta: nil, deltaColor: VK.ink2, note: target.map { "Ma este cél: \($0)" } ?? "tegnap éjjel"),
                Value(icon: "moon.zzz.fill", title: "Mélyalvás", value: sleep?.deepMin.map(sleepDuration), unit: "",
                      delta: nil, deltaColor: VK.ink2, note: "tegnap éjjel"),
            ]
            reading = m.flatMap { $0.sentence.isEmpty ? nil : Reading(title: $0.headline.isEmpty ? "Boop olvasata" : $0.headline, text: $0.sentence) }
            whyNoData = ring.percent == nil
                ? "Nem látom a tegnapi éjszakát. Ha nem volt rajtad az óra, a „+” gombbal kézzel is rögzítheted az alvást." : nil
            timeline = all.filter { $0.kind == .sleep || $0.kind == .bedtime }
            let deep = (brief?.day.deepSleepWeek ?? []).map { $0.map(Double.init) }
            let known = deep.compactMap { $0 }.sorted()
            let deepBand: ClosedRange<Double>? = known.count >= 5 ? percentile(known, 0.2)...percentile(known, 0.8) : nil
            trends = [
                Trend(icon: "moon.zzz.fill", title: "Mélyalvás · 7 nap", value: (deep.last ?? nil).map { "\(Int($0))" }, unit: "perc",
                      status: nil, series: deep, band: deepBand,
                      accessibility: "Mélyalvás az elmúlt hét napban" + ((deep.last ?? nil).map { ", tegnap \(Int($0)) perc" } ?? "")),
                Self.vitalTrend(.restingHr, "heart.fill", vitals[.restingHr]?.name ?? "Nyugalmi pulzus", vitals),
            ]
        case .terheles:
            hue = .terheles; tone = .terheles
            let t = brief?.terheles
            heroWord = switch t?.state {
            case .under: "A cél alatt"
            case .in: "A célsávban"
            case .over: "A cél felett"
            case .learning: "Ma még nincs cél"
            default: ""
            }
            baseline = ring.band.map { "Mai cél: \($0.lowerBound)–\($0.upperBound) % — a Regenerációdból" } ?? ""
            let steps = brief?.day.steps
            let kcal = brief?.day.activeKcal
            values = [
                Self.measured(.steps, "figure.walk", "Lépés", steps.map(Double.init), vitals,
                              goal: brief.map { "cél \(maThousands($0.day.stepsGoal))" }),
                Self.measured(.activeKcal, burnedEnergySymbol, "Aktív energia", kcal.map(Double.init), vitals, goal: nil),
            ]
            reading = Self.terhelesReading(ring: ring, state: t?.state)
            whyNoData = ring.percent == nil
                ? "Ma még nem látok se lépést, se edzést. Amint az órád vagy a telefonod szinkronizál, vagy rögzítesz egy edzést, megjelenik." : nil
            timeline = all.filter { $0.kind == .workout || $0.kind == .sport }
            trends = [Self.vitalTrend(.steps, "figure.walk", "Lépés", vitals),
                      Self.vitalTrend(.activeKcal, burnedEnergySymbol, "Aktív energia", vitals)]
        }
        _ = vitalsUnavailable
    }

    private static func sleepWeekValue(_ r: Brief.Regeneracio) -> Value {
        Value(icon: "bed.double.fill", title: "Alvás · 7 nap", value: r.sleepWeekAvgMin.map { nbsp(sleepDuration($0)) }, unit: "",
              delta: nil, deltaColor: VK.ink2,
              note: r.sleepTargetMin.map { "átlag, a célod \(nbsp($0 % 60 == 0 ? "\($0 / 60) ó" : sleepDuration($0)))" } ?? "átlag")
    }

    /// A length never breaks across two lines.
    private static func nbsp(_ s: String) -> String { s.replacingOccurrences(of: " ", with: "\u{00A0}") }

    private static func weekValue(_ t: Brief.Terheles) -> Value {
        let word: String? = switch t.week?.state {
        case .less: "A szokásosnál kevesebb"
        case .usual: "A szokásos szinten"
        case .more: "A szokásosnál több"
        case nil: nil
        }
        if t.week == nil, let wait = t.weekWait, wait.state == .collecting, wait.isShort, let c = wait.counts.first {
            let sentence = "\(waitNumberWord(c.need)) edzésnap után a szokásos hetedhez mérlek."
            return Value(icon: "figure.strengthtraining.traditional", title: "Az elmúlt 7 nap", value: nil, unit: "", delta: nil,
                         deltaColor: VK.ink2, note: "\(c.have) / \(c.need) \(waitUnitWord(c.unit)). \(sentence)",
                         wait: wait, waitSentence: sentence)
        }
        // one calm colour for all three: a heavier or lighter week is no verdict
        return Value(icon: "figure.strengthtraining.traditional", title: "Az elmúlt 7 nap", value: t.week.map { "\($0.percent)" },
                     unit: t.week == nil ? "" : "%", delta: word, deltaColor: VK.ink2,
                     note: t.week == nil ? "Akkor hasonlítom össze, ha az ezt megelőző 4 hétben legalább 6 napon edzettél vagy sportoltál."
                                         : "100 % a szokásos heted: az ezt megelőző 4 hét átlaga, edzéssel, sporttal és lépésekkel.")
    }

    private static func terhelesReading(ring: ScoreRing, state: Brief.Terheles.State?) -> Reading? {
        guard let p = ring.percent else { return nil }
        guard let band = ring.band else {
            return Reading(title: "Ma eddig \(p) %", text: "A mai célsávodat a Regenerációdból számolom. Ahhoz ma még nincs elég adat, ezért csak a terhelést mutatom.")
        }
        let text: String = switch state {
        // walking alone tops out at 25 % (the server's movement cap), so it is offered only where it can help
        case .under: "Ma eddig \(p) %, a mai célod \(band.lowerBound)–\(band.upperBound) %. "
            + (band.lowerBound <= 25 ? "Belefér még egy edzés vagy egy hosszabb séta." : "Belefér még egy edzés vagy sport.")
        case .over: "Ma eddig \(p) %, ez a mai célod (\(band.lowerBound)–\(band.upperBound) %) felett van. Este pihenj, és feküdj le időben."
        default: "Ma eddig \(p) %, épp a mai célodban (\(band.lowerBound)–\(band.upperBound) %). Ezt a szintet érdemes tartani."
        }
        return Reading(title: "A mai terhelésed", text: text)
    }

    /// A value card of a vital: today's value, how it sits against your usual range.
    private static func vitalValue(_ k: VitalKind, _ icon: String, _ title: String, _ r: [VitalKind: VitalReading]) -> Value {
        measured(k, icon, title, r[k]?.today, r, goal: nil)
    }

    private static func measured(_ k: VitalKind, _ icon: String, _ title: String, _ value: Double?,
                                 _ r: [VitalKind: VitalReading], goal: String?) -> Value {
        let reading = r[k]
        let normal = reading?.normal
        let note: String = normal.map { "szokásos \(k.format($0.lowerBound))–\(k.format($0.upperBound))" }
            ?? (reading?.calibrating.map { "még tanulom (\($0.have)/\($0.need) nap)" } ?? (goal ?? "nincs még adat"))
        var delta: String?
        var color = VK.ink2
        // steps and active energy still grow during the day: no verdict against a whole day's normal
        let cumulative = k == .steps || k == .activeKcal
        if let value, let normal, !cumulative {
            if normal.contains(value) { delta = "a szokásos sávban" }
            else {
                let above = value > normal.upperBound
                let diff = above ? value - normal.upperBound : normal.lowerBound - value
                delta = "\(above ? "+" : "−")\(k.format(diff)) a szokásodhoz"
                let good: Bool = switch k.polarity {
                case .higherBetter: above
                case .higherWorse: !above
                case .neutral: false
                }
                color = good ? VK.better : VK.worse
            }
        }
        return Value(icon: icon, title: title, value: value.map(k.format), unit: k == .steps ? "" : k.unit,
                     delta: delta, deltaColor: color, note: note)
    }

    private static func vitalTrend(_ k: VitalKind, _ icon: String, _ title: String, _ r: [VitalKind: VitalReading]) -> Trend {
        let reading = r[k]
        // steps and active kcal grow through the day: today so far is no verdict against a whole-day normal
        let cumulative = k == .steps || k == .activeKcal
        let verdict: (text: String, color: Color, icon: String)? = switch reading?.status {
        case .inRange: ("Normál tartomány", VK.better, "checkmark.circle.fill")
        case .better: ("A szokásosnál jobb", VK.better, "arrow.up.circle.fill")
        case .worse: ("Eltér a szokásostól", VK.worse, "exclamationmark.circle.fill")
        case .calibrating: ("Még tanulom", VK.ink3, "clock")
        default: nil
        }
        let status = cumulative ? (reading?.today == nil ? nil : ("Ma eddig", VK.ink3, "clock")) : verdict
        let value = reading?.today.map(k.format)
        let label = "\(title)" + (value.map { ", ma \($0)" } ?? ", ma nincs adat") + (status.map { ", \($0.text)" } ?? "")
        return Trend(icon: icon, title: "\(title) · 30 nap", value: value, unit: k == .steps ? "" : k.unit, status: status,
                     series: reading?.series ?? [], band: reading?.normal, accessibility: label)
    }
}
