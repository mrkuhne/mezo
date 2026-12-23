import Foundation

// What one exercise's sets, reps and reserve do to the plan it stands in, and what fits that plan best
// (mezo-r36n9.421.63, owner 2026-12-23: „mire milyen hatással van + az ajánlásokat … kódszintű"). Rules only, no AI.
//
// The server stays the judge: the band, the minutes, the heavy neighbour days and the split of missing or extra sets
// (`proposal`) are its evaluation's, and a value its style stamped is the style's value. The advice therefore never
// says anything else than „Igazítsd a sávba" does. Only what the evaluator has no answer for is decided here: his own
// values, a day that is too long, and more reserve than the style's stamp next to a sport or a heavy day.

/// Everything the advice reads: the row, the plan around it, his goals and his last sets.
public struct AdvisorContext: Equatable, Sendable {
    public var exercise: DraftExercise
    public var dayIndex: Int
    public var days: [DraftDay]
    public var tier: MuscleTier
    /// The row's own style, else the block's.
    public var style: BlockStyle?
    /// The muscle's weekly band; nil where none applies (core, a jump, a custom workout, no evaluation yet).
    public var band: ClosedRange<Int>?
    /// The evaluator's edit for this row, and the row (name, day) it picked instead when it is another one.
    public var proposed: Int
    public var proposedElsewhere: String?
    /// The evaluator would only touch the running workout's day, which nobody edits today.
    public var proposedOnLockedDay: Bool
    /// The server weighs techniques (and pins a rest pause) only with an edzésmód and the Technikák switch on.
    public var techniquesActive: Bool
    public var minutes: Int?
    public var minutesTarget: Int?
    /// He is losing weight (his running goal).
    public var deficit: Bool
    /// He has a sport on this day, and it already works this muscle.
    public var sportLoads: Bool
    /// The next or previous day that also trains the muscle heavily.
    public var heavyNeighbour: String?
    public var last: RecordSet?
    /// Hungarian names of the muscles that work along.
    public var helpers: [String]

    public init(exercise: DraftExercise, dayIndex: Int, days: [DraftDay], tier: MuscleTier = .grow, style: BlockStyle? = nil,
                band: ClosedRange<Int>? = nil, proposed: Int = 0, proposedElsewhere: String? = nil,
                proposedOnLockedDay: Bool = false, techniquesActive: Bool = false, minutes: Int? = nil, minutesTarget: Int? = nil, deficit: Bool = false, sportLoads: Bool = false,
                heavyNeighbour: String? = nil, last: RecordSet? = nil, helpers: [String] = []) {
        self.exercise = exercise; self.dayIndex = dayIndex; self.days = days; self.tier = tier; self.style = style
        self.band = band; self.proposed = proposed; self.proposedElsewhere = proposedElsewhere
        self.proposedOnLockedDay = proposedOnLockedDay; self.techniquesActive = techniquesActive; self.minutes = minutes
        self.minutesTarget = minutesTarget; self.deficit = deficit; self.sportLoads = sportLoads
        self.heavyNeighbour = heavyNeighbour; self.last = last; self.helpers = helpers
    }

    /// The muscle's counted sets in the week, from the draft (at once, without waiting for the server).
    public var weekSets: Int { days.flatMap(\.exercises).filter { $0.muscle == exercise.muscle && $0.counts }.reduce(0) { $0 + $1.sets } }
    public var daySets: Int {
        guard days.indices.contains(dayIndex) else { return 0 }
        return days[dayIndex].exercises.filter { $0.muscle == exercise.muscle && $0.counts }.reduce(0) { $0 + $1.sets }
    }
    /// What the technique set weighs more against the caps: the server's `TechniqueRules.capExtra` with
    /// `technique.cap-weight` 2 (the half reps of a challenge are the challenge's own, counted once).
    var capExtra: Int {
        guard techniquesActive else { return 0 }
        let technique = exercise.technique != .none && !(exercise.challenge && exercise.technique == .partials)
        return (technique ? 1 : 0) + (exercise.challenge ? 1 : 0)
    }
    /// „hétfőn"
    public var dayOn: String { days.indices.contains(dayIndex) ? Self.on(days[dayIndex].name) : "" }

    public static func on(_ day: String) -> String {
        let d = day.lowercased()
        return ["hétfő": "hétfőn", "kedd": "kedden", "szerda": "szerdán", "csütörtök": "csütörtökön", "péntek": "pénteken",
                "szombat": "szombaton", "vasárnap": "vasárnap"][d] ?? d
    }
}

public struct ExerciseAdvice: Equatable, Sendable {
    public let sets: Int
    public let repMin: Int, repMax: Int
    public let reserve: Int
    /// Why, the most important first; plain sentences.
    public let reasons: [String]

    public func matches(_ e: DraftExercise) -> Bool {
        sets == e.sets && repMin == e.repMin && repMax == e.repMax && reserve == e.targetRIR
    }
}

public enum PlanAdvisor {
    // MARK: the advice

    public static func advice(_ c: AdvisorContext) -> ExerciseAdvice {
        let (sets, setWhy) = sets(c)
        let (reps, repWhy) = reps(c)
        let (reserve, reserveWhy) = reserve(c)
        return ExerciseAdvice(sets: sets, repMin: reps.0, repMax: reps.1, reserve: reserve, reasons: [setWhy, repWhy, reserveWhy].compactMap { $0 })
    }

    private static func sets(_ c: AdvisorContext) -> (Int, String?) {
        let e = c.exercise
        let muscle = SubMuscles.groupName(e.muscle).lowercased()
        let extra = c.capExtra
        let most = EditorRules.maxSetsPerExercise - extra
        // Over the cap, unless the evaluator takes even more away for the week.
        if e.sets > most, e.sets + min(0, c.proposed) >= most {
            return (most, extra > 0 ? "A technikás utolsó sorozat \(extra == 1 ? "kettőnek" : "háromnak") számít, ezért itt \(most) sorozat a hasznos felső határ."
                                    : "Egy gyakorlaton \(most) sorozat fölött már csak a fáradás nő.")
        }
        guard let band = c.band else { return (e.sets, nil) }
        let week = c.weekSets
        if c.proposed != 0 {
            let to = min(RepRange.setsRange.upperBound, max(1, e.sets + c.proposed))
            return (to, c.proposed > 0
                ? "\(goal(c.tier, muscle)) heti \(band.lowerBound)–\(band.upperBound) sorozat kell, most \(week) van. Itt fér el a legjobban."
                : "\(goal(c.tier, muscle)) heti \(band.lowerBound)–\(band.upperBound) sorozat elég, most \(week) van. Innen hiányzik a legkevésbé.")
        }
        if !band.contains(week), c.proposedOnLockedDay {
            return (e.sets, "Ma ennél többet nem igazítanék: a mostani edzésed napját érintené. Utána újra megnézem.")
        }
        if week < band.lowerBound {
            let gap = band.lowerBound - week
            if let o = c.proposedElsewhere { return (e.sets, "A hiányzó \(gap) sorozat jobb helyen van itt: \(o).") }
            return (e.sets, "Még \(gap) sorozat hiányzik, de a mostani gyakorlatokra már nem fér több. Egy új gyakorlat segítene.")
        }
        if week > band.upperBound {
            return (e.sets, c.proposedElsewhere.map { "A fölösleg inkább innen jöhet le: \($0)." })
        }
        // Inside the band: a set may still go when the day is too long or too much for the muscle, never out of the band.
        let day = c.days.indices.contains(c.dayIndex) ? c.days[c.dayIndex].exercises.filter(\.counts) : []
        let room = min(week - band.lowerBound, e.sets - 2)
        let over = c.daySets - EditorRules.maxSetsPerMuscleSession
        if over > 0, room > 0, e.sets == day.filter({ $0.muscle == e.muscle }).map(\.sets).max() {
            return (e.sets - min(over, room), "Egy edzésen \(EditorRules.maxSetsPerMuscleSession) sorozat fölött egy izom már nem kap többet, és így is a sávban marad.")
        }
        if let m = c.minutes, let t = c.minutesTarget, m > t, room > 0, e.sets == day.map(\.sets).max() {
            return (e.sets - 1, "A nap \(m - t) perccel hosszabb, mint amennyi időd van. Innen lejöhet egy sorozat, így is a sávban marad.")
        }
        if c.heavyNeighbour != nil || (c.deficit && c.tier != .emphasize) {
            return (e.sets, c.deficit && c.tier != .emphasize
                ? "Fogyás közben nem tennék rá többet: \(week) sorozattal a sávban vagy, ez elég."
                : "Nem tennék rá többet: \(week) sorozattal a sávban vagy, és a szomszédos napon is sokat kap.")
        }
        return (e.sets, "Ezzel heti \(week) sorozat jut rá, ez a \(band.lowerBound)–\(band.upperBound) közötti sávban van.")
    }

    private static func goal(_ tier: MuscleTier, _ muscle: String) -> String {
        switch tier {
        case .emphasize: "Hangsúlyos izomnak"
        case .grow: "Az építéshez"
        case .maintain: "A megtartáshoz"
        }
    }

    private static func reps(_ c: AdvisorContext) -> ((Int, Int), String?) {
        let e = c.exercise
        if c.techniquesActive, e.technique == .restPause { return ((SetTechnique.restPauseReps, SetTechnique.restPauseReps), "A Rest pause fix \(SetTechnique.restPauseReps) ismétléssel megy.") }
        guard e.type != "plyo" else { return ((e.repMin, e.repMax), nil) }
        let own = e.overrides.contains("repRange")
        let r = RepRange.recommended(style: c.style, main: e.type == "compound")
        // The style's stamp, or his own narrower range inside the style's: nothing to say against it.
        if (c.style != nil && !own && !e.identityChanged) || (e.repMin >= r.min && e.repMax <= r.max) { return ((e.repMin, e.repMax), nil) }
        let mode = c.style.map { " (\($0.name))" } ?? ""
        return ((r.min, r.max), e.type == "compound"
            ? "Több izmot mozgat egyszerre, ezért \(r.label) ismétlés a jó sáv rá.\(mode)"
            : "Egy izomra megy, ezért \(r.label) ismétléssel hozza a legtöbbet.\(mode)")
    }

    private static func reserve(_ c: AdvisorContext) -> (Int, String?) {
        let e = c.exercise
        guard e.type != "plyo" else { return (e.targetRIR, nil) }
        let stamped = c.style != nil && !e.overrides.contains("targetRir") && !e.identityChanged
        let table = baseReserve(style: c.style, exercise: e)
        // Without an edzésmód the table is only a guide: one away from it is still right.
        let base = stamped || (c.style == nil && abs(e.targetRIR - table) <= 1) ? e.targetRIR : table
        // „Két sorozat bukásig" is a choice of its own: the zero it stamped is not argued with.
        if stamped, base == 0 { return (base, nil) }
        if base < 2, c.sportLoads { return (2, "Aznap a sport is megdolgoztatja, ezért hagyj benne 2 ismétlést.") }
        if base < 2, let n = c.heavyNeighbour { return (2, "\(sentence(AdvisorContext.on(n))) is sokat kap ez az izom, ezért hagyj benne 2 ismétlést.") }
        if e.targetRIR == base { return (base, nil) }
        if e.targetRIR < base {
            return (base, c.exercise.stable ? "\(base) ismétlés tartalékkal is majdnem ugyanannyit fejlődsz, kevesebb fáradással."
                                            : "Szabad súlynál \(base) ismétlés tartalékkal biztonságosabb, és kevésbé fáraszt el.")
        }
        return (base, "Mehetsz közelebb a bukáshoz: \(base == 0 ? "ebben az edzésmódban bukásig" : "\(base) ismétlés tartalék elég").")
    }

    /// The style table's reserve (`mezo.train.style`, application.yml), for a row he set himself or added.
    static func baseReserve(style: BlockStyle?, exercise e: DraftExercise) -> Int {
        let compound = e.type == "compound"
        let legs = ["quad", "ham", "glute"].contains(e.muscle)
        switch style ?? .balanced {
        case .balanced: return compound ? (legs ? 3 : e.stable ? 1 : 2) : 1
        case .volume: return 2
        case .heavy: return compound ? 2 : 1
        case .allout: return e.stable ? 0 : 1
        }
    }

    // MARK: the effects

    public enum Topic: String, Equatable, Sendable { case week, day, time, effort, weight, neighbour, helpers }

    /// One sentence each, no line under it (owner 2026-12-23).
    public struct Effect: Equatable, Sendable, Identifiable {
        public let topic: Topic
        public let title: String
        /// Something he should look at.
        public let attention: Bool
        public var id: String { topic.rawValue }
    }

    /// What the row does to the plan now, in the order he needs it.
    public static func effects(_ c: AdvisorContext) -> [Effect] {
        let e = c.exercise
        let muscle = SubMuscles.groupName(e.muscle)
        var out: [Effect] = []
        if let band = c.band {
            let week = c.weekSets
            let place = week < band.lowerBound ? "\(band.lowerBound - week) hiányzik" : week > band.upperBound ? "\(week - band.upperBound) túl sok" : "a sávban"
            out.append(Effect(topic: .week, title: "\(muscle): heti \(week) sorozat, \(place)", attention: !band.contains(week)))
            if c.daySets > EditorRules.maxSetsPerMuscleSession {
                out.append(Effect(topic: .day, title: "\(muscle) \(c.dayOn): \(c.daySets) sorozat, \(EditorRules.maxSetsPerMuscleSession) fölött már nem segít", attention: true))
            }
        }
        if let m = c.minutes, m > 0 {
            let over = c.minutesTarget.map { m > $0 } ?? false
            out.append(Effect(topic: .time, title: "Az edzés \(m) perc" + (c.minutesTarget.map { over ? ", \(m - $0) perccel több az idődnél" : ", belefér a \($0) percedbe" } ?? ""),
                              attention: over))
        }
        if e.type != "plyo" {
            let warning = EditorRules.setsWarning(e.sets) ?? EditorRules.repsWarning(min: e.repMin, max: e.repMax)
            out.append(Effect(topic: .effort, title: warning ?? "\(purpose(e)), \(strain(e.targetRIR)) fáradással", attention: warning != nil))
        }
        if let kg = weight(c) { out.append(Effect(topic: .weight, title: "Nagyjából \(kgText(kg)) kell hozzá", attention: false)) }
        if c.sportLoads {
            out.append(Effect(topic: .neighbour, title: "Aznap a sport is megdolgoztatja", attention: false))
        } else if let n = c.heavyNeighbour {
            out.append(Effect(topic: .neighbour, title: "\(sentence(AdvisorContext.on(n))) is sokat kap, kevés a pihenő", attention: true))
        }
        if !c.helpers.isEmpty { out.append(Effect(topic: .helpers, title: "Közben dolgozik: \(c.helpers.joined(separator: ", "))", attention: false)) }
        return out
    }

    static func purpose(_ e: DraftExercise) -> String {
        switch (e.repMin + e.repMax) / 2 {
        case ...5: "Főleg erőt épít"
        case 6...7: "Erőt és izmot is épít"
        case 8...22: "Izmot épít"
        default: "Inkább állóképességet ad"
        }
    }

    static func strain(_ reserve: Int) -> String {
        switch reserve {
        case 0: "nagy"
        case 1: "közepes"
        case 2: "mérsékelt"
        default: "kevés"
        }
    }

    /// The working weight for the middle of the range with the reserve left, from the last top set (Epley, the server's
    /// formula and its 12-rep cap). nil without a usable set, or so far from it that the number would mislead.
    public static func weight(_ c: AdvisorContext) -> Double? {
        guard let last = c.last, let kg = last.weightKg, kg > 0, (1...12).contains(last.reps) else { return nil }
        let effort = Double(c.exercise.repMin + c.exercise.repMax) / 2 + Double(c.exercise.targetRIR)
        guard effort <= 20 else { return nil }
        let raw = kg * Double(30 + last.reps) / (30 + effort)
        let step = raw < 20 ? 1.0 : 2.5
        return max(step, (raw / step).rounded() * step)
    }

    private static func sentence(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    static func kgText(_ kg: Double) -> String {
        (kg.rounded() == kg ? String(Int(kg)) : String(format: "%.1f", kg).replacingOccurrences(of: ".", with: ",")) + " kg"
    }
}
