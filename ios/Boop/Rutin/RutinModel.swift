import SwiftUI
import BoopCore
import BoopDesign

/// The wizard's live state (mezo-r36n9.317): the saved draft, his body profile and the server's preview of the draft.
/// Every number a step shows comes from the server preview once it has answered; until then (and offline) the same
/// rules run locally as a placeholder and `numbersLive` is false, so a step can say it is still counting.
@MainActor @Observable final class RTModel {
    enum Net: Equatable { case idle, loading, live, offline, failed }

    var draft: RutinDraft { didSet { if draft != oldValue { store?.save(draft); changed() } } }
    private(set) var weightKg: Double?
    private(set) var preview: EvadPreview?
    private(set) var net: Net = .idle
    /// The sleep need Boop derives from the training load (the preview's value while he has not set his own).
    private(set) var recommendedSleep: Int?

    // Food (steps 13–18): what the server knows now; the draft holds what he changes.
    var sensitivity: SensitivityProfile?
    var goals: [KajaGoal] = []
    var recipes: [Recipe] = []
    var foodNet: Net = .idle
    @ObservationIgnored let food: FoodClient?
    @ObservationIgnored let evad: EvadClient?
    // Boop fills the missing recipes (mezo-r36n9.339): drafts he keeps or drops; one fill per wizard visit.
    var fillDrafts: [RTFillDraft] = []
    var fillState: RTFillState = .idle
    /// One recipe-workshop turn; the food client's by default, a stub in tests.
    @ObservationIgnored var writeRecipe: @Sendable (String) async throws -> WorkshopDraft

    @ObservationIgnored let client: RutinClient?
    /// The app's own body-data store: the profile he sees here is the one Testadatok edits.
    let body: TestadatokStore?
    @ObservationIgnored let weights: SulyClient?
    @ObservationIgnored let store: RutinDraftStore?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored let clock: () -> Date

    init(draft: RutinDraft = RutinDraft(), client: RutinClient?, body: TestadatokStore?, weights: SulyClient?,
         store: RutinDraftStore?, food: FoodClient? = nil, evad: EvadClient? = nil, clock: @escaping () -> Date = { Date() }) {
        self.draft = draft; self.client = client; self.body = body; self.weights = weights; self.store = store
        self.food = food; self.evad = evad
        self.clock = clock
        writeRecipe = { message in
            guard let food else { throw FoodFetchError.unauthorized }
            return try await food.workshop(message: message, history: [], draft: nil).draft
        }
    }

    var numbersLive: Bool { net == .live && preview != nil }
    var profile: TDProfile? { body?.profile }
    /// Sex, birth date and height are all there: the server can count.
    var profileComplete: Bool { profile?.sex != nil && profile?.birthDate != nil && profile?.heightCm != nil }

    // MARK: Loading

    func load() async {
        if body?.profile == nil { await body?.load() }
        if let p = body?.profile {
            if draft.steps == nil, let s = p.stepsPerDay { draft.steps = s }
            if let level = p.activityLevel, let i = Self.levels.firstIndex(of: level), draft.step == 0 { draft.activity = i }
        }
        if let t = try? await weights?.trend() { weightKg = t.latestTrendKg }
        await refresh()
        await loadFood()
    }

    private func changed() {
        task?.cancel()
        task = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            await self?.refresh()
        }
    }

    /// Asks the server what the draft means. Never throws: the steps keep their placeholder numbers and say why.
    func refresh() async {
        guard let client else { return }
        net = preview == nil ? .loading : net
        do {
            let p = try await client.preview(draft.serverDraft(today: clock()), seasonId: draft.seasonId)
            preview = p; net = .live
            if draft.sleepMinutes == nil { recommendedSleep = p.after.sleepNeedMin }
        } catch {
            net = error == .offline ? .offline : .failed
        }
    }

    /// Saves the body profile's activity level and steps (the server needs them to count). Ruling R3.
    func saveLifestyle() async {
        guard let body, profile != nil else { return }
        try? await body.saveProfile(TDProfileEdit(activityLevel: Self.levels[activity], stepsPerDay: Int(steps)))
        await refresh()
    }

    /// Approves the Rutin: one server call writes the season and the food settings. On success the saved draft is
    /// gone and the supplements and the first menu follow (best effort); on failure everything stays.
    func approve() async throws(PlanFetchError) -> EvadSeason {
        guard let client else { throw .offline }
        let body = draft.approveBody(fingerprint: preview?.fingerprint, sensitivity: sensitivityToWrite, overrides: overridesToWrite,
                                     today: clock())
        let season = try await client.approveFresh(body)
        let done = draft
        store?.clear()
        await afterApprove(done)
        return season
    }

    // MARK: The spike's facade — the same names the steps read and write

    static let levels = ["DESK", "MIXED", "PHYSICAL"]
    static let minuteSet = [45, 60, 75, 90]
    static let styles = ["balanced", "volume", "heavy"]
    static let intensities = ["easy", "moderate", "hard", "unknown"]
    static let lengths = [60, 90, 120]
    static let modes = ["even", "by_day", "strong_cycle"]

    var goal: Int {
        get { RutinGoal.allCases.firstIndex(of: draft.goal) ?? 0 }
        set { if RutinGoal.allCases[newValue] != draft.goal { draft.targetWeightKg = nil }; draft.goal = RutinGoal.allCases[newValue]; draft.paceIndex = min(draft.paceIndex, max(draft.goal.paces.count - 1, 0)) }
    }
    /// A pace he picks here replaces a target weight that came with the draft (it would win on the server).
    var pace: Int { get { draft.paceIndex } set { if newValue != draft.paceIndex { draft.targetWeightKg = nil }; draft.paceIndex = newValue } }
    var weeks: Double { get { Double(draft.weeks) } set { draft.weeks = min(max(Int(newValue.rounded()), 4), 8) } }
    var activity: Int { get { draft.activity } set { draft.activity = newValue } }
    var steps: Double {
        get { Double(draft.steps ?? [5000, 8000, 12000][draft.activity]) }
        set { draft.steps = Int(newValue) }
    }
    var gym: Int { get { draft.gym } set { draft.gym = newValue } }
    var minutes: Int {
        get { Self.minuteSet.firstIndex(of: draft.sessionMinutes) ?? 1 }
        set { draft.sessionMinutes = Self.minuteSet[newValue] }
    }
    var style: Int { get { Self.styles.firstIndex(of: draft.style) ?? 0 } set { draft.style = Self.styles[newValue] } }
    var sportOn: Bool { get { draft.sportOn } set { draft.sportOn = newValue } }
    var sportSessions: Int { get { draft.sportSessions } set { draft.sportSessions = newValue } }
    var sportLevel: Int {
        get { Self.intensities.firstIndex(of: draft.sportIntensity) ?? 1 }
        set { draft.sportIntensity = Self.intensities[newValue] }
    }
    var sportLength: Int {
        get { Self.lengths.firstIndex(of: draft.sportMinutes) ?? 1 }
        set { draft.sportMinutes = Self.lengths[newValue] }
    }
    var gymDays: [Int: Int] { get { draft.gymDays } set { draft.gymDays = newValue } }
    var sportDays: Set<Int> { get { Set(draft.sportDays) } set { draft.sportDays = newValue.sorted() } }
    /// The hour the sport starts.
    var sportStart: Int { get { draft.sportStart / 60 } set { draft.sportStart = newValue * 60 } }
    var meals: Int {
        get { draft.meals }
        set { draft.meals = newValue; draft.mealsTouched = true; draft.mealTimes = bestMeals(newValue) }
    }
    var cycle: Int { get { Self.modes.firstIndex(of: draft.nutritionMode) ?? 1 } set { draft.nutritionMode = Self.modes[newValue] } }
    var blockBuilt: Bool { draft.blockFresh }
    var wake: Int { get { draft.wake } set { draft.wake = newValue; draft.bed = bed } }
    var sleepSet: Int? { get { draft.sleepMinutes } set { draft.sleepMinutes = newValue; draft.bed = bed } }
    var anchor: Int { get { draft.anchor == "BED" ? 1 : 0 } set { draft.anchor = newValue == 1 ? "BED" : "WAKE" } }

    func suggestWeek() {
        let picks: [[Int]] = [[0, 3], [0, 2, 4], [0, 2, 4, 5], [0, 1, 3, 4, 5], [0, 1, 2, 3, 4, 5]]
        draft.gymDays = Dictionary(uniqueKeysWithValues: picks[min(max(gym, 2), 6) - 2].map { ($0, 1) })
        draft.sportDays = sportOn ? Array([1, 3, 6, 5, 2].prefix(sportSessions)).sorted() : []
    }

    // MARK: Numbers

    var weight: Double { weightKg ?? 80 }
    var paceSet: [Double] { draft.goal.paces.isEmpty ? [0, 0, 0] : draft.goal.paces }
    var weekKg: Double { draft.goal == .maintain ? 0 : (draft.goal == .cut ? -1 : 1) * weight * paceSet[min(pace, 2)] / 100 }
    /// The everyday-movement factor: the job sets the band, the steps refine it — the server's rule, mirrored.
    var neat: Double {
        let level = [1.2, 1.35, 1.5][activity], s = steps
        let bySteps = s <= 4000 ? 1.2 : s >= 12000 ? 1.5 : s <= 8000 ? 1.2 + 0.15 * (s - 4000) / 4000 : 1.35 + 0.15 * (s - 8000) / 4000
        return min(max(bySteps, activity == 2 ? 1.35 : 1.2), activity == 0 ? 1.35 : 1.5)
    }
    var bmr: Double { profile?.tdeeBootstrap?.bmr ?? (10 * weight + 6.25 * (profile?.heightCm ?? 175) - 5 * 35 + 5) }
    var formula: String { profile?.tdeeBootstrap?.formula == "KATCH" ? "Katch–McArdle" : "Mifflin–St Jeor" }
    var move: Double { bmr * (neat - 1) }
    var balance: Double { weekKg * 7700 / 7 }
    var days: [EvadDayNumbers]? { preview?.after.days.flatMap { $0.count == 7 ? $0 : nil } }
    /// A rest day's food: the server's number, else base burn + everyday movement + the goal's balance.
    var base: Double {
        if let d = days, let rest = d.first(where: { $0.movementKcal == 0 }) , cycle != 0 { return Double(rest.kcal) }
        if let r = preview?.after.restDayKcal { return Double(r) }
        return bmr + move + balance
    }
    var gymKcal: Double {
        if let d = days, let i = (0..<7).first(where: { gymDays[$0] != nil && !sportDays.contains($0) }) { return Double(d[i].movementKcal) }
        return [240, 320, 400, 470][minutes]
    }
    var sportKcal: Double {
        if let d = days, let i = (0..<7).first(where: { gymDays[$0] == nil && sportDays.contains($0) }) { return Double(d[i].movementKcal) }
        return [140.0, 200, 260, 200][sportLevel] * [1, 1.5, 2][sportLength]
    }
    var volley: Int { sportOn ? sportSessions : 0 }
    var trainDay: Double { preview.map { Double($0.after.trainDayKcal) } ?? base + gymKcal }
    var sportDay: Double { base + sportKcal }
    func burn(_ day: Int) -> Double { base + (gymDays[day] != nil ? gymKcal : 0) + (sportDays.contains(day) ? sportKcal : 0) }
    /// What he eats that day, in the chosen nutrition mode.
    func dayKcal(_ day: Int) -> Double {
        if let d = days { return Double(d[day].kcal) }
        return cycle == 0 ? (0..<7).map(burn).reduce(0, +) / 7 : burn(day)
    }
    /// Protein · carbs · fat in grams for the day.
    func dayMacros(_ day: Int) -> (Double, Double, Double) {
        if let d = days { return (Double(d[day].proteinG), Double(d[day].carbsG), Double(d[day].fatG)) }
        let kcal = dayKcal(day), rest = dayKind(day) == "Pihenő"
        let m = localGrams(macroStyle, kcal: kcal)
        guard cycle == 2 && rest && macroStyle != "keto" else { return (m.p, m.c, m.f) }
        let shift = m.c * 0.3                                      // strong cycle: a rest day moves carbs into fat
        return (m.p, m.c - shift, m.f + shift * 4 / 9)
    }

    // MARK: Diet style (mezo-r36n9.339)

    /// The style the step shows: his pick, else the recommendation.
    var macroStyle: String {
        get { draft.macroStyle ?? recommendedStyle }
        set {
            draft.macroStyle = newValue; draft.macroTouched = true
            if newValue == "custom" {
                draft.proteinGkgX10 = draft.proteinGkgX10 ?? styleProtein("balanced")
                draft.fatPctX10 = draft.fatPctX10 ?? 300
            } else {
                draft.proteinGkgX10 = styleProtein(newValue)
            }
        }
    }
    var recommendedStyle: String {
        preview?.after.macro?.recommended ?? MacroMath.recommend(goal: draft.goal.rawValue, gymDays: gym,
            intenseSportDays: intenseSport ? volley : 0, sportDays: volley)
    }
    var intenseSport: Bool { sportOn && (draft.sportIntensity == "hard" || draft.sportKind == "match") }
    /// Egyéni: protein g/kg (1.6…2.6) and fat share (the floor's share … 45 %).
    var customProtein: Double {
        get { Double(draft.proteinGkgX10 ?? styleProtein("balanced")) / 10 }
        set { draft.proteinGkgX10 = Int((min(max(newValue, 1.6), 2.6) * 10).rounded()); draft.macroTouched = true }
    }
    var customFat: Double {
        get { Double(draft.fatPctX10 ?? 300) / 1000 }
        set { draft.fatPctX10 = Int((min(max(newValue, customFatFloor), 0.45) * 1000).rounded()); draft.macroTouched = true }
    }
    /// The slider's low end: 20 %, or the fat floor's share of his average day when that is higher.
    var customFatFloor: Double { min(max(0.20, 0.6 * weight * 9 / max(avgKcal, 1)), 0.45) }
    var avgKcal: Double { (0..<7).map { dayKcal($0) }.reduce(0, +) / 7 }
    func styleProtein(_ style: String) -> Int {
        MacroMath.proteinGkgX10(goal: draft.goal.rawValue, gymDays: draft.styleGymDays, sportDays: draft.styleSportDays, style: style)
    }
    func localGrams(_ style: String, kcal: Double) -> (p: Double, c: Double, f: Double, tight: Bool) {
        MacroMath.split(style: style, kcal: kcal, weightKg: weight,
                        proteinGkgX10: style == "custom" ? (draft.proteinGkgX10 ?? styleProtein("balanced")) : styleProtein(style),
                        fatPctX10: style == "custom" ? (draft.fatPctX10 ?? 300) : nil)
    }
    /// A style's grams for his average day: the server's once it answered (custom always local — the controls move it).
    func styleGrams(_ style: String) -> (p: Double, c: Double, f: Double, tight: Bool) {
        let local = localGrams(style, kcal: avgKcal)
        guard style != "custom", numbersLive, let s = preview?.after.macro?.styles.first(where: { $0.style == style }) else { return local }
        return (Double(s.proteinG), Double(s.carbsG), Double(s.fatG), local.tight)
    }
    /// Leaving the step with nothing picked keeps the recommendation (a new Rutin writes it; a modify stays untouched).
    func commitStyle() {
        guard draft.macroStyle == nil else { return }
        draft.macroStyle = recommendedStyle; draft.proteinGkgX10 = styleProtein(recommendedStyle)
    }
    func dayKind(_ day: Int) -> String {
        switch (gymDays[day] != nil, sportDays.contains(day)) {
        case (true, true): "Dupla"; case (true, false): "Edzés"; case (false, true): "Sport"; default: "Pihenő"
        }
    }
    var protein: Double { days.map { Double($0[0].proteinG) } ?? localGrams(macroStyle, kcal: avgKcal).p }
    var sleepMin: Int { recommendedSleep ?? min(450 + 6 * (gym + volley), 510) }
    var sleep: Int { sleepSet ?? sleepMin }
    var bed: Int { wake - sleep - 15 }
    var sleepText: String { "\(sleep / 60) ó \(String(format: "%02d", sleep % 60))" }
    var bedtime: String { rtTime(bed) }
    var sportEnd: Int { draft.sportStart + draft.sportMinutes }
    var sportName: String { draft.sport == "volleyball" ? "Röplabda" : "Sport" }

    var warnings: [WeekWarning] {
        WeekWarnings.check(gymDays: gymDays, gymWanted: gym, sportDays: sportOn ? draft.sportDays : [],
                           sportWanted: sportOn ? sportSessions : 0, sportEndMinute: sportEnd,
                           sportHard: draft.sportIntensity != "easy", bedMinute: ((bed % 1440) + 1440) % 1440, sportName: sportName)
    }

    // MARK: Meals

    /// A typical gym day's session, for the meal verdict: the most used gym slot.
    var session: [(Int, Int)] {
        let used = Dictionary(grouping: gymDays.values, by: { $0 }).mapValues(\.count)
        guard let slot = used.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) })?.key else { return [] }
        let start = RutinDraft.slotMinute(slot)
        return [(start, start + draft.sessionMinutes)]
    }
    func bestMeals(_ count: Int) -> [Int] {
        MealVerdict.best(count: count, wake: wake, bed: ((bed % 1440) + 1440) % 1440, sessions: session)
    }
    var mealTimes: [Int] { draft.mealTimes.count == draft.meals ? draft.mealTimes : bestMeals(draft.meals) }
    var verdict: MealVerdict {
        MealVerdict.rate(meals: mealTimes, wake: wake, bed: ((bed % 1440) + 1440) % 1440, sessions: session)
    }
}
