import Foundation
import BoopCore
import BoopDesign

/// The sleep page's own words and rows (`mezo-r36n9.595`), pure and tested in `PAlvasTextTests`.
enum PAlvasText {
    static let stageNames = ["Ébren", "REM", "Könnyű", "Mély"]

    /// „6 óra 11 perc", „7 óra", „45 perc"; a number stays on the line of its unit.
    static func length(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return unparted(h == 0 ? "\(m) perc" : m == 0 ? "\(h) óra" : "\(h) óra \(m) perc")
    }
    /// The same as an object: „6 óra 11 percet", „7 órát".
    static func lengthObject(_ minutes: Int) -> String {
        minutes >= 60 && minutes % 60 == 0 ? unparted("\(minutes / 60) órát") : length(minutes) + "et"
    }

    /// Time in bed, only when it says more than the sleep itself.
    static func inBed(_ n: Night) -> String? {
        guard let bed = n.inBedMin ?? n.spanMin, bed > n.totalMin else { return nil }
        return "\(lengthObject(bed)) töltöttél az ágyban."
    }

    /// Between what the night's pulse moved, and its average: the device's own where it sent one, the curve's otherwise.
    /// A device's average off the curve (it measured another stretch) is left out.
    static func pulse(_ p: NightPulse, average: Int?) -> String {
        let low = Int((p.lowest?.bpm ?? 0).rounded()), high = Int((p.highest?.bpm ?? 0).rounded()), mean = average ?? p.average
        guard low < high else { return "Végig percenként \(low)\u{a0}ütés volt." }
        return "Percenként \(low) és \(high)\u{a0}ütés között mozgott" + ((low...high).contains(mean) ? ", átlagosan \(mean)\u{a0}volt." : ".")
    }

    /// „23:10-kor feküdtél le és 06:45-kor keltél.", where no axis shows it.
    static func times(_ n: Night) -> String? {
        guard let b = n.bedtime, let w = n.wakeup else { return nil }
        return "\(b)-kor feküdtél le és \(w)-kor keltél."
    }

    /// The night's stages: awake first, then the sleep from the lightest to the deepest name; shares are of the time
    /// asleep, so the awake row has a bar but no percent. A stage without a minute is left out.
    static func stageRows(_ n: Night) -> [PCStageLegend.Row] {
        guard let minutes = n.stageMinutes else { return [] }
        let asleep = Double(max(minutes[1...].reduce(0, +), 1))
        return minutes.indices.filter { minutes[$0] > 0 }.map { i in
            .init(stage: i, label: stageNames[i], time: length(minutes[i]), share: Double(minutes[i]) / asleep, writesShare: i > 0)
        }
    }

    /// The whole night for VoiceOver.
    static func spoken(_ n: Night) -> String {
        var s = "\(length(n.totalMin)) alvás."
        if let b = n.bedtime, let w = n.wakeup { s += " Lefekvés \(b), ébredés \(w)." }
        return s
    }

    /// „December 30., szerda", for a night of the chart.
    static func day(_ date: String) -> String {
        guard let d = parsed(date) else { return date }
        let s = dayNames.string(from: d)
        return s.prefix(1).uppercased() + s.dropFirst()
    }
    /// One letter or two under a bar.
    static func dayLetter(_ date: String) -> String {
        guard let d = parsed(date) else { return "" }
        return ["V", "H", "K", "Sz", "Cs", "P", "Sz"][calendar.component(.weekday, from: d) - 1]
    }

    // MARK: - The bar rows of the charts

    static func columns(_ days: [NightDay]) -> [PCNightStack.Column] {
        days.map { d in
            let stages = d.night?.stageMinutes
            let spoken = d.night.map { "\(day(d.date)), \(length($0.totalMin)) alvás" + (stages.map { ", ebből \(length($0[3])) mély" } ?? "") } ?? ""
            return .init(id: d.date, label: dayLetter(d.date), spoken: spoken, total: d.night?.totalMin,
                         stages: stages.map { Array($0[1...]) })
        }
    }

    static func rhythmStatus(_ r: NightRhythm, target: String?) -> String? {
        switch (r.averageBed, target) {
        case let (a?, t?): "Átlagosan \(a)-kor fekszel le, ma \(t) a cél."
        case let (a?, nil): "Átlagosan \(a)-kor fekszel le."
        case let (nil, t?): "Ma este \(t) a cél."
        case (nil, nil): nil
        }
    }

    /// Minutes over the nights as a trend: last night against the month's average; nil under five known nights.
    struct Trend: Identifiable {
        let id: String, icon: String, name: String, state: String, values: [Double?]
        var spoken: String { "\(name). \(state)" }
    }
    /// `unit` closes the sentence where the values are bare numbers.
    static func trend(_ id: String, icon: String, name: String, days: [NightDay], value: (Night) -> Int?, says: (Int) -> String,
                      unit: String = "") -> Trend? {
        let values = days.map { $0.night.flatMap(value) }
        let known = values.compactMap { $0 }
        guard known.count >= 5 else { return nil }
        let average = Int((Double(known.reduce(0, +)) / Double(known.count)).rounded())
        let last = values.last.flatMap { $0 }.map { "Ma \(says($0)), átlagosan \(says(average))\(unit)." }
        return Trend(id: id, icon: icon, name: name, state: last ?? "Átlagosan \(says(average))\(unit).", values: values.map { $0.map(Double.init) })
    }

    /// A stage's minutes; nil for a night whose stages nobody measured, so that it draws no zero.
    static func stage(_ minutes: Int?, of n: Night) -> Int? { n.stageMinutes == nil ? nil : minutes }

    // MARK: - What he would ask Atlas

    /// The chat opens with this written in; he can rewrite it or send it as it is.
    static func question(_ n: Night?, targetMin: Int?) -> String {
        guard let n else { return "Beszéljük meg az alvásomat! Mire figyeljek ma este?" }
        var s = "Beszéljük meg a mai alvásomat! \(lengthObject(n.totalMin)) aludtam"
        if let b = n.bedtime, let w = n.wakeup { s += ", \(b)-kor feküdtem le és \(w)-kor keltem" }
        s += "."
        // eight hours where his own need is not known yet
        let short = Double(n.totalMin) < Double(targetMin ?? 480) * 0.9
        return s.replacingOccurrences(of: "\u{a0}", with: " ") + (short ? " Miért lett ilyen rövid, és mit tegyek ma este?" : " Mi segített, és mire figyeljek ma este?")
    }

    // MARK: - Sleeps of the day

    /// The last ones of the fortnight that ends on `today`, the newest first, and how many there were in all.
    static func naps(_ all: [DaytimeSleep], today: String, show: Int = 3) -> (rows: [DaytimeSleep], count: Int) {
        guard let end = parsed(today), let first = calendar.date(byAdding: .day, value: -13, to: end) else { return ([], 0) }
        let from = dayKeys.string(from: first)
        let recent = all.filter { $0.date >= from && $0.date <= today }.sorted { ($0.date, $0.start) > ($1.date, $1.start) }
        return (Array(recent.prefix(show)), recent.count)
    }

    /// From 18:00 it is an evening sleep, as the server calls it too („Esti alvás" among the hours before the night).
    static func napsHead(_ rows: [DaytimeSleep]) -> (title: String, icon: String) {
        let evenings = rows.filter { $0.start >= "18:00" }.count
        return evenings == 0 ? ("Alvás napközben", "sun.max.fill")
            : evenings == rows.count ? ("Alvás este", "moon.zzz.fill") : ("Alvás napközben és este", "sun.max.fill")
    }

    /// „Ma", „Tegnap", „December 30., szerda".
    static func napDay(_ date: String, today: String) -> String {
        guard let d = parsed(date), let t = parsed(today) else { return date }
        return switch calendar.dateComponents([.day], from: d, to: t).day { case 0: "Ma"; case 1: "Tegnap"; default: day(date) }
    }

    /// „13:10 és 14:05 között".
    static func napTimes(_ s: DaytimeSleep) -> String { "\(s.start) és \(s.end) között" }

    // MARK: - The hours before the night

    static func beforeStatus(_ b: NightBefore) -> String {
        if b.notableCount > 0 { return "\(b.notableCount) dolog számíthatott" }
        // a bedtime alone is no evening one could judge
        return b.items.allSatisfy { $0.kind == "bedtime" } ? "Keveset tudok róla" : "Nem látok semmi feltűnőt"
    }

    static func symbol(_ i: NightBefore.Item) -> String {
        switch i.kind {
        case "bedtime": "bed.double.fill"
        case "nap": i.title == "Esti alvás" ? "moon.zzz.fill" : "sun.max.fill"
        case "dusk": "sunset.fill"
        case "training": i.title == "Röplabda" ? "volleyball.fill" : i.title == "Edzés" ? "dumbbell.fill" : "figure.run"
        case "load": "bolt.fill"
        case "meal": "fork.knife"
        case "drink", "caffeine": "mug.fill"
        case "water": "drop.fill"
        case "alcohol": "wineglass.fill"
        case "stress": "brain.fill"
        case "pulse": "waveform.path.ecg"
        default: "clock.fill"
        }
    }

    static func spoken(_ i: NightBefore.Item) -> String {
        [i.notable ? "Számíthatott." : nil, i.title + (i.time.map { ", \($0)." } ?? "."), i.text].compactMap { $0 }.joined(separator: " ")
    }

    /// How it stands with the hour of darkness, which only the phone can tell.
    enum Darkness { case told, notAsked, refused, noPlace, never }

    /// What is missing from the evening, in one place.
    static func leftOut(_ notSeen: String?, darkness: Darkness) -> String? {
        let dark: String? = switch darkness {
        case .told, .notAsked: nil
        case .refused: "Azt, hogy mikor sötétedett be, a helyzeted nélkül nem tudom."
        case .noPlace: "Most nem látom, merre vagy, ezért azt sem tudom, mikor sötétedett be."
        case .never: "Ahol vagy, ilyenkor nem sötétedik be teljesen."
        }
        let parts = [notSeen, dark].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC") ?? .gmt; return c
    }()
    private static let dayNames = formatter("MMMM d., EEEE"), dayKeys = formatter("yyyy-MM-dd")
    private static func formatter(_ f: String) -> DateFormatter {
        let d = DateFormatter(); d.calendar = calendar; d.timeZone = calendar.timeZone; d.locale = Locale(identifier: "hu_HU"); d.dateFormat = f
        return d
    }
    private static func parsed(_ ymd: String) -> Date? { dayKeys.date(from: ymd) }
}
