import Foundation

/// **The four switches of „Értesítések rendje”** (`mezo-r36n9.635.2`, spec 2027-01-02 §3 Package 3) and the Lock Screen
/// detail switch: where they are stored. Plain defaults keys, as `MovementNotifier.switchKey`: a view reads them with
/// `@AppStorage`, a scheduler with `AtlasKapcsolok.isOn`. The keys hold no dot: `@AppStorage` watches a key by KVO,
/// and a dotted key would be read as a path, so a change made on one view would not reach another.
enum AtlasKapcsolok {
    /// Atlas's own messages: the morning notice and the evening close. Off = Atlas starts no notification.
    static let messagesKey = "atlasKapcsoloUzenetek"
    /// Counters and celebrations: runs, totals, celebration animations. Off = today's own progress stays.
    static let countersKey = "atlasKapcsoloSzamlalok"
    /// Atlas's personality: greeting, own voice, character reactions. Off = short, factual wording.
    static let personalityKey = "atlasKapcsoloSzemelyiseg"
    /// The master mute: no notification at all while on (alarms he set still ring).
    static let silenceKey = "atlasKapcsoloCsend"
    /// The Lock Screen shows what the message is about. Off (the default) = neutral text.
    static let lockDetailKey = "atlasKapcsoloZaroltReszlet"

    static let defaults: [String: Bool] = [messagesKey: true, countersKey: true, personalityKey: true,
                                           silenceKey: false, lockDetailKey: false]

    static func isOn(_ key: String, in store: UserDefaults = .standard) -> Bool {
        store.object(forKey: key) as? Bool ?? defaults[key] ?? false
    }
}

/// **What Atlas's own two notifications say** (spec §3: neutral on the Lock Screen by default, the detail behind a
/// switch). Pure: the scheduler hands over what it knows, the copy decides what may be shown.
enum AtlasUzenetCopy {
    struct Message: Equatable { let title: String; let body: String }

    /// The morning notice. `plan`: what the day holds („Push nap, 18:00-kor röplabda”), shown only with the detail on.
    static func morning(detail: Bool, plan: String?) -> Message {
        let lead = "A reggeli kitöltéssel kezdünk, fél perc."
        guard detail, let plan, !plan.isEmpty else { return Message(title: "Elkészült a reggeli összefoglalód", body: lead) }
        return Message(title: "Elkészült a reggeli összefoglalód", body: "Ma: \(plan). \(lead)")
    }

    /// The evening close. `goal`: the day's own goal text; `weighInDue`: tomorrow morning's weigh-in is still missing
    /// from the week (the separate 20:00 bell is gone: it is one clause here).
    static func evening(detail: Bool, goal: String?, weighInDue: Bool) -> Message {
        var body: String
        if detail, let goal, !goal.isEmpty {
            body = "Sikerült ma? „\(goal)” volt a célod."
        } else {
            body = "Egy perc: hogy vagy, sikerült-e a nap célja, milyen volt a nap."
        }
        if weighInDue {
            // the neutral text names no measurement: the Lock Screen must not tell what the request is
            body += detail ? " Holnap reggel mérj is: a heti tanuláshoz kell még egy mérés." : " Holnap reggelre is van egy kérésem."
        }
        return Message(title: "Zárjuk le a napot", body: body)
    }
}
