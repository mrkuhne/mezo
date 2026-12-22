#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

// The finder on invented fixtures (mezo-r36n9.372): `-previewKereso hozzaad|kijelolve|nap|csere|ures|rejtett|hibas|
// adatlap|adatlap-uj|nagybetu`. No owner data.

enum FinderFixtures {
    private static func id(_ n: Int) -> UUID { UUID(uuidString: String(format: "F1000000-0000-4000-8000-%012d", n))! }
    private static func e(_ n: Int, _ name: String, _ m: String, _ helpers: [String] = [], gear: [String],
                          type: ExerciseType = .compound, fatigue: Double = 0.5, video: Bool = true) -> FinderItem {
        FinderItem(id: id(n), name: name, muscle: m, secondary: helpers, type: type, gear: gear, fatigue: fatigue,
                   video: video ? "https://www.youtube.com/watch?v=dQw4w9WgXcQ" : nil)
    }

    static let items: [FinderItem] = [
        e(1, "Evezés rúddal, döntött törzzsel", "back-mid", ["biceps-long", "shoulder-rear"], gear: ["barbell"], fatigue: 0.75),
        e(2, "Ülő kábeles evezés", "back-mid", ["biceps-long"], gear: ["cable"], fatigue: 0.45),
        e(3, "Mellre húzás széles fogással", "back-wide", ["biceps-short"], gear: ["cable"], fatigue: 0.4),
        e(4, "Egykezes súlyzós evezés", "back-mid", ["shoulder-rear"], gear: ["dumbbell", "bench"]),
        e(5, "T-rudas evezés mellkastámasszal", "back-mid", gear: ["machine"]),
        e(6, "Húzódzkodás", "back-wide", ["biceps-long"], gear: ["pullup-bar"], fatigue: 0.6),
        e(7, "Nyújtott karos lehúzás", "back-wide", gear: ["cable"], type: .isolation, fatigue: 0.25),
        e(8, "Vállvonogatás súlyzóval", "traps", gear: ["dumbbell"], type: .isolation, fatigue: 0.3),
        e(9, "Hiperextenzió", "back-lower", ["glute", "ham"], gear: ["bench"], type: .isolation, fatigue: 0.3, video: false),
        e(10, "Fekvenyomás", "chest-mid", ["triceps-lateral", "shoulder-front"], gear: ["barbell", "bench"], fatigue: 0.8),
        e(11, "Ferde pados nyomás kézisúlyzóval", "chest-upper", ["shoulder-front"], gear: ["dumbbell", "bench"], fatigue: 0.6),
        e(12, "Tárogatás kábellel", "chest-mid", gear: ["cable"], type: .isolation, fatigue: 0.25),
        e(13, "Tolódzkodás", "chest-lower", ["triceps-long"], gear: ["pullup-bar"], fatigue: 0.55),
        e(14, "Oldalemelés kézisúlyzóval", "shoulder-side", gear: ["dumbbell"], type: .isolation, fatigue: 0.2),
        e(15, "Vállból nyomás ülve", "shoulder-front", ["triceps-lateral"], gear: ["dumbbell", "bench"], fatigue: 0.55),
        e(16, "Bicepsz hajlítás rúddal", "biceps-long", gear: ["barbell"], type: .isolation, fatigue: 0.3),
        e(17, "Kalapács hajlítás", "biceps-brachialis", gear: ["dumbbell"], type: .isolation, fatigue: 0.25),
        e(18, "Tricepsz letolás kötéllel", "triceps-lateral", gear: ["cable"], type: .isolation, fatigue: 0.25),
        e(19, "Guggolás", "quad", ["glute", "back-lower"], gear: ["barbell"], fatigue: 0.9),
        e(20, "Román felhúzás", "ham", ["glute", "back-lower"], gear: ["barbell"], fatigue: 0.8),
        e(21, "Lábhajlítás ülve", "ham", gear: ["machine"], type: .isolation, fatigue: 0.3),
        e(22, "Csípőemelés rúddal", "glute", ["ham"], gear: ["barbell", "bench"]),
        e(23, "Vádliemelés állva", "calf", gear: ["machine"], type: .isolation, fatigue: 0.2),
        e(24, "Hasprés kábellel", "core", gear: ["cable"], type: .isolation, fatigue: 0.2),
    ]

    private static func r(_ n: Int, _ kg: Double?, _ reps: Int, _ day: Int, sessions: Int = 9) -> FinderRecord {
        let sets = (0..<5).map { i in RecordSet(weightKg: kg.map { $0 - Double(i) * 2.5 }, reps: reps - (i == 2 ? 1 : 0),
                                                date: String(format: "2026-%02d-%02d", day - i * 7 > 0 ? 12 : 11,
                                                             day - i * 7 > 0 ? day - i * 7 : 30 + day - i * 7)) }
        return FinderRecord(catalogId: id(n), name: "", sessionCount: sessions, recent: sets,
                            best: RecordSet(weightKg: kg.map { $0 + 5 }, reps: max(reps - 2, 1), date: "2026-10-15"))
    }

    static let records: [FinderRecord] = [
        r(1, 80, 8, 3, sessions: 14), r(2, 55, 10, 1), r(3, 62.5, 10, 5), r(6, nil, 9, 7), r(10, 90, 6, 4),
        r(11, 32, 9, 8), r(14, 12, 14, 3), r(16, 35, 10, 6), r(18, 27.5, 12, 1), r(19, 110, 5, 2),
    ]
    static var history: FinderHistory { FinderHistory(records, items: items) }
    static let lacking: Set<UUID> = [id(5), id(13), id(21)]
    static let suggestions: [FinderSuggestion] = [
        FinderSuggestion(id: id(2), reason: "Vezetett mozgás, kíméletesebb a derekadnak.", label: nil),
        FinderSuggestion(id: id(4), reason: "Egy karral dolgozol, így a gyengébb oldal is utoléri a másikat.", label: nil),
        FinderSuggestion(id: id(5), reason: "A mellkasod meg van támasztva: a hát dolgozik, nem a lendület.", label: "nincs hozzá eszközöd"),
    ]
    static func item(_ n: Int) -> FinderItem { items.first { $0.id == id(n) }! }
    static func ids(_ ns: [Int]) -> [UUID] { ns.map(id) }
}

struct FinderPreviewRoot: View {
    let variant: String
    @State private var filters = FinderFilters()
    @State private var shown = true

    var body: some View {
        Color.black.ignoresSafeArea()
            .sheet(isPresented: $shown) {
                Group {
                    if PorcelanLook.on { finder.edzesSheetStyle([.large]) } else { finder.presentationBackground(VK.ground) }
                }
                    .dynamicTypeSize(variant == "nagybetu" ? .accessibility3 ... .accessibility3 : (PorcelanLook.on ? .xSmall ... .accessibility5 : .large ... .large))
            }
            .preferredColorScheme(.dark)
            .onAppear {
                switch variant {
                case "ures": filters = FinderFilters(query: "hatlab sarok", groups: ["chest"])
                case "kijelolve", "csere", "nagybetu", "hibas": filters = FinderFilters(groups: ["back"])
                case "rejtett": filters = FinderFilters(groups: ["back"])
                default: break
                }
            }
    }

    @ViewBuilder private var finder: some View {
        let lacks: (FinderItem) -> Bool = { FinderFixtures.lacking.contains($0.id) }
        switch variant {
        case "csere", "nagybetu", "hibas":
            ExerciseFinder(config: FinderConfig(mode: .replaceNow, eyebrow: "Edzés közben", title: "Mire cseréljük?",
                                                outgoing: FinderFixtures.item(1),
                                                outgoingLine: "Ma terv: 3 × 8 · legutóbb 80 kg × 8"),
                           items: FinderFixtures.items, history: FinderFixtures.history,
                           suggestions: variant == "hibas" ? [] : FinderFixtures.suggestions,
                           suggestionsFailed: variant == "hibas", excludedIds: [FinderFixtures.item(1).id], lacks: lacks,
                           filters: $filters, onPick: { _ in }) {
                HStack(spacing: 8) {
                    Text("Ehhez nincs eszközöm").font(.footnote.weight(.medium)).foregroundStyle(VK.terheles2)
                        .padding(.horizontal, 13).frame(minHeight: 38).background(Capsule().fill(VK.terheles2.opacity(0.12)))
                    Text("Nem esik jól").font(.footnote.weight(.medium)).foregroundStyle(VK.terheles2)
                        .padding(.horizontal, 13).frame(minHeight: 38).background(Capsule().fill(VK.terheles2.opacity(0.12)))
                }
            }
        case "nap":
            ExerciseFinder(config: FinderConfig(mode: .add, eyebrow: "Hétfő · mezociklus", title: "Mit tegyünk a napra?",
                                                underBandGroups: ["back", "legs"],
                                                suggestedHeader: "Ajánlom · a hét kevés izmaira"),
                           items: FinderFixtures.items, history: FinderFixtures.history,
                           suggestions: FinderFixtures.suggestions, suggestionsFailed: false, lacks: lacks,
                           filters: $filters, onPick: { _ in })
        case "adatlap", "adatlap-uj":
            NavigationStack {
                let item = FinderFixtures.item(variant == "adatlap" ? 1 : 9)
                let record = variant == "adatlap" ? FinderFixtures.history.of(FinderFixtures.item(1).id) : nil
                if PorcelanLook.on {
                    PFinderDetail(item: item, record: record, mode: .add, selected: false, disabled: false, onPrimary: {})
                } else {
                    FinderDetail(item: item, record: record, mode: .add, selected: false, disabled: false, onPrimary: {})
                }
            }
        default:
            ExerciseFinder(config: FinderConfig(mode: .add, eyebrow: "Egyedi edzés", title: "Mit teszünk bele?"),
                           items: FinderFixtures.items, history: FinderFixtures.history, suggestions: [],
                           suggestionsFailed: false, lacks: lacks, filters: $filters,
                           initialSelection: variant == "kijelolve" ? FinderFixtures.ids([1, 3, 14, 18]) : [],
                           onPick: { _ in })
        }
    }
}
#endif
