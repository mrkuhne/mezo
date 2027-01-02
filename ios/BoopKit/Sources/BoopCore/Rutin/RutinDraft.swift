import Foundation

/// The four goals of a Rutin (owner decision R5) and their paces in % body weight a week.
public enum RutinGoal: String, Codable, CaseIterable, Sendable {
    case cut, maintain, leanBulk = "lean_bulk", bulk

    public var title: String {
        switch self { case .cut: "Fogyás"; case .maintain: "Tartás"; case .leanBulk: "Lean bulk"; case .bulk: "Izomépítés" }
    }
    /// The goal engine's trajectory.
    public var trajectory: String {
        switch self { case .cut: "cut"; case .maintain: "maintain"; case .leanBulk, .bulk: "bulk" }
    }
    public var paces: [Double] {
        switch self { case .cut: [0.25, 0.5, 0.75]; case .maintain: []; case .leanBulk: [0.1, 0.15, 0.25]; case .bulk: [0.25, 0.4, 0.5] }
    }
}

/// One supplement line of the wizard: on/off and, where it is dosed in grams, the day's amount.
public struct RutinSupplement: Codable, Equatable, Hashable, Sendable {
    public var key: String
    public var on: Bool
    public var gramsPerDay: Double?
    /// Free dose text for the ones not dosed in grams ("2000 NE", "1 kapszula").
    public var dose: String?
    public init(key: String, on: Bool, gramsPerDay: Double? = nil, dose: String? = nil) {
        self.key = key; self.on = on; self.gramsPerDay = gramsPerDay; self.dose = dose
    }
}

/// Everything the wizard collects, saved after every step so he can leave and come back (owner decision R6).
/// Nothing here is on the server until „Jóváhagyom", except the body profile and the supplement stack (ruling R3).
public struct RutinDraft: Codable, Equatable, Sendable {
    /// 2 = the diet-style step was inserted before „Így oszlik el a heted" (mezo-r36n9.339); a version-1 draft migrates.
    /// 3 = „Láncaid" was inserted after the sleep step (mezo-r36n9.380); version-1 and -2 drafts migrate.
    /// 4 = every sport slot with its own day, hour, length, kind and place (mezo-r36n9.640); older ones migrate.
    public static let currentVersion = 4
    public var version = RutinDraft.currentVersion
    /// Index into `RutinStep.flow` — where he left off.
    public var step = 0
    /// Modify mode: the running Rutin this draft changes; nil = a new one.
    public var seasonId: String?

    // Cél
    public var goal: RutinGoal = .leanBulk
    public var paceIndex = 1
    public var weeks = 8
    public var targetWeightKg: Double?
    public var startToday = false
    /// A running Rutin's first day („yyyy-MM-dd") when modifying it: the start never moves.
    public var fixedStart: String?
    // Életmód
    /// 0 ülő · 1 vegyes · 2 fizikai.
    public var activity = 1
    public var steps: Int?
    // Edzés és sport
    public var gym = 4
    public var sessionMinutes = 60
    /// `balanced` · `volume` · `heavy`.
    public var style = "balanced"
    public var sportOn = false
    /// His sports, slot by slot; read and written through `sportSlots`. Optional so an older saved draft decodes.
    var sportWeek: [EvadSportSlot]?
    /// `easy` · `moderate` · `hard` · `unknown`.
    public var sportIntensity = "moderate"
    /// `training` · `match`: for the slots that do not name theirs.
    public var sportKind = "training"
    // A hét
    /// weekday (0 = hétfő) → 0 reggel · 1 délután · 2 este.
    public var gymDays: [Int: Int] = [:]
    // Mezociklus
    public var blockTemplateId: String?
    public var blockName: String?
    /// What the template was made for (gym days · minutes · weeks); a later change of any of them makes it stale.
    public var blockKey: String?
    /// The programme's weeks are an A and a B one in turn (mezo-r36n9.593): the builder's switch, or the running block's.
    public var blockAlternates: Bool?
    /// The length the programme was picked with, before the alternating weeks changed it.
    public var blockWeeks: Int?
    // Étel
    public var meals = 4
    /// He changed meals per day in this wizard run: a modify sends it only then (final review I1).
    public var mealsTouched = false
    public var mealTimes: [Int] = []
    /// `even` · `by_day` · `strong_cycle`.
    public var nutritionMode = "by_day"
    /// The diet style (mezo-r36n9.339): `balanced` · `high_protein` · `high_carb` · `low_carb` · `keto` · `custom`
    /// (· `low_fat` read back from an older setting); nil = the recommendation. Optional so a version-1 draft decodes.
    public var macroStyle: String?
    /// The „Láncaid" step's answer; nil = he has not been there (the proposal as it stands).
    public var lancaid: LancaidChoice?
    /// Protein g/kg ×10 the style writes.
    public var proteinGkgX10: Int?
    /// custom only: fat share of kcal ×10.
    public var fatPctX10: Int?
    /// He changed the style in this wizard run: a modify sends it only then.
    public var macroTouched: Bool?
    /// His own value per Kaja goal key; a key that is absent keeps the reference value.
    public var goalOverrides: [String: Double] = [:]
    /// The sensitivity keys ticked on the „Célok és korlátok" step; nil = he has not touched them (nothing is written).
    public var excluded: [String]?
    public var supplements: [RutinSupplement] = []
    public var allowedRecipeIds: [String] = []
    public var pantryIds: [String] = []
    // Alvás
    public var wake = 6 * 60 + 30
    /// His own sleep length; nil = the need Boop derives from the training load.
    public var sleepMinutes: Int?
    /// `WAKE` · `BED`.
    public var anchor = "WAKE"
    public var bed = 22 * 60 + 30

    public init() {}

    /// The inputs a block template depends on, as one comparable string.
    public var blockInputs: String { "\(gymDays.keys.sorted().map(String.init).joined(separator: ","))|\(sessionMinutes)|\(weeks)" }
    /// The saved template still matches the days, minutes and weeks he chose. When modifying a running Rutin without
    /// picking a new programme, the running block is kept and counts as fresh.
    public var blockFresh: Bool {
        if seasonId != nil && blockTemplateId == nil { return true }
        return blockTemplateId != nil && blockKey == blockInputs
    }

    public var alternates: Bool { blockAlternates == true && (blockTemplateId != nil || seasonId != nil) }
    /// The length the programmes are offered for: with another one the same pick would be a new block, without his B week.
    public var programmeWeeks: Int { alternates ? blockWeeks ?? min(weeks, 8) : weeks }

    /// The goal step's minus and plus: two alternating weeks grow by a round (5 · 7 · 9), one kind of week by one (4–8).
    public mutating func stepWeeks(_ by: Int) {
        let n = weeks + (alternates ? 2 * by : by)
        guard (alternates ? 5...9 : 4...8).contains(n) else { return }
        if alternates { setWeeks(n, alternates: true) } else { weeks = n }
    }

    /// The builder's switch or length on the programme he has: it stays his programme.
    public mutating func setWeeks(_ n: Int, alternates on: Bool) {
        let fresh = blockKey == blockInputs
        if on, !alternates { blockWeeks = weeks }
        if !on { blockWeeks = nil }
        weeks = n
        blockAlternates = on
        if fresh { blockKey = blockInputs }
    }

    /// The programme he picked. Another one has one kind of week and the length from before the switch.
    public mutating func pick(templateId: String, name: String?) {
        if templateId != blockTemplateId, alternates { weeks = programmeWeeks; blockAlternates = nil; blockWeeks = nil }
        blockTemplateId = templateId; blockName = name; blockKey = blockInputs
    }

    static func minutes(_ clock: String?) -> Int? {
        guard let parts = clock?.split(separator: ":"), parts.count >= 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
        return h * 60 + m
    }

    /// The running Rutin back in the wizard („Módosítás"): opens on the summary, the running block is kept unless he
    /// picks a new programme.
    public init(modifying d: EvadDraft, seasonId: String, alternates: Bool = false) {
        self.init()
        self.seasonId = seasonId
        if alternates { blockAlternates = true }
        self.lancaid = .skip                                     // a change of Rutin leaves his chains alone
        fixedStart = d.startDate
        step = RutinStep.resume(index: .max)
        let r = d.rutin
        goal = r?.goalKind.flatMap(RutinGoal.init(rawValue:)) ?? (d.trajectory == "cut" ? .cut : d.trajectory == "bulk" ? .leanBulk : .maintain)
        if let rate = d.ratePctPerWeek, let i = goal.paces.enumerated().min(by: { abs($0.element - rate) < abs($1.element - rate) })?.offset {
            paceIndex = i
        }
        targetWeightKg = d.targetWeightKg
        weeks = d.weeks
        let times = Dictionary((r?.gymTimes ?? []).map { ($0.dayOfWeek, $0.time) }, uniquingKeysWith: { a, _ in a })
        gymDays = Dictionary(uniqueKeysWithValues: d.gymDays.map { day in
            let m = Self.minutes(times[day] ?? d.gymTime) ?? Self.slotMinute(1)
            let slot = (0...2).min { abs(Self.slotMinute($0) - m) < abs(Self.slotMinute($1) - m) } ?? 1
            return (day, slot)
        })
        gym = max(d.gymDays.count, 1)
        if let m = r?.sessionMinutes { sessionMinutes = m }
        sportOn = !d.sport.isEmpty
        sportSlots = d.sport
        if let detail = r?.sportDetails.first {
            sportIntensity = detail.intensity ?? sportIntensity; sportKind = detail.kind ?? sportKind
        }
        nutritionMode = r?.nutritionMode ?? nutritionMode
        macroStyle = r?.macroStyle; proteinGkgX10 = r?.proteinGkgX10; fatPctX10 = r?.fatPctX10
        sleepMinutes = r?.sleepMinutes
        if let a = d.sleepAnchor {
            anchor = a.anchor
            if a.anchor == "BED" { bed = Self.minutes(a.time) ?? bed } else { wake = Self.minutes(a.time) ?? wake }
        }
        allowedRecipeIds = d.allowedRecipeIds
    }

    /// A Rutin talked through with Boop (mezo-r36n9.414), back in the wizard: a running one opens as a change of it, a
    /// new one as if he had filled the steps himself. Both open on the summary.
    public init(chat d: EvadDraft, seasonId: String?, startKg: Double?, today: String) {
        self.init(modifying: d, seasonId: seasonId ?? "")
        // the wizard shows a pace, the talk gave a weight: the nearest pace stands for it
        if d.ratePctPerWeek == nil, let target = d.targetWeightKg, let startKg, startKg > 0, d.weeks > 0 {
            let rate = abs(target - startKg) / startKg * 100 / Double(d.weeks)
            paceIndex = goal.paces.enumerated().min { abs($0.element - rate) < abs($1.element - rate) }?.offset ?? paceIndex
        }
        guard seasonId == nil else { return }
        self.seasonId = nil
        lancaid = nil
        fixedStart = nil
        startToday = d.startDate == today
    }

    /// A new Rutin whose programme he has not picked yet: it cannot be approved like this (the talk never picks one).
    public var needsProgramme: Bool { seasonId == nil && !gymDays.isEmpty && blockTemplateId == nil }

    /// The gym slot's clock time.
    public static func slotMinute(_ slot: Int) -> Int { [7 * 60, 17 * 60, 19 * 60 + 30][min(max(slot, 0), 2)] }

    public static func clock(_ minutes: Int) -> String {
        let m = ((minutes % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    /// The first day of the Rutin: today, or the next Monday (a Monday today means the one a week later). Two alternating
    /// weeks always start on a Monday.
    public func startDate(today: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: today)
        if let fixedStart {
            let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone
            f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
            if let d = f.date(from: fixedStart) { return d }
        }
        let weekday = (calendar.component(.weekday, from: day) + 5) % 7      // 0 = hétfő
        if startToday, !alternates || weekday == 0 { return day }
        return calendar.date(byAdding: .day, value: 7 - weekday, to: day) ?? day
    }

    /// „Ma indul": he asked for today and the block can start on it.
    public func startsToday(_ today: Date, calendar: Calendar = .current) -> Bool {
        startToday && calendar.isDate(startDate(today: today, calendar: calendar), inSameDayAs: today)
    }

    /// The season draft the server previews and approves.
    public func serverDraft(today: Date = Date(), calendar: Calendar = .current) -> EvadDraft {
        let f = DateFormatter()
        f.calendar = calendar; f.timeZone = calendar.timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let days = gymDays.keys.sorted()
        let used = Dictionary(grouping: gymDays.values, by: { $0 }).mapValues(\.count)
        let common = used.max { ($0.value, -$0.key) < ($1.value, -$1.key) }?.key
        let sports = sportOn ? sportSlots : []
        let pace = goal.paces.isEmpty ? nil : goal.paces[min(max(paceIndex, 0), goal.paces.count - 1)]
        return EvadDraft(
            title: "\(goal.title) Rutin", trajectory: goal.trajectory, targetWeightKg: targetWeightKg,
            ratePctPerWeek: targetWeightKg == nil ? pace : nil, startDate: f.string(from: startDate(today: today, calendar: calendar)),
            weeks: weeks, gymDays: days, gymTime: common.map { Self.clock(Self.slotMinute($0)) }, sport: sports,
            sleepAnchor: EvadSleepAnchor(anchor: anchor, time: Self.clock(anchor == "BED" ? bed : wake)),
            allowedRecipeIds: allowedRecipeIds,
            block: blockTemplateId.map { EvadBlockChoice(source: "template", templateId: $0) },
            rutin: EvadRutin(
                goalKind: goal.rawValue, nutritionMode: nutritionMode, sleepMinutes: sleepMinutes, sessionMinutes: sessionMinutes,
                gymTimes: days.map { EvadRutinGymTime(dayOfWeek: $0, time: Self.clock(Self.slotMinute(gymDays[$0] ?? 1))) },
                sportDetails: sports.map { EvadRutinSportDetail(dayOfWeek: $0.dayOfWeek, intensity: sportIntensity, kind: $0.kind ?? sportKind) },
                macroStyle: sendsStyle ? macroStyle : nil, proteinGkgX10: sendsStyle ? styleProteinX10 : nil,
                fatPctX10: sendsStyle && macroStyle == "custom" ? fatPctX10 : nil))
    }

    /// The protein the style writes: custom keeps his own number; a preset follows the goal and the week as they are
    /// now (he may have gone back and changed them after picking).
    var styleProteinX10: Int? {
        guard let macroStyle, macroStyle != "custom", macroStyle != "low_fat" else { return proteinGkgX10 }
        return MacroMath.proteinGkgX10(goal: goal.rawValue, gymDays: styleGymDays, sportDays: styleSportDays, style: macroStyle)
    }
    /// The week the diet style reads: the chosen days, or the counts before the days are placed.
    public var styleGymDays: Int { gymDays.isEmpty ? gym : gymDays.count }
    public var styleSportDays: Int { sportDays.count }

    /// A new Rutin sends the style he left the step with; a modify only when he changed it.
    var sendsStyle: Bool { macroStyle != nil && (seasonId == nil || macroTouched == true) }

    /// A version-1 draft (before the diet-style step) moved one page on from „Így oszlik el a heted".
    mutating func migrate(_ old: RutinSportV3? = nil) {
        if version == 1 {
            if step >= 13 { step += 1 }
            version = 2
        }
        if version == 2 {
            if step > 23 { step += 1 }                            // v2's „Alvás" was page 23
            version = 3
        }
        if version == 3 {
            if sportOn, let old, !(old.sportDays ?? []).isEmpty {
                sportSlots = (old.sportDays ?? []).map {
                    EvadSportSlot(dayOfWeek: $0, time: Self.clock(old.sportStart ?? 19 * 60), durationMin: old.sportMinutes ?? 90,
                                  sport: old.sport ?? "volleyball", kind: sportKind)
                }
            } else if sportOn, let ask = RutinStep.flow.firstIndex(of: .sport) {
                step = min(step, ask)                             // „Igen" without a day yet: the sport step asks it now
            }
            version = RutinDraft.currentVersion
        }
    }

    /// The approve body: the season draft plus the food settings written in the same transaction.
    public func approveBody(fingerprint: String?, sensitivity: RutinSensitivity? = nil, overrides: [RutinGoalOverride]? = nil,
                            today: Date = Date(), calendar: Calendar = .current) -> RutinApproveBody {
        RutinApproveBody(seasonId: seasonId, fingerprint: fingerprint, draft: serverDraft(today: today, calendar: calendar),
                         mealsPerDay: seasonId == nil || mealsTouched ? meals : nil, sensitivity: sensitivity,
                         goalOverrides: overrides ?? goalOverrides.keys.sorted().map { RutinGoalOverride(key: $0, value: goalOverrides[$0]) })
    }
}

/// How a version-3 draft held its sport: one sport, its days on one start and one length.
struct RutinSportV3: Decodable {
    var sport: String?
    var sportDays: [Int]?
    var sportStart: Int?
    var sportMinutes: Int?
}

/// The half-finished wizard on disk: one JSON file in the signed-in user's folder.
public struct RutinDraftStore: Sendable {
    let file: URL

    public init(directory: URL) { file = directory.appendingPathComponent("rutin-draft.json") }

    /// The saved draft; nil when there is none, it is unreadable, or it was written by an older shape.
    public func load() -> RutinDraft? {
        guard let data = try? Data(contentsOf: file), var d = try? JSONDecoder().decode(RutinDraft.self, from: data),
              (1...RutinDraft.currentVersion).contains(d.version) else { return nil }
        d.migrate(try? JSONDecoder().decode(RutinSportV3.self, from: data))
        return d
    }

    public func save(_ draft: RutinDraft) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(draft).write(to: file, options: .atomic)
    }

    public func clear() { try? FileManager.default.removeItem(at: file) }
}

/// What he said on the Rutin's „Láncaid" step.
public enum LancaidChoice: Codable, Equatable, Hashable, Sendable {
    /// The proposal as shown.
    case accept
    /// The proposal with some new habits dropped.
    case edited(morning: [SzProposedHabit], evening: [SzProposedHabit])
    /// No chains from the Rutin this time.
    case skip
}
