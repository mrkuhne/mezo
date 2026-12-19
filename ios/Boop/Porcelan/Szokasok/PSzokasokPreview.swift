import Foundation
import BoopCore

#if DEBUG
/// Review stills only (`-preview shell`): the preview store has no server, so the habit's estimate and Atlas's ideas
/// come from here when the store answers nothing. Invented, real-looking content; never the owner's data.
enum PSzokasokPreview {
    static var on: Bool { UserDefaults.standard.string(forKey: "preview") != nil }
    /// `-pSzState failed|offline|loading|empty`: the page shows that state (stills only).
    static var state: String? { UserDefaults.standard.string(forKey: "pSzState") }

    /// 56 days ending today: mostly done, a few missed, older ones before the habit began.
    static func formation(now: Date = Date()) -> SzFormation? {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = .current
        let today = cal.startOfDay(for: now)
        let days: [[String: String]] = (0..<40).map { back in
            let d = cal.date(byAdding: .day, value: -back, to: today) ?? today
            let missed = [3, 9, 16, 22, 31].contains(back)
            return ["date": HabitStore.dayString(d), "status": missed ? "missed" : "done"]
        }
        let json: [String: Any] = ["reps": 35, "minReps": 5, "automaticityPct": 64, "thresholdPct": 85,
                                   "weeksToThresholdLo": 2.6, "weeksToThresholdHi": 4.2, "consistencyPct": 88,
                                   "timeConstancyPct": 72, "anchorConstancyPct": 81, "days": days]
        guard let data = try? JSONSerialization.data(withJSONObject: json) else { return nil }
        return try? JSONDecoder().decode(SzFormation.self, from: data)
    }

    private static func idea(title: String, why: String, anchorCopy: String, chainKey: String, celebration: String) -> SzSuggestion? {
        let json = ["title": title, "why": why, "anchorCopy": anchorCopy, "chainKey": chainKey, "celebration": celebration]
        guard let data = try? JSONSerialization.data(withJSONObject: json) else { return nil }
        return try? JSONDecoder().decode(SzSuggestion.self, from: data)
    }

    static func ideas(chainKey: String) -> [SzSuggestion] {
        ideaList(chainKey).compactMap { $0 }
    }

    private static func ideaList(_ chainKey: String) -> [SzSuggestion?] {
        chainKey.contains("esti") ? [
            idea(title: "Három mély levegő az ágy szélén", why: "Lelassít, és jelzi a testednek, hogy jön az alvás.",
                         anchorCopy: "Ágyba bújtam", chainKey: chainKey, celebration: "Mély levegő"),
            idea(title: "Kikészítem a holnapi vizes palackot", why: "Reggel ott vár, és a reggeli víz magától megy.",
                         anchorCopy: "Fogat mostam", chainKey: chainKey, celebration: "„Igen!”"),
        ] : [
            idea(title: "Két perc nyújtás a kávé mellett", why: "A kávé úgyis megvan minden reggel, ehhez könnyű kötni.",
                         anchorCopy: "Megittam a kávét", chainKey: chainKey, celebration: "Ökölrázás"),
            idea(title: "Kinyitom az ablakot öt percre", why: "Friss levegő és fény: ébreszt, és segít a nappali ritmusnak.",
                         anchorCopy: "Felkeltem", chainKey: chainKey, celebration: "Mosoly a tükörbe"),
            idea(title: "Felírom a nap egy fontos dolgát", why: "Egy mondat, és tudod, mire figyelsz ma.",
                         anchorCopy: "Fogat mostam", chainKey: chainKey, celebration: "„Igen!”"),
        ]
    }
}
#endif
