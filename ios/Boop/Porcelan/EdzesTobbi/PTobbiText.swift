import Foundation
import BoopCore
import BoopDesign

// ATLAS · Porcelán — what the Aznapi mozgás page and the Egyedi edzés list say, worked out once (Átépítés 17b,
// `mezo-r36n9.421.75`). Pure; pinned by `PTobbiTextTests`.

/// One value of a line: its picture, the number with its unit (and its meaning where the picture does not say it), and
/// how VoiceOver says it.
struct PTobbiFact: Equatable, Identifiable {
    let symbol: String
    let text: String
    let spoken: String
    var id: String { symbol + "·" + text }
}

/// The list page of the own workouts, as one value: what the old container's two optionals mean together.
enum PEgyediState: Equatable {
    case loading
    case problem(String)
    case loaded([EdzesFulCustomWorkout])
}

enum PTobbiText {

    // MARK: The day

    private static let months = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]

    /// „Kedd, dec. 8.", and „Ma, dec. 23." / „Tegnap, dec. 22." beside today: the day first, short enough for one line
    /// beside the figure. The month never parts from its day.
    static func dayTitle(_ ymd: String, today: String) -> String {
        guard let d = EdzesFulBuild.date(ymd) else { return ymd }
        let c = EdzesFulBuild.calendar.dateComponents([.month, .day], from: d)
        return "\(EdzesFulBuild.dayTitle(ymd, today: today)), \(months[(c.month ?? 1) - 1])\u{00A0}\(c.day ?? 1)."
    }

    /// The day in three lines: how long, how much it burned, how many workouts.
    static func dayFacts(_ d: DayMovement) -> [PTobbiFact] {
        var out = [PTobbiFact(symbol: "clock.fill", text: "\(MovementCopy.duration(minutes: d.movementMinutes)) mozgás",
                              spoken: "\(spokenDuration(d.movementMinutes)) mozgás")]
        if let b = d.burned {
            let about = b.source == .estimate
            out.append(PTobbiFact(symbol: "flame.fill", text: "\(about ? "kb. " : "")\(b.kcal) kcal égetés",
                                  spoken: "\(about ? "körülbelül " : "")\(b.kcal) kilokalória égetés"))
        }
        out.append(PTobbiFact(symbol: "dumbbell.fill", text: "\(d.workoutCount) edzés", spoken: "\(d.workoutCount) edzés"))
        return out
    }

    /// „2 óra 18 perc", „45 perc".
    static func spokenDuration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) perc" }
        return m == 0 ? "\(h) óra" : "\(h) óra \(m) perc"
    }

    /// The day's two loads, the rows of the closing page: a word and a bar each; the moved weight alone when the server
    /// has no ratio yet.
    static func loads(_ d: DayMovement) -> [PZarasBarRow] {
        var out: [PZarasBarRow] = []
        if NapiMozgasPage.showsLoadBar(d), let ratio = d.muscular.ratio, let level = d.muscular.level {
            out.append(PZarasBarRow(name: "Izomterhelés", value: MovementCopy.loadWord(ratio: ratio), level: level))
        } else if d.muscular.volumeKg > 0 {
            out.append(PZarasBarRow(name: "Megmozgatva", value: NapiMozgasPage.weight(d.muscular.volumeKg), level: nil))
        }
        if let c = d.cardio {
            out.append(PZarasBarRow(name: "Szívterhelés", value: MovementCopy.cardioWord(trimp: c.trimp), level: c.level))
        }
        return out
    }

    /// Eating against burning as one whole sentence, no sign in it.
    static func eatenBurned(_ c: DayMovement.CrossEffect) -> String? {
        guard let eaten = c.eatenKcal, let burned = c.burnedKcal else { return nil }
        let net = eaten - burned
        let head = "Evés \(eaten) kcal, a mozgás \(burned) kcal-t égetett el"
        if net > 0 { return head + ", így \(net) kcal maradt." }
        if net == 0 { return head + ": pontosan annyit, amennyit ettél." }
        return head + ": \(-net) kcal-lal többet, mint amennyit ettél."
    }

    /// The cross effects as an icon and a sentence each.
    static func crossEffects(_ d: DayMovement) -> [PTobbiFact] {
        d.crossEffects.compactMap { c in
            switch c.kind {
            case .eatenBurned:
                return eatenBurned(c).map {
                    PTobbiFact(symbol: "flame.fill", text: $0, spoken: $0.replacingOccurrences(of: "kcal", with: "kilokalória"))
                }
            case .protein:
                guard let g = c.proteinG, let target = c.proteinTargetG else { return nil }
                let line = MovementCopy.proteinLine(proteinG: g, targetG: target)
                return PTobbiFact(symbol: "protein", text: line, spoken: line)
            }
        }
    }

    /// „Izom: … Szív: …" as its sentences, one a paragraph.
    static func formula(_ d: DayMovement) -> [String] {
        let line = MovementCopy.formulaLine(d)
        guard let cut = line.range(of: " Szív: ") else { return [line] }
        return [String(line[..<cut.lowerBound]), String(line[cut.lowerBound...]).trimmingCharacters(in: .whitespaces)]
    }

    // MARK: One workout

    static func isGym(_ b: MovementBlock) -> Bool { b.kind == .gym }

    static func name(_ b: MovementBlock) -> String {
        isGym(b) ? (b.title ?? "Edzés") : MovementCopy.activityName(b.activity)
    }

    /// „Edzőterem", „Sport", „Órával mérve".
    static func kind(_ b: MovementBlock) -> String {
        switch b.kind {
        case .gym: "Edzőterem"
        case .sport: "Sport"
        case .health: "Órával mérve"
        }
    }

    /// „Edzőterem · 19:31–20:57": the kind, and the clock where the block has one.
    static func overline(_ b: MovementBlock) -> String {
        [kind(b), movementSpan(b)].compactMap { $0 }.joined(separator: " · ")
    }

    static func symbol(_ b: MovementBlock) -> String {
        if isGym(b) { return "dumbbell.fill" }
        return switch b.activity?.lowercased() {
        case "running": "figure.run"
        case "walking", "hike": "figure.walk"
        case "cycling", "bike": "figure.outdoor.cycle"
        case "swimming", "swim": "figure.pool.swim"
        case "volleyball": "figure.volleyball"
        case "yoga": "figure.yoga"
        case "skiing": "figure.skiing.downhill"
        default: "figure.mixed.cardio"
        }
    }

    /// The gym is the area's rose, a sport is blue, as on the Sport pages' drawings.
    static func hue(_ b: MovementBlock) -> PCHue { isGym(b) ? .load : .sky }

    /// The figure of a workout's own page: a gym day by its muscles, a sport by its kind.
    static func scene(_ b: MovementBlock) -> String {
        if isGym(b) {
            let loads = b.exercises.compactMap { e in e.muscle.map { TrainScene.Load(muscle: $0, sets: e.sets.count) } }
            return TrainScene.workout(loads, name: b.title)
        }
        let a = b.activity?.lowercased() ?? ""
        if let kind = SportKind(rawValue: a), kind != .other { return TrainScene.sport(kind) }
        return switch a {
        case "running": "futas"
        case "walking": "seta"
        case "hike": "tura"
        case "cycling", "bike": "bicikli"
        case "swimming", "swim": "uszas"
        case "volleyball": "roplabda"
        case "yoga": "joga"
        default: TrainScene.anySport
        }
    }

    static func energy(_ b: MovementBlock) -> String? {
        b.energy.map { "\($0.source == .estimate ? "kb. " : "")\($0.kcal) kcal" }
    }

    static func distance(_ b: MovementBlock) -> String? {
        guard let m = b.distanceM, m > 0 else { return nil }
        return String(format: "%.1f km", Double(m) / 1000).replacingOccurrences(of: ".", with: ",")
    }

    static func pace(_ b: MovementBlock) -> String? {
        guard let m = b.distanceM, m > 0, b.minutes > 0 else { return nil }
        let secPerKm = Int(Double(b.minutes * 60) / (Double(m) / 1000))
        return "\(secPerKm / 60):\(String(format: "%02d", secPerKm % 60)) /km"
    }

    static func stars(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier: "hu_HU"))) }

    /// What a workout's card says by itself: the time and the energy first, so they stand under each other on every card,
    /// then the moved weight or the distance. The stars are drawn beside the name.
    static func cardFacts(_ b: MovementBlock) -> [PTobbiFact] {
        var out = [PTobbiFact(symbol: "clock.fill", text: MovementCopy.duration(minutes: b.minutes), spoken: spokenDuration(b.minutes))]
        if let e = energy(b) {
            out.append(PTobbiFact(symbol: "flame.fill", text: e,
                                  spoken: e.replacingOccurrences(of: "kb.", with: "körülbelül").replacingOccurrences(of: "kcal", with: "kilokalória")))
        }
        if isGym(b), let kg = b.volumeKg, kg > 0 {
            let w = NapiMozgasPage.weight(kg)
            out.append(PTobbiFact(symbol: "dumbbell.fill", text: w,
                                  spoken: w.replacingOccurrences(of: " t", with: " tonna").replacingOccurrences(of: " kg", with: " kiló") + " megmozgatva"))
        }
        if let d = distance(b) {
            out.append(PTobbiFact(symbol: "ruler.fill", text: d, spoken: d.replacingOccurrences(of: "km", with: "kilométer")))
        }
        return out
    }

    static func cardSpoken(_ b: MovementBlock) -> String {
        ([name(b), kind(b), isGym(b) ? b.stars.map { "\(stars($0)) csillag" } : nil].compactMap { $0 } + cardFacts(b).map(\.spoken))
            .joined(separator: ", ")
    }

    /// A clay picture that is wide where the others are tall is drawn smaller, so the marks of a line weigh the same.
    static func markSize(_ symbol: String, _ size: CGFloat) -> CGFloat {
        // never under 16: a smaller mark falls back to the drawn symbol (`PCSymbol`)
        ["dumbbell.fill", "ruler.fill", "square.stack.fill"].contains(symbol) ? max(16, size * 0.8) : size
    }

    /// The numbers of one workout's page, the cells of the closing page: everything the old card's grid held.
    static func cells(_ b: MovementBlock) -> [PZarasCell] {
        var out: [PZarasCell] = []
        if isGym(b) {
            if let s = b.activeSeconds, s > 0 {
                out.append(PZarasCell(symbol: "stopwatch.fill", value: MovementCopy.clock(seconds: s), label: "aktív idő"))
            }
            if let s = b.startAt, let e = b.endAt {
                out.append(PZarasCell(symbol: "clock.fill", value: MovementCopy.clock(seconds: Int(e.timeIntervalSince(s))), label: "teljes idő"))
            } else if b.activeSeconds == nil {
                out.append(PZarasCell(symbol: "clock.fill", value: MovementCopy.duration(minutes: b.minutes), label: "időtartam"))
            }
            if let e = b.energy, let text = energy(b) {
                out.append(PZarasCell(symbol: "flame.fill", value: text, label: MovementCopy.energyLabel(e, device: b.device)))
            }
            if let kg = b.volumeKg, kg > 0 {
                out.append(PZarasCell(symbol: "dumbbell.fill", value: NapiMozgasPage.weight(kg), label: "megmozgatott súly"))
            }
            return out
        }
        if let d = distance(b) {
            out.append(PZarasCell(symbol: "ruler.fill", value: d, label: "táv"))
            if let p = pace(b) { out.append(PZarasCell(symbol: "figure.run", value: p, label: "tempó")) }
        }
        out.append(PZarasCell(symbol: "clock.fill", value: MovementCopy.duration(minutes: b.minutes), label: "időtartam"))
        if let e = b.energy, let text = energy(b) {
            out.append(PZarasCell(symbol: "flame.fill", value: text, label: MovementCopy.energyLabel(e, device: b.device)))
        }
        if let avg = b.avgHr {
            out.append(PZarasCell(symbol: "heart.fill", value: b.maxHr.map { "\(avg) / \($0)" } ?? "\(avg)",
                                  label: b.maxHr == nil ? "átlagpulzus" : "átlag / csúcspulzus"))
        }
        return out
    }

    /// Whether the page says that the heart data is missing: a gym block always, a sport only when a watch measured it
    /// and still sent no pulse (the old cards' rule).
    static func saysHeartMissing(_ b: MovementBlock) -> Bool {
        guard b.heart == nil else { return false }
        return isGym(b) || (b.avgHr == nil && b.device != nil)
    }

    // MARK: Own workouts

    static func state(workouts: [WireCustomWorkout]?, problem: String?) -> PEgyediState {
        if let problem { return .problem(problem) }
        guard let workouts else { return .loading }
        return .loaded(workouts.map(EdzesFulBuild.customWorkout))
    }

    /// The card's values: how many exercises and sets, or that it is still empty.
    static func workoutFacts(_ w: WireCustomWorkout) -> [PTobbiFact] {
        guard !w.exercises.isEmpty else { return [] }
        let sets = w.exercises.reduce(0) { $0 + $1.workingSets }
        return [PTobbiFact(symbol: "checklist", text: "\(w.exercises.count) gyakorlat", spoken: "\(w.exercises.count) gyakorlat"),
                PTobbiFact(symbol: "square.stack.fill", text: "\(sets) sorozat", spoken: "\(sets) sorozat")]
    }
}
