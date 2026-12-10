import Foundation

/// How the check-in screen renders an item: a 1–10 scale, the pain gate (yes/no → regions → intensity), or the
/// craving scale plus its kind chips (mirrors the contract's `CheckInItemKind`).
public enum QuestionKind: String, Codable, Sendable {
    case scale, pain, craving
}

/// A selectable sub-option (pain region or craving kind) with its Hungarian label.
public struct QuestionOption: Equatable, Sendable {
    public let id: String
    public let label: String
}

public struct CheckInQuestion: Equatable, Sendable {
    /// The wire item id (`CheckInItemId`): `energy`, `mood`, … `day`.
    public let key: String
    public let label: String
    public let question: String
    /// Anchors of 1 and 10 (for pain: the intensity scale's anchors).
    public let low: String
    public let high: String
    public let kind: QuestionKind
    /// Pain regions or craving kinds; empty for a scale item.
    public let options: [QuestionOption]
    /// Boop's "why" line under the question of the day; nil for the core five.
    public let why: String?
    public let isQuestionOfDay: Bool
}

/// The part of a slot's `GET /api/biometrics/checkin/plan` answer the phone keeps (the ledger caches it per date) so an
/// offline check-in still asks the server's set.
public struct CheckInPlanLite: Codable, Equatable, Sendable {
    public var slot: String
    /// The adaptive item's id (`adaptive.id`); retired by mezo-r36n9.340 (the server sends null), kept so old day
    /// files decode.
    public var adaptiveItem: String?
    public var adaptiveWhy: String?
    /// The slot's items in ask order (`items[].id`, mezo-r36n9.340); nil in day files written before it.
    public var items: [String]?

    public init(slot: String, adaptiveItem: String?, adaptiveWhy: String?, items: [String]? = nil) {
        self.slot = slot; self.adaptiveItem = adaptiveItem; self.adaptiveWhy = adaptiveWhy; self.items = items
    }
}

/// The check-in item set (mezo-r36n9.340 spec §5.1–5.2): the server decides which items a slot asks and in what order
/// (cached per date); the copy lives here.
///
/// The copy mirrors the backend: ids, questions, anchors and kinds from
/// `backend/src/main/java/io/mrkuhne/mezo/feature/biometrics/checkin/service/CheckInItem.java`, option labels from
/// `…/checkin/entity/PainRegion.java` and `CravingKind.java` (the first five use the approved spike's shorter labels
/// and questions). Keep them in step when the backend changes.
public enum CheckInQuestions {
    struct Copy { let label, question, low, high: String; let kind: QuestionKind }

    static let copy: [String: Copy] = [
        "energy": Copy(label: "Energia", question: "Mennyi energia van benned most?", low: "Üres", high: "Tele", kind: .scale),
        "mood": Copy(label: "Hangulat", question: "Milyen a hangulatod?", low: "Nagyon rossz", high: "Nagyon jó", kind: .scale),
        "stress": Copy(label: "Feszültség", question: "Mennyire vagy feszült?", low: "Nyugodt", high: "Túlfeszült", kind: .scale),
        "body": Copy(label: "Fizikai fáradtság", question: "Mennyire fáradt a tested?", low: "Nagyon fáradt", high: "Egyáltalán nem", kind: .scale),
        "mental": Copy(label: "Fejtisztaság", question: "Mennyire tiszta a fejed?", low: "Köd", high: "Éles", kind: .scale),
        "rested": Copy(label: "Kipihentség", question: "Mennyire pihented ki magad éjjel?", low: "Egyáltalán nem", high: "Teljesen", kind: .scale),
        "soreness": Copy(label: "Izomláz", question: "Mennyire van izomlázad?", low: "Nincs", high: "Nagyon erős", kind: .scale),
        "pain": Copy(label: "Fájdalom", question: "Fáj valami?", low: "Alig", high: "Nagyon", kind: .pain),
        "motivation": Copy(label: "Motiváció", question: "Mennyi kedved van a mai dolgaidhoz?", low: "Semmi", high: "Tele vagyok vele", kind: .scale),
        "hunger": Copy(label: "Éhség", question: "Mennyire vagy éhes most?", low: "Egyáltalán nem", high: "Nagyon", kind: .scale),
        "craving": Copy(label: "Sóvárgás", question: "Kívánsz most valamit?", low: "Nem", high: "Nagyon", kind: .craving),
        "digestion": Copy(label: "Emésztés", question: "Hogy érzi magát most a gyomrod?", low: "Nehéz, puffadt", high: "Könnyű, rendben", kind: .scale),
        "connection": Copy(label: "Kapcsolódás", question: "Mennyire érezted magad ma kapcsolódva másokhoz?", low: "Egyedül", high: "Nagyon", kind: .scale),
        "day": Copy(label: "A nap mérlege", question: "Milyen volt a napod összességében?", low: "Nagyon rossz", high: "Nagyon jó", kind: .scale),
    ]

    /// Backend `PainRegion`, in its order.
    public static let painRegions: [QuestionOption] = [
        ("FEJ", "Fej"), ("NYAK", "Nyak"), ("VALL", "Váll"), ("KONYOK", "Könyök"), ("CSUKLO_KEZ", "Csukló, kéz"),
        ("FELSO_HAT", "Felső hát"), ("DEREK", "Derék"), ("CSIPO", "Csípő"), ("HAS", "Has"), ("TERD", "Térd"),
        ("BOKA_LABFEJ", "Boka, lábfej"), ("EGYEB", "Egyéb"),
    ].map { QuestionOption(id: $0.0, label: $0.1) }

    /// Backend `CravingKind`, in its order.
    public static let cravingKinds: [QuestionOption] = [("EDES", "Édes"), ("SOS", "Sós"), ("ZSIROS", "Zsíros"), ("BARMIT", "Bármit")]
        .map { QuestionOption(id: $0.0, label: $0.1) }

    static let always = ["energy", "mood", "stress", "body", "mental", "motivation", "hunger", "craving"]

    /// A copy of the server's `mezo.checkin.plan.slots` (spec §5.1), used when no plan was ever cached for the slot.
    public static let builtIn: [String: [String]] = [
        "06:30": always + ["rested", "soreness", "pain"],
        "10:00": always + ["digestion"],
        "14:00": always + ["digestion", "pain"],
        "20:00": always + ["digestion", "connection", "day"],
    ]

    /// The items to ask in `slot`: today's cached plan → the most recent cached plan for the slot → the built-in copy.
    /// An id this build does not know is skipped; the evening leaves out `day` (the close asks it as its own step).
    public static func questions(slot: String, today: CheckInPlanLite?, lastForSlot: CheckInPlanLite?) -> [CheckInQuestion] {
        let keys = today?.items ?? lastForSlot?.items ?? builtIn[slot] ?? always
        return keys.filter { slot != "20:00" || $0 != "day" }.compactMap(question(for:))
    }

    /// One item's question with its copy and options; nil for an id this build does not know.
    public static func question(for key: String) -> CheckInQuestion? {
        guard let c = copy[key] else { return nil }
        let options: [QuestionOption] = switch c.kind {
        case .pain: painRegions
        case .craving: cravingKinds
        case .scale: []
        }
        return CheckInQuestion(key: key, label: c.label, question: c.question, low: c.low, high: c.high, kind: c.kind,
                               options: options, why: nil, isQuestionOfDay: false)
    }

    /// Where an item's orb starts: the last answer given today (latest capture first), else 5. For pain that is the
    /// last intensity — unless the latest pain answer was "Nem", which starts at 5.
    public static func startValue(for key: String, checkIns: [LedgerCheckIn]) -> Int {
        for checkIn in checkIns.sorted(by: { $0.capturedAt > $1.capturedAt }) {
            if key == "pain" {
                if checkIn.pain == false { return 5 }
                if let intensity = checkIn.painIntensity { return intensity }
            } else if let value = checkIn.values[key] {
                return value
            }
        }
        return 5
    }
}
