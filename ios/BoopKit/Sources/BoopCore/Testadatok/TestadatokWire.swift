import Foundation

// The Testadatok és célok page's wire types (Boop, `mezo-r36n9.288.29`). Hand-written and lenient like the Évad / Súly
// wires: a missing field is nil or zero, an unknown field is ignored — the server may grow and the phone must not fail.
// Shapes are the contract's own: `biometrics-profile.yml`, `goal.yml` (expenditure), `meal.yml` (`FuelDayEnergy`),
// `sleep-goal.yml`.

// MARK: - Body data

/// The biometric profile (`BiometricProfileResponse` / `BiometricProfileUpsertRequest`). All-nil = he has none yet.
public struct TDProfile: Codable, Equatable, Sendable {
    /// `M` · `F`.
    public var sex: String?
    public var heightCm: Double?
    /// `YYYY-MM-DD`.
    public var birthDate: String?
    public var bodyFatPct: Double?
    /// `DESK` · `MIXED` · `PHYSICAL`.
    public var activityLevel: String?
    /// Typical steps a day (Rutin, `mezo-r36n9.317`): refines the everyday-movement factor inside the activity band.
    public var stepsPerDay: Int?
    /// The server's formula snapshot (read-only, never sent): base burn and the everyday-movement factor.
    public var tdeeBootstrap: TDBootstrap?

    public init(sex: String? = nil, heightCm: Double? = nil, birthDate: String? = nil, bodyFatPct: Double? = nil,
                activityLevel: String? = nil, stepsPerDay: Int? = nil) {
        self.sex = sex; self.heightCm = heightCm; self.birthDate = birthDate
        self.bodyFatPct = bodyFatPct; self.activityLevel = activityLevel; self.stepsPerDay = stepsPerDay
    }

    private enum CodingKeys: String, CodingKey { case sex, heightCm, birthDate, bodyFatPct, activityLevel, stepsPerDay, tdeeBootstrap }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(sex, forKey: .sex)
        try c.encodeIfPresent(heightCm, forKey: .heightCm)
        try c.encodeIfPresent(birthDate, forKey: .birthDate)
        try c.encodeIfPresent(bodyFatPct, forKey: .bodyFatPct)
        try c.encodeIfPresent(activityLevel, forKey: .activityLevel)
        try c.encodeIfPresent(stepsPerDay, forKey: .stepsPerDay)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sex = try? c.decodeIfPresent(String.self, forKey: .sex)
        heightCm = try? c.decodeIfPresent(Double.self, forKey: .heightCm)
        birthDate = try? c.decodeIfPresent(String.self, forKey: .birthDate)
        bodyFatPct = try? c.decodeIfPresent(Double.self, forKey: .bodyFatPct)
        activityLevel = try? c.decodeIfPresent(String.self, forKey: .activityLevel)
        stepsPerDay = try? c.decodeIfPresent(Int.self, forKey: .stepsPerDay)
        tdeeBootstrap = try? c.decodeIfPresent(TDBootstrap.self, forKey: .tdeeBootstrap)
    }

    /// This profile with an edit laid over it. The PUT is a full replace, so what the edit does not touch must travel
    /// along unchanged — never wiped.
    public func merged(_ edit: TDProfileEdit) -> TDProfile {
        var m = self
        if let v = edit.sex { m.sex = v }
        if let v = edit.heightCm { m.heightCm = v }
        if let v = edit.birthDate { m.birthDate = v }
        if edit.clearBodyFat { m.bodyFatPct = nil } else if let v = edit.bodyFatPct { m.bodyFatPct = v }
        if let v = edit.activityLevel { m.activityLevel = v }
        if let v = edit.stepsPerDay { m.stepsPerDay = v }
        return m
    }
}

/// What one editor sheet changes: only the fields set here.
public struct TDProfileEdit: Equatable, Sendable {
    public var sex: String?
    public var heightCm: Double?
    public var birthDate: String?
    public var bodyFatPct: Double?
    /// Removes the body-fat value (it is optional).
    public var clearBodyFat: Bool
    public var activityLevel: String?
    public var stepsPerDay: Int?

    public init(sex: String? = nil, heightCm: Double? = nil, birthDate: String? = nil, bodyFatPct: Double? = nil,
                clearBodyFat: Bool = false, activityLevel: String? = nil, stepsPerDay: Int? = nil) {
        self.sex = sex; self.heightCm = heightCm; self.birthDate = birthDate
        self.bodyFatPct = bodyFatPct; self.clearBodyFat = clearBodyFat; self.activityLevel = activityLevel
        self.stepsPerDay = stepsPerDay
    }
}

/// `TdeeBootstrap` — the parts the Rutin's energy step shows: base burn, the everyday-movement factor, the formula.
public struct TDBootstrap: Codable, Equatable, Sendable {
    public var bmr: Double
    public var neat: Double
    /// `KATCH` (body fat known) · `MSJ`.
    public var formula: String?

    public init(bmr: Double, neat: Double, formula: String? = nil) { self.bmr = bmr; self.neat = neat; self.formula = formula }
}

// MARK: - Today's kcal equation

/// `FuelDayEnergy`: base + movement + balance = target. Read from the server, never recomputed on the phone.
public struct TDDayEnergy: Codable, Equatable, Sendable {
    public var baseKcal: Int
    public var plannedMovementKcal: Int
    public var extraMovementKcal: Int
    public var balanceKcal: Int
    public var targetKcal: Int
    public var pendingMovementKcal: Int?
    /// `formula` · `learned`.
    public var baseSource: String?
    public var formulaBaseKcal: Int?
    public var baseSdKcal: Int?
    /// `low` · `medium` · `high`.
    public var baseConfidence: String?

    public init(baseKcal: Int, plannedMovementKcal: Int = 0, extraMovementKcal: Int = 0, balanceKcal: Int = 0,
                targetKcal: Int, pendingMovementKcal: Int? = nil, baseSource: String? = nil, formulaBaseKcal: Int? = nil,
                baseSdKcal: Int? = nil, baseConfidence: String? = nil) {
        self.baseKcal = baseKcal; self.plannedMovementKcal = plannedMovementKcal
        self.extraMovementKcal = extraMovementKcal; self.balanceKcal = balanceKcal; self.targetKcal = targetKcal
        self.pendingMovementKcal = pendingMovementKcal; self.baseSource = baseSource
        self.formulaBaseKcal = formulaBaseKcal; self.baseSdKcal = baseSdKcal; self.baseConfidence = baseConfidence
    }

    private enum CodingKeys: String, CodingKey {
        case baseKcal, plannedMovementKcal, extraMovementKcal, balanceKcal, targetKcal, pendingMovementKcal
        case baseSource, formulaBaseKcal, baseSdKcal, baseConfidence
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        baseKcal = (try? c.decodeIfPresent(Int.self, forKey: .baseKcal)) ?? 0
        plannedMovementKcal = (try? c.decodeIfPresent(Int.self, forKey: .plannedMovementKcal)) ?? 0
        extraMovementKcal = (try? c.decodeIfPresent(Int.self, forKey: .extraMovementKcal)) ?? 0
        balanceKcal = (try? c.decodeIfPresent(Int.self, forKey: .balanceKcal)) ?? 0
        targetKcal = (try? c.decodeIfPresent(Int.self, forKey: .targetKcal)) ?? 0
        pendingMovementKcal = try? c.decodeIfPresent(Int.self, forKey: .pendingMovementKcal)
        baseSource = try? c.decodeIfPresent(String.self, forKey: .baseSource)
        formulaBaseKcal = try? c.decodeIfPresent(Int.self, forKey: .formulaBaseKcal)
        baseSdKcal = try? c.decodeIfPresent(Int.self, forKey: .baseSdKcal)
        baseConfidence = try? c.decodeIfPresent(String.self, forKey: .baseConfidence)
    }
}

/// Only the `energy` part of `FuelDayResponse`; the meals and the rest are not this page's business.
struct TDFuelDay: Decodable {
    let energy: TDDayEnergy?
    private enum CodingKeys: String, CodingKey { case energy }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        energy = try? c.decodeIfPresent(TDDayEnergy.self, forKey: .energy)
    }
}

// MARK: - Learned base

/// `ExpenditureWeek`: one reviewed week on the history chart.
public struct TDWeek: Codable, Equatable, Sendable, Identifiable {
    public var weekStart: String
    /// `learning` · `updated` · `stable` · `holding`.
    public var status: String
    /// `low` · `medium` · `high`.
    public var confidence: String
    public var formulaBaseKcal: Int
    public var posteriorBaseKcal: Int
    public var posteriorSdKcal: Int
    public var appliedBaseKcal: Int
    public var stepKcal: Int
    public var usableDays: Int
    public var weighInDays: Int
    public var id: String { weekStart }

    public init(weekStart: String, status: String = "stable", confidence: String = "low", formulaBaseKcal: Int = 0,
                posteriorBaseKcal: Int = 0, posteriorSdKcal: Int = 0, appliedBaseKcal: Int = 0, stepKcal: Int = 0,
                usableDays: Int = 0, weighInDays: Int = 0) {
        self.weekStart = weekStart; self.status = status; self.confidence = confidence
        self.formulaBaseKcal = formulaBaseKcal; self.posteriorBaseKcal = posteriorBaseKcal
        self.posteriorSdKcal = posteriorSdKcal; self.appliedBaseKcal = appliedBaseKcal; self.stepKcal = stepKcal
        self.usableDays = usableDays; self.weighInDays = weighInDays
    }

    private enum CodingKeys: String, CodingKey {
        case weekStart, status, confidence, formulaBaseKcal, posteriorBaseKcal, posteriorSdKcal
        case appliedBaseKcal, stepKcal, usableDays, weighInDays
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weekStart = try c.decode(String.self, forKey: .weekStart)
        status = (try? c.decodeIfPresent(String.self, forKey: .status)) ?? "stable"
        confidence = (try? c.decodeIfPresent(String.self, forKey: .confidence)) ?? "low"
        formulaBaseKcal = (try? c.decodeIfPresent(Int.self, forKey: .formulaBaseKcal)) ?? 0
        posteriorBaseKcal = (try? c.decodeIfPresent(Int.self, forKey: .posteriorBaseKcal)) ?? 0
        posteriorSdKcal = (try? c.decodeIfPresent(Int.self, forKey: .posteriorSdKcal)) ?? 0
        appliedBaseKcal = (try? c.decodeIfPresent(Int.self, forKey: .appliedBaseKcal)) ?? 0
        stepKcal = (try? c.decodeIfPresent(Int.self, forKey: .stepKcal)) ?? 0
        usableDays = (try? c.decodeIfPresent(Int.self, forKey: .usableDays)) ?? 0
        weighInDays = (try? c.decodeIfPresent(Int.self, forKey: .weighInDays)) ?? 0
    }
}

/// `ExpenditureHistoryResponse`: the last weeks, oldest first, and the learning switch.
public struct TDHistory: Codable, Equatable, Sendable {
    public var learningEnabled: Bool
    public var weeks: [TDWeek]

    public init(learningEnabled: Bool = true, weeks: [TDWeek] = []) {
        self.learningEnabled = learningEnabled; self.weeks = weeks
    }

    private enum CodingKeys: String, CodingKey { case learningEnabled, weeks }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        learningEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .learningEnabled)) ?? true
        weeks = (try? c.decodeIfPresent([TDWeek].self, forKey: .weeks)) ?? []
    }
}

/// `ExpenditureExcludedDay`: a day the learning left out.
public struct TDExcludedDay: Codable, Equatable, Sendable {
    public var date: String
    public var kcal: Int
    /// `suspicious` · `marked`.
    public var reason: String

    public init(date: String, kcal: Int = 0, reason: String = "suspicious") {
        self.date = date; self.kcal = kcal; self.reason = reason
    }

    private enum CodingKeys: String, CodingKey { case date, kcal, reason }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decode(String.self, forKey: .date)
        kcal = (try? c.decodeIfPresent(Int.self, forKey: .kcal)) ?? 0
        reason = (try? c.decodeIfPresent(String.self, forKey: .reason)) ?? "suspicious"
    }
}

/// `ExpenditureWeeklyCardResponse`: the Monday card.
public struct TDWeeklyCard: Codable, Equatable, Sendable {
    public var weekStart: String
    public var weekEnd: String
    public var status: String
    public var confidence: String
    public var appliedBaseKcal: Int
    public var posteriorSdKcal: Int
    public var stepKcal: Int
    public var usableDays: Int
    public var weighInDays: Int
    public var minUsableDays: Int
    public var minWeighInDays: Int
    public var excludedDays: [TDExcludedDay]

    public init(weekStart: String, weekEnd: String, status: String = "stable", confidence: String = "low",
                appliedBaseKcal: Int = 0, posteriorSdKcal: Int = 0, stepKcal: Int = 0, usableDays: Int = 0,
                weighInDays: Int = 0, minUsableDays: Int = 4, minWeighInDays: Int = 2, excludedDays: [TDExcludedDay] = []) {
        self.weekStart = weekStart; self.weekEnd = weekEnd; self.status = status; self.confidence = confidence
        self.appliedBaseKcal = appliedBaseKcal; self.posteriorSdKcal = posteriorSdKcal; self.stepKcal = stepKcal
        self.usableDays = usableDays; self.weighInDays = weighInDays; self.minUsableDays = minUsableDays
        self.minWeighInDays = minWeighInDays; self.excludedDays = excludedDays
    }

    private enum CodingKeys: String, CodingKey {
        case weekStart, weekEnd, status, confidence, appliedBaseKcal, posteriorSdKcal, stepKcal
        case usableDays, weighInDays, minUsableDays, minWeighInDays, excludedDays
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weekStart = try c.decode(String.self, forKey: .weekStart)
        weekEnd = (try? c.decodeIfPresent(String.self, forKey: .weekEnd)) ?? weekStart
        status = (try? c.decodeIfPresent(String.self, forKey: .status)) ?? "stable"
        confidence = (try? c.decodeIfPresent(String.self, forKey: .confidence)) ?? "low"
        appliedBaseKcal = (try? c.decodeIfPresent(Int.self, forKey: .appliedBaseKcal)) ?? 0
        posteriorSdKcal = (try? c.decodeIfPresent(Int.self, forKey: .posteriorSdKcal)) ?? 0
        stepKcal = (try? c.decodeIfPresent(Int.self, forKey: .stepKcal)) ?? 0
        usableDays = (try? c.decodeIfPresent(Int.self, forKey: .usableDays)) ?? 0
        weighInDays = (try? c.decodeIfPresent(Int.self, forKey: .weighInDays)) ?? 0
        minUsableDays = (try? c.decodeIfPresent(Int.self, forKey: .minUsableDays)) ?? 4
        minWeighInDays = (try? c.decodeIfPresent(Int.self, forKey: .minWeighInDays)) ?? 2
        excludedDays = (try? c.decodeIfPresent([TDExcludedDay].self, forKey: .excludedDays)) ?? []
    }
}

/// `ExpenditureWaterEvent`: a glycogen-water jump.
public struct TDWaterEvent: Codable, Equatable, Sendable {
    public var date: String
    public var kg: Double

    public init(date: String, kg: Double = 0) { self.date = date; self.kg = kg }

    private enum CodingKeys: String, CodingKey { case date, kg }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decode(String.self, forKey: .date)
        kg = (try? c.decodeIfPresent(Double.self, forKey: .kg)) ?? 0
    }
}

/// `ExpenditureExplanationResponse`, only what the "Miért" card shows; the chart series and the rest are ignored.
public struct TDExplanation: Codable, Equatable, Sendable {
    public var weekStart: String
    public var status: String
    public var confidence: String
    public var formulaBaseKcal: Int
    public var posteriorBaseKcal: Int
    public var posteriorSdKcal: Int
    public var appliedBaseKcal: Int
    public var stepKcal: Int
    public var startBaseKcal: Int
    public var usableDays: Int
    public var weighInDays: Int
    public var unloggedDays: Int
    public var historyWeeks: Int
    public var excludedDays: [TDExcludedDay]
    public var waterEvents: [TDWaterEvent]

    public init(weekStart: String, status: String = "stable", confidence: String = "low", formulaBaseKcal: Int = 0,
                posteriorBaseKcal: Int = 0, posteriorSdKcal: Int = 0, appliedBaseKcal: Int = 0, stepKcal: Int = 0,
                startBaseKcal: Int = 0, usableDays: Int = 0, weighInDays: Int = 0, unloggedDays: Int = 0,
                historyWeeks: Int = 0, excludedDays: [TDExcludedDay] = [], waterEvents: [TDWaterEvent] = []) {
        self.weekStart = weekStart; self.status = status; self.confidence = confidence
        self.formulaBaseKcal = formulaBaseKcal; self.posteriorBaseKcal = posteriorBaseKcal
        self.posteriorSdKcal = posteriorSdKcal; self.appliedBaseKcal = appliedBaseKcal; self.stepKcal = stepKcal
        self.startBaseKcal = startBaseKcal; self.usableDays = usableDays; self.weighInDays = weighInDays
        self.unloggedDays = unloggedDays; self.historyWeeks = historyWeeks; self.excludedDays = excludedDays
        self.waterEvents = waterEvents
    }

    private enum CodingKeys: String, CodingKey {
        case weekStart, status, confidence, formulaBaseKcal, posteriorBaseKcal, posteriorSdKcal, appliedBaseKcal
        case stepKcal, startBaseKcal, usableDays, weighInDays, unloggedDays, historyWeeks, excludedDays, waterEvents
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weekStart = try c.decode(String.self, forKey: .weekStart)
        status = (try? c.decodeIfPresent(String.self, forKey: .status)) ?? "stable"
        confidence = (try? c.decodeIfPresent(String.self, forKey: .confidence)) ?? "low"
        formulaBaseKcal = (try? c.decodeIfPresent(Int.self, forKey: .formulaBaseKcal)) ?? 0
        posteriorBaseKcal = (try? c.decodeIfPresent(Int.self, forKey: .posteriorBaseKcal)) ?? 0
        posteriorSdKcal = (try? c.decodeIfPresent(Int.self, forKey: .posteriorSdKcal)) ?? 0
        appliedBaseKcal = (try? c.decodeIfPresent(Int.self, forKey: .appliedBaseKcal)) ?? 0
        stepKcal = (try? c.decodeIfPresent(Int.self, forKey: .stepKcal)) ?? 0
        startBaseKcal = (try? c.decodeIfPresent(Int.self, forKey: .startBaseKcal)) ?? 0
        usableDays = (try? c.decodeIfPresent(Int.self, forKey: .usableDays)) ?? 0
        weighInDays = (try? c.decodeIfPresent(Int.self, forKey: .weighInDays)) ?? 0
        unloggedDays = (try? c.decodeIfPresent(Int.self, forKey: .unloggedDays)) ?? 0
        historyWeeks = (try? c.decodeIfPresent(Int.self, forKey: .historyWeeks)) ?? 0
        excludedDays = (try? c.decodeIfPresent([TDExcludedDay].self, forKey: .excludedDays)) ?? []
        waterEvents = (try? c.decodeIfPresent([TDWaterEvent].self, forKey: .waterEvents)) ?? []
    }
}

// MARK: - Days and marks

/// `IntakeDayStatus`: one day's live classification.
public struct TDIntakeDay: Codable, Equatable, Sendable {
    public var date: String
    public var kcal: Int?
    /// `usable` · `suspicious` · `marked_incomplete` · `confirmed_complete` · `unlogged`.
    public var status: String
    /// `complete` · `incomplete` · nil.
    public var mark: String?

    public init(date: String, kcal: Int? = nil, status: String = "unlogged", mark: String? = nil) {
        self.date = date; self.kcal = kcal; self.status = status; self.mark = mark
    }

    private enum CodingKeys: String, CodingKey { case date, kcal, status, mark }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decode(String.self, forKey: .date)
        kcal = try? c.decodeIfPresent(Int.self, forKey: .kcal)
        status = (try? c.decodeIfPresent(String.self, forKey: .status)) ?? "unlogged"
        mark = try? c.decodeIfPresent(String.self, forKey: .mark)
    }
}

/// `IntakeDayMarkResult`: the re-chained base, before and after.
public struct TDMarkResult: Codable, Equatable, Sendable {
    public var day: TDIntakeDay
    public var appliedBaseBeforeKcal: Int?
    public var appliedBaseAfterKcal: Int?
    public var recomputed: Bool

    public init(day: TDIntakeDay, appliedBaseBeforeKcal: Int? = nil, appliedBaseAfterKcal: Int? = nil, recomputed: Bool = false) {
        self.day = day; self.appliedBaseBeforeKcal = appliedBaseBeforeKcal
        self.appliedBaseAfterKcal = appliedBaseAfterKcal; self.recomputed = recomputed
    }

    private enum CodingKeys: String, CodingKey { case day, appliedBaseBeforeKcal, appliedBaseAfterKcal, recomputed }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        day = try c.decode(TDIntakeDay.self, forKey: .day)
        appliedBaseBeforeKcal = try? c.decodeIfPresent(Int.self, forKey: .appliedBaseBeforeKcal)
        appliedBaseAfterKcal = try? c.decodeIfPresent(Int.self, forKey: .appliedBaseAfterKcal)
        recomputed = (try? c.decodeIfPresent(Bool.self, forKey: .recomputed)) ?? false
    }
}

struct TDMarkBody: Encodable { let status: String }

// MARK: - Sleep

/// `SleepGoalResponse`: the sleep need and his anchor. `isSet == false` is the server's default ghost, not his goal.
public struct TDSleepGoal: Codable, Equatable, Sendable {
    public var targetMinutes: Int?
    /// `WAKE` · `BED`.
    public var anchor: String?
    /// `HH:mm`.
    public var anchorTime: String?
    public var isSet: Bool

    public init(targetMinutes: Int? = nil, anchor: String? = nil, anchorTime: String? = nil, isSet: Bool = false) {
        self.targetMinutes = targetMinutes; self.anchor = anchor; self.anchorTime = anchorTime; self.isSet = isSet
    }

    private enum CodingKeys: String, CodingKey { case targetMinutes, anchor, anchorTime, isSet }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        targetMinutes = try? c.decodeIfPresent(Int.self, forKey: .targetMinutes)
        anchor = try? c.decodeIfPresent(String.self, forKey: .anchor)
        anchorTime = try? c.decodeIfPresent(String.self, forKey: .anchorTime)
        isSet = (try? c.decodeIfPresent(Bool.self, forKey: .isSet)) ?? false
    }
}
