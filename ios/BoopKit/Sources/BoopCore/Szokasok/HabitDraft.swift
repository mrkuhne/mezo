import Foundation

/// What a new habit is stacked after.
public enum SzAnchor: Codable, Equatable, Sendable {
    /// A habit of the chain (`anchorHabitKey`).
    case habit(String)
    /// A moment of the day from the offered list („Miután kávét főztem").
    case moment(String)
    /// His own words.
    case own(String)
}

/// How the habit gets ticked: by him, or from data the app already has.
public enum SzDraftTick: Codable, Equatable, Sendable {
    case manual
    case derived(String)

    /// The derived habits offered in plain words (`HabitEvaluator`'s supported metrics).
    public static let derivedNames: [(metric: String, name: String)] = [
        ("weight_logged_today", "Mérlegelés"), ("training_done_today", "Edzés"),
        ("breakfast_protein", "Fehérjés reggeli"), ("sleep_wake_window", "Ébredés időben"),
        ("bedtime_next_day", "Lefekvés időben"), ("no_stim_after", "Koffein-határ"),
        ("last_meal_before", "Konyha zárva"), ("ritual_closed", "Napzárás"),
        ("intention_focus_set", "Napi szándék"), ("intention_reflected", "Esti visszanézés"),
        ("stim_intake_today", "Koffein rögzítve"),
    ]

    /// The server's LIFE categories (`SkillTaxonomy.LIFE`).
    public static let lifeSkills: Set<String> = ["mindfulness", "mindset", "cooking", "financial", "productivity",
                                                 "learning", "connection", "recovery"]

    /// The category a habit is filed under: by what it is read from, else „recovery" for the evening, „mindset" for the morning.
    func skill(evening: Bool) -> String {
        switch self {
        case .derived(let m):
            switch m {
            case "breakfast_protein", "last_meal_before": return "cooking"
            case "intention_focus_set", "intention_reflected", "ritual_closed": return "mindfulness"
            default: return "recovery"
            }
        case .manual: return evening ? "recovery" : "mindset"
        }
    }
}

/// The wizard's state (spec 2026-12-11 §4.4): saved after every step so a closed wizard resumes where he left it.
public struct HabitDraft: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version = HabitDraft.currentVersion
    public var step = 0
    public var chainKey: String
    public var anchor: SzAnchor?
    public var act = ""
    /// Four questions (time, effort, money, fit), each 0…2.
    public var effort = [0, 0, 0, 0]
    public var tick: SzDraftTick = .manual
    public var celebration = ""
    /// Editing an existing habit: its definition id (the wizard opens at „Vállalom").
    public var editingDefId: String?
    /// The habit he chose to rest when the chain is full.
    public var parkDefId: String?

    public init(chainKey: String) { self.chainKey = chainKey }

    /// A kept Szakértők experiment as a habit (spec §4.10): the evening chain when it is about the night (bed, screen,
    /// caffeine, dinner), else the morning one; after the chain's last habit; opens on „Vállalom". A missing chain is
    /// named by its daypart and made on save.
    /// The celebration a kept experiment's habit starts with (the first of the wizard's cheers).
    public static let defaultCelebration = "Ökölrázás"

    public static func kept(title: String, hints: [String], chains: [SzChainView]) -> HabitDraft {
        let text = ([title] + hints).joined(separator: " ").lowercased()
        let evening = ["lefekv", "ágy", "képernyő", "telefon", "koffein", "kávé", "vacsor", "este", "éjjel", "alvás előtt", "olvas"]
            .contains { text.contains($0) }
        let daypart = evening ? "EVENING" : "MORNING"
        let chain = chains.first { $0.daypart == daypart && $0.isActive } ?? chains.first { $0.daypart == daypart }
        var d = HabitDraft(chainKey: chain?.key ?? daypart)
        d.act = title.trimmingCharacters(in: .whitespacesAndNewlines)
        // opens on the vow, so it needs an anchor: the chain's last habit, or (empty chain) a moment the wizard offers
        d.anchor = chain?.habits.last.map { .habit($0.key) } ?? .moment(evening ? "Fogat mostam" : "Felkeltem")
        d.celebration = defaultCelebration   // the kept wizard opens at step 7, past the celebration step
        d.step = 7
        return d
    }

    /// 5 for the smallest step, 15 for the hardest.
    public var xp: Int { 5 + Int((Double(effort.reduce(0, +)) / 8 * 10).rounded()) }

    /// A new habit would exceed the five-a-chain cap.
    public func needsPark(chain: SzChainView) -> Bool {
        editingDefId == nil && chain.habits.count >= HabitChains.cap
    }

    public func createRequest(chain: SzChainView) -> SzDefCreate {
        var anchorKey: String?, anchorCopy: String?
        switch anchor {
        case .habit(let k)?: anchorKey = k
        case .moment(let s)?, .own(let s)?: anchorCopy = s.isEmpty ? nil : s
        case nil: break
        }
        let (mode, metric): (String, String?) = { if case .derived(let m) = tick { return ("DERIVED", m) } else { return ("MANUAL", nil) } }()
        return SzDefCreate(chainKey: chain.key, title: act.trimmingCharacters(in: .whitespacesAndNewlines),
                           anchorCopy: anchorCopy, mode: mode, metric: metric,
                           skillKey: tick.skill(evening: chain.hue == .evening), xp: xp, framework: "FOGG",
                           anchorHabitKey: anchorKey, celebration: celebration.isEmpty ? nil : celebration,
                           position: max(1, (chain.habits.map(\.position).max() ?? 0) + 1))   // the server counts from 1
    }

    /// The same fields as a partial update, for editing. A built-in habit has no framework, and the server refuses a
    /// celebration or a link to another habit without one: both go out together, or neither.
    public func patch() -> SzDefPatch {
        var p = SzDefPatch(title: act.trimmingCharacters(in: .whitespacesAndNewlines), xp: xp,
                           celebration: celebration)
        let framed = !celebration.isEmpty && anchor != nil
        if framed { p.framework = "FOGG" }
        switch anchor {
        case .habit(let k)?: if framed { p.anchorHabitKey = k }
        case .moment(let s)?, .own(let s)?: p.anchorCopy = s; p.anchorHabitKey = ""   // "" clears the old link
        case nil: break
        }
        if case .derived(let m) = tick { p.mode = "DERIVED"; p.metric = m } else { p.mode = "MANUAL" }
        return p
    }
}

/// The one half-done wizard, beside the user's other drafts (`szokas-draft.json`).
public struct HabitDraftStore: Sendable {
    let file: URL

    public init(directory: URL) { file = directory.appendingPathComponent("szokas-draft.json") }

    public func load() -> HabitDraft? {
        guard let data = try? Data(contentsOf: file), let d = try? JSONDecoder().decode(HabitDraft.self, from: data),
              d.version == HabitDraft.currentVersion, d.editingDefId == nil else { return nil }
        return d
    }

    /// Keeps a half-done NEW habit; an edit is never kept, so it cannot take the new one's place.
    public func save(_ draft: HabitDraft) {
        guard draft.editingDefId == nil else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(draft).write(to: file, options: .atomic)
    }

    public func clear() { try? FileManager.default.removeItem(at: file) }

    private var lancaidFile: URL { file.deletingLastPathComponent().appendingPathComponent("szokas-lancaid.json") }

    public func loadLancaid() -> LancaidPlan? {
        (try? Data(contentsOf: lancaidFile)).flatMap { try? JSONDecoder().decode(LancaidPlan.self, from: $0) }
    }

    public func saveLancaid(_ p: LancaidPlan?) {
        guard let p else { try? FileManager.default.removeItem(at: lancaidFile); return }
        try? FileManager.default.createDirectory(at: lancaidFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(p).write(to: lancaidFile, options: .atomic)
    }

    private var builtInFile: URL { file.deletingLastPathComponent().appendingPathComponent("szokas-beepult.json") }

    /// Szakértők experiments he kept and built into a chain (the card reads „beépült a láncodba”).
    public func loadBuiltIn() -> Set<String> {
        (try? Data(contentsOf: builtInFile)).flatMap { try? JSONDecoder().decode(Set<String>.self, from: $0) } ?? []
    }

    public func saveBuiltIn(_ ids: Set<String>) {
        try? FileManager.default.createDirectory(at: builtInFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(ids).write(to: builtInFile, options: .atomic)
    }

    private var remindersFile: URL { file.deletingLastPathComponent().appendingPathComponent("szokas-emlekezteto.json") }

    public func loadReminders() -> SzReminderSettings? {
        (try? Data(contentsOf: remindersFile)).flatMap { try? JSONDecoder().decode(SzReminderSettings.self, from: $0) }
    }

    public func saveReminders(_ s: SzReminderSettings) {
        try? FileManager.default.createDirectory(at: remindersFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(s).write(to: remindersFile, options: .atomic)
    }
}
