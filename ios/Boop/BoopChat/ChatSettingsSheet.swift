import SwiftUI
import BoopCore
import BoopDesign

extension ChatPreferences.Personality {
    var title: String {
        switch self {
        case .default: "Boop saját hangja"; case .supportive: "Támogató"; case .factual: "Tárgyszerű"
        case .data: "Adatmániás"; case .strict: "Szigorú edző"
        }
    }
    var line: String {
        switch self {
        case .default: "Kedves, de egyenes"; case .supportive: "Biztat, a jót is észreveszi"
        case .factual: "Röviden, kertelés nélkül"; case .data: "Számokkal és összefüggésekkel"
        case .strict: "Egyenesen rákérdez arra, amit vállaltál"
        }
    }
}

