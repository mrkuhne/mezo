// The cast, the places and the doors out of the world (mezo-r36n9.247.2, spec §4.1, kor-4 spike `Data.swift`).
// Only what the world shows: names, colours, the keeper's greeting, where a place stands on the valley. The spike's
// profiles, example questions and quests wait for the game layer (spec §4.3).
import SwiftUI

/// What the world asks the app to open. The app maps it onto its own rooms; the world never knows a room.
public enum WorldDoor: Hashable, Sendable {
    case area(WorldArea)
    /// Boop at the Tábortűz: the chat.
    case chat
    /// A part that lives in the Boop app (spec §4.5): the app shows its one line.
    case inBoop(String)
    /// The Napló's catch-up the Kert holds (spec §4.5, #182): missed check-ins and workouts of the last days.
    case naplo
}

/// The six areas, and the Napló catch-up the Kert holds.
public enum WorldArea: String, CaseIterable, Hashable, Sendable {
    case edzes, etel, sport, suly, alvas, energia
}

enum WhoID: String, CaseIterable, Identifiable { case boop, beni, vilma, mocor, szunya, deru, ambrus, szkept; var id: String { rawValue } }

struct Who: Identifiable {
    let id: WhoID
    let name: String, role: String, hello: String, color: Color
    var portrait: String { id == .boop ? "boop_l" : "p_\(id.rawValue)" }

    static func of(_ id: WhoID) -> Who { all.first { $0.id == id }! }

    /// The door a character opens (#174): its area; Boop opens the chat.
    var door: WorldDoor {
        switch id {
        case .boop: .chat
        case .vilma: .area(.edzes)
        case .beni: .area(.etel)
        case .mocor: .area(.sport)
        case .ambrus: .area(.suly)
        case .szunya: .area(.alvas)
        case .deru: .area(.energia)
        case .szkept: .inBoop("A Csillagvizsgáló")
        }
    }

    static let all: [Who] = [
        Who(id: .boop, name: "Boop", role: "Az útitársad", hello: "Itt vagyok. Mesélj, vagy kérdezz bármit a mai napról.", color: C.amber),
        Who(id: .beni, name: "Falat Béni", role: "Szakács", hello: "Gyere beljebb, épp fő a leves! Mit nézzünk meg?", color: Color(0xE8843F)),
        Who(id: .vilma, name: "Vas Vilma", role: "Kovács és edző", hello: "Minden a helyén. Kezdhetjük, amikor te készen állsz.", color: Color(0xD65745)),
        Who(id: .mocor, name: "Mocor", role: "A pálya gazdája", hello: "Szia! Meleg még a homok. Mit nézzünk meg?", color: Color(0x35B5A4)),
        Who(id: .szunya, name: "Szunya", role: "Az éjszaka őre", hello: "Halkan gyere, alszik a cica. Mit szeretnél tudni az éjszakáidról?", color: Color(0x6C78E0)),
        Who(id: .deru, name: "Derű", role: "A kert gondozója", hello: "Ülj le mellém egy kicsit. Hogy telik a napod?", color: Color(0xD673B4)),
        Who(id: .ambrus, name: "Ambrus", role: "A torony őre", hello: "Innen fentről minden mérés látszik. Nézzük meg a súlyodat?", color: Color(0xA87BD8)),
        Who(id: .szkept, name: "A Szkeptikus", role: "Csillagász", hello: "", color: Color(0x5C93B8)),
    ]
}

// MARK: - Places

enum Place: String, CaseIterable, Identifiable {
    case csillag, torony, kantin, vaskoho, otthon, piac, kert, palya, tabor
    var id: String { rawValue }
    var name: String {
        switch self {
        case .csillag: "Csillagvizsgáló"; case .torony: "Hajnaltorony"; case .kantin: "Kantin"; case .vaskoho: "Vaskohó"
        case .otthon: "Otthon"; case .piac: "Piac"; case .kert: "Kert"; case .palya: "Homokpálya"; case .tabor: "Tábortűz"
        }
    }
    var who: WhoID {
        switch self {
        case .csillag: .szkept; case .torony: .ambrus; case .kantin, .piac: .beni; case .vaskoho: .vilma
        case .otthon: .szunya; case .kert: .deru; case .palya: .mocor; case .tabor: .boop
        }
    }
    /// What the place opens: the keeper's area (the Piac is the Kantin's market, so Étel too).
    var door: WorldDoor { Who.of(who).door }
    /// The Csillagvizsgáló has no scene and no keeper while the Szkeptikus is out (#169): a tap gives the Boop line.
    var hasScene: Bool { self != .csillag }
    /// Where its sign stands on the living valley, in art pixels from the top of the screen.
    var sign: CGPoint? {
        switch self {
        case .torony: .init(x: 152, y: 30); case .kantin: .init(x: 47, y: 144)
        case .vaskoho: .init(x: 168, y: 142); case .otthon: .init(x: 45, y: 262); case .piac: .init(x: 147, y: 262)
        case .kert: .init(x: 40, y: 338); case .palya: .init(x: 156, y: 352); case .csillag: .init(x: 40, y: 80); case .tabor: nil
        }
    }
    var body: CGRect {
        switch self {
        case .torony: .init(x: 92, y: 0, width: 32, height: 38)
        case .kantin: .init(x: 14, y: 82, width: 66, height: 58); case .vaskoho: .init(x: 122, y: 88, width: 56, height: 52)
        case .otthon: .init(x: 12, y: 200, width: 66, height: 58); case .piac: .init(x: 114, y: 218, width: 66, height: 40)
        case .kert: .init(x: 8, y: 278, width: 66, height: 58); case .palya: .init(x: 120, y: 300, width: 70, height: 48)
        case .csillag: .init(x: 14, y: 58, width: 22, height: 18); case .tabor: .zero
        }
    }
}

/// „62,5" — the Hungarian decimal comma, no needless zero.
func num(_ v: Double) -> String {
    v == v.rounded() ? "\(Int(v))" : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
}
