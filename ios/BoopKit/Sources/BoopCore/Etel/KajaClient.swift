import Foundation
import BoopAPI

// Kaja reads (mezo-r36n9.288.8): the day aggregate and the goal override. Same error mapping as every food read.
extension FoodClient {
    /// `week: false` leaves the week strip empty — for the score-only reads of Ma and Napló.
    public func kajaDay(_ date: String, week: Bool = true) async throws -> KajaDay {
        try await call {
            switch try await client.getKajaDay(path: .init(date: date), query: .init(week: week ? nil : false)) {
            case .ok(let ok): return Self.mapKaja(try ok.body.json)
            case .unauthorized: throw FoodFetchError.unauthorized
            case .undocumented: throw FoodFetchError.server
            }
        }
    }

    /// The day a moment falls on, in the food calendar.
    public func kajaDay(on moment: Date, week: Bool = true) async throws -> KajaDay {
        let c = calendar.dateComponents([.year, .month, .day], from: moment)
        return try await kajaDay(String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0), week: week)
    }

    /// The owner's own target for one goal; `nil` returns it to the automatic value.
    public func setKajaGoal(_ key: String, _ value: Double?, date: String? = nil) async throws -> KajaGoal {
        try await call(mapsRefusals: true) {
            switch try await client.setKajaGoal(path: .init(key: key), query: .init(date: date),
                                                body: .json(.init(value: value))) {
            case .ok(let ok): return Self.mapGoal(try ok.body.json)
            case .badRequest: throw FoodFetchError.rejected
            case .unauthorized: throw FoodFetchError.unauthorized
            case .undocumented: throw FoodFetchError.server
            }
        }
    }

    static func mapKaja(_ d: Components.Schemas.KajaDay) -> KajaDay {
        KajaDay(
            date: d.date, locked: d.locked, kcalToUnlock: d.kcalToUnlock, score: d.score,
            quality: d.quality.map { .init(word: $0.word, fraction: $0.fraction) },
            glucose: d.glucose.map { .init(word: $0.word, spikes: $0.spikes) },
            energy: .init(eatenKcal: d.energy.eatenKcal, activeKcal: d.energy.activeKcal, netKcal: d.energy.netKcal),
            macros: .init(p: d.macros.p, c: d.macros.c, f: d.macros.f, targetP: d.macros.targetP,
                          targetC: d.macros.targetC, targetF: d.macros.targetF),
            goals: d.goals.map(mapGoal),
            contributors: d.contributors.map {
                KajaContributor(key: $0.key, sign: $0.sign, points: $0.points, max: $0.max, valueText: $0.valueText,
                                mealIds: $0.mealIds.compactMap(UUID.init(uuidString:)))
            },
            meals: d.meals.compactMap { m in
                guard let id = UUID(uuidString: m.id) else { return nil }
                let band: GlucoseLevel? = switch m.glucoseBand {
                case .low?: .low
                case .mid?: .mid
                case .high?: .high
                case nil: nil
                }
                return KajaMeal(id: id, at: m.at, name: m.name, slot: m.slot, kcal: m.kcal, p: m.p, c: m.c, f: m.f,
                                score: m.score, glucoseBand: band, hasPhoto: m.hasPhoto)
            },
            week: d.week.map { .init(date: $0.date, score: $0.score, locked: $0.locked) })
    }

    static func mapGoal(_ g: Components.Schemas.KajaGoalItem) -> KajaGoal {
        KajaGoal(key: g.key, group: KajaGoal.Group(rawValue: g.group.rawValue) ?? .target, unit: g.unit, value: g.value,
                 target: g.target, autoTarget: g.autoTarget, own: g.own, weekAvg: g.weekAvg)
    }
}
