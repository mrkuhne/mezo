import SwiftUI
import BoopDesign

// Alkalmazkodó kezdőlap (contract §3.3): the server decides the order of the Ma page's modules, at most two highlights and
// one call-to-action, and says why. Core modules are never hidden. Example data invented.

private enum DashState: String, DemoState {
    case `default`, workoutSoon, newDiscovery, restDay, recovery, pastDay, personalOff, loading

    var label: String {
        switch self {
        case .default: "Alap"
        case .workoutSoon: "Edzés hamarosan"
        case .newDiscovery: "Új felfedezés"
        case .restDay: "Pihenőnap"
        case .recovery: "Kímélő mód"
        case .pastDay: "Múltbeli nap"
        case .personalOff: "Személyre szabás ki"
        case .loading: "Betöltés"
        }
    }

    var note: String {
        switch self {
        case .default: "Nincs különleges helyzet, ezért az alapsorrend látszik, kiemelés és gomb nélkül. Az Atlas ilyenkor is megmondja, miért."
        case .workoutSoon: "Hamarosan edzés jön: A nap kártya kiemelve, és a nagy gomb az edzés indítása."
        case .newDiscovery: "Az Atlas talált valamit az adataidban: a Tanulás kártya kiemelve, és a gomb a felfedezéshez visz."
        case .restDay: "Pihenőnapon a rutin és a szokások kerülnek előre, és a gomb a regenerációt nyitja meg."
        case .recovery: "Kímélő módban megjelenik a „Probléma” kártya, a tanulás és a szakértők eltűnnek, hogy nyugodtabb legyen a kép."
        case .pastDay: "Egy régebbi napnál csak az ahhoz a naphoz tartozó négy kártya látszik, gomb nélkül: nincs mit sürgetni a múltban."
        case .personalOff: "Ha kikapcsolod a személyre szabást, mindig az alapsorrend jön, kiemelés és gomb nélkül. Bármikor visszakapcsolhatod."
        case .loading: "Amíg a döntés töltődik, az alapsorrend látszik, így az oldal sosem marad üresen."
        }
    }

    var fix: String? {
        switch self {
        case .pastDay: "Az alap négy kártyát (üzenet, nap, idővonal, probléma) soha nem rejti el, a többit igen."
        default: nil
        }
    }
}

private enum Mod: String, CaseIterable {
    case problem, message, learning, day, habits, routine, experts, timeline

    var name: String {
        switch self {
        case .problem: "Probléma"
        case .message: "Atlas üzenete"
        case .learning: "Tanulás"
        case .day: "A nap"
        case .habits: "Szokások"
        case .routine: "Rutin"
        case .experts: "Szakértők"
        case .timeline: "Idővonal"
        }
    }
    var icon: String {
        switch self {
        case .problem: "exclamationmark.triangle"
        case .message: "text.bubble"
        case .learning: "lightbulb"
        case .day: "sun.max"
        case .habits: "checkmark.circle"
        case .routine: "list.bullet.rectangle"
        case .experts: "person.2"
        case .timeline: "clock"
        }
    }
    var hue: Color {
        switch self {
        case .problem: VK.worse
        case .message: VK.alvas2
        case .learning: VK.terheles2
        case .day: VK.terheles2
        case .habits: VK.regen2
        case .routine: VK.regen2
        case .experts: VK.alvas2
        case .timeline: VK.ink2
        }
    }
    func example(_ s: DashState) -> String {
        switch self {
        case .problem: "Ma nem kell edzeni: a szervezeted pihenést kér."
        case .message: s == .recovery ? "Ma csak lazán, a pihenésre figyelj." : "Jó reggelt! Tegnap szépen aludtál, a mai nap nyugodt."
        case .learning: s == .newDiscovery ? "Új felfedezés: jobb alvás után könnyebb az edzés." : "Egy rövid olvasnivaló az alvásról."
        case .day: s == .workoutSoon ? "Felsőtest edzés 18:00-kor, 48 perc múlva." : "3 teendő mára, ebből 1 kész."
        case .habits: "Víz: 5 a 8-ból · Nyújtás: 4 napja megvan."
        case .routine: s == .restDay ? "Esti levezetés 21:30-kor." : "Reggeli kitöltés: két perc."
        case .experts: "Két szakértői vélemény vár rád."
        case .timeline: "Ma: reggeli kitöltés, séta, ebéd."
        }
    }
}

private struct Decision {
    var order: [Mod]
    var highlighted: [Mod] = []
    var hidden: [Mod] = []
    var raised: Bool = false
    var cta: (label: String, icon: String)? = nil
    var rationale: [String]
}

private let baseOrder: [Mod] = [.message, .learning, .day, .habits, .routine, .experts, .timeline]

private func decision(_ s: DashState) -> Decision {
    switch s {
    case .default, .loading:
        Decision(order: baseOrder, rationale: ["Nincs eltérés az alapsorrendtől."])
    case .workoutSoon:
        Decision(order: baseOrder, highlighted: [.day], cta: ("Edzés indítása", "figure.strengthtraining.traditional"),
                 rationale: ["Hamarosan kezdődik egy tervezett edzés.", "Ezért a nap kerül előre, és az edzés indítása a fő gomb."])
    case .newDiscovery:
        Decision(order: baseOrder, highlighted: [.learning], cta: ("Megnézem a felfedezést", "sparkles"),
                 rationale: ["Új felfedezés vár rád.", "A felfedezés nem sürgős, ezért nem tolja félre a napodat."])
    case .restDay:
        Decision(order: [.message, .day, .routine, .habits, .learning, .experts, .timeline],
                 cta: ("Regeneráció megnyitása", "bed.double"),
                 rationale: ["Pihenőnap: a regenerálódás kerül előre.", "A rutin és a szokások a nap után jönnek."])
    case .recovery:
        Decision(order: [.message, .day, .routine, .habits, .timeline], hidden: [.learning, .experts], raised: true,
                 cta: ("Regeneráció megnyitása", "bed.double"),
                 rationale: ["Kímélő módban vagy, ezért a probléma kártya felül van.", "A tanulás és a szakértők most el vannak rejtve, hogy nyugodt maradjon a kép."])
    case .pastDay:
        Decision(order: [.message, .day, .timeline], hidden: [.learning, .habits, .routine, .experts],
                 rationale: ["Múltbeli nap: csak az ehhez a naphoz tartozó elemek látszanak.", "Nincs gomb, mert a múltat már nem lehet elindítani."])
    case .personalOff:
        Decision(order: baseOrder, rationale: ["A személyre szabás ki van kapcsolva, az alapsorrend érvényes."])
    }
}

struct DashboardScreen: View {
    @State private var state = DashState.initial(.default)

    var body: some View {
        DemoPage(screen: .dashboard, state: $state) { s in
            let d = decision(s)
            if s == .loading {
                DemoLoading(label: "A kezdőlap döntése töltődik", heights: [56])
            } else if let cta = d.cta {
                VKButton(cta.label, primary: true, icon: cta.icon) {}
            }
            modules(d, loading: s == .loading, s: s)
            if !d.hidden.isEmpty {
                Text("Most elrejtve: " + d.hidden.map(\.name).joined(separator: ", "))
                    .font(.footnote).foregroundStyle(VK.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            why(d, s: s)
        }
    }

    @ViewBuilder
    private func modules(_ d: Decision, loading: Bool, s: DashState) -> some View {
        VStack(spacing: VK.gap) {
            if d.raised { card(.problem, s: s, highlighted: false, raised: true) }
            ForEach(d.order, id: \.self) { m in
                card(m, s: s, highlighted: d.highlighted.contains(m), raised: false)
            }
        }
        .opacity(loading ? 0.55 : 1)
        .allowsHitTesting(!loading)
    }

    private func card(_ m: Mod, s: DashState, highlighted: Bool, raised: Bool) -> some View {
        let tint = raised ? VK.worse : m.hue
        return VKCard(padding: 16) {
            HStack(alignment: .top, spacing: 12) {
                VKGlyphDisc(icon: m.icon, hue: tint, size: 38)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(m.name).font(.headline).foregroundStyle(VK.ink)
                        if highlighted { DemoTag("Kiemelve", color: m.hue) }
                        Spacer(minLength: 0)
                    }
                    Text(m.example(s)).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .vkTint(tint, strength: highlighted || raised ? 0.34 : 0.08)
        .overlay {
            if highlighted || raised {
                RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous).strokeBorder(tint.opacity(0.6), lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(m.name)\(highlighted ? ", kiemelve" : ""). \(m.example(s))")
    }

    private func why(_ d: Decision, s: DashState) -> some View {
        BlockCard(title: "Kezdőlap beállítása", icon: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 12) {
                WhyDisclosure(items: d.rationale)
                Divider().overlay(VK.hairline)
                Toggle(isOn: Binding(get: { s != .personalOff }, set: { state = $0 ? .default : .personalOff })) {
                    Text("Személyre szabott kezdőlap").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                }
                Text("Kikapcsolva mindig az alapsorrend jön.").font(.footnote).foregroundStyle(VK.ink2)
            }
        }
    }
}

private struct WhyDisclosure: View {
    let items: [String]
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { open.toggle() } label: {
                HStack {
                    Text("Miért ezt látom?").font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: open ? "chevron.up" : "chevron.down").font(.footnote.weight(.bold))
                }
                .foregroundStyle(VK.ink).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                ForEach(items, id: \.self) { t in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Circle().fill(VK.ink3).frame(width: 5, height: 5)
                        Text(t).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}
