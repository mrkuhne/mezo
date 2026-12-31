import SwiftUI
import BoopDesign

// Élő felület (contract §3.2 AtlasLivingState): the server says the time of day, recovery, load, energy, what is next and
// how sure it is; the app turns that into the page's mood (the lead card's hue and figure) and motion (how much its light
// breathes). Never a raw state word on screen. Example data invented.

private enum LivingState: String, DemoState {
    case morning, preWorkout, restEvening, recovery, missing, offline

    var label: String {
        switch self {
        case .morning: "Reggel, kipihenten"
        case .preWorkout: "Edzés előtt"
        case .restEvening: "Pihenőnap este"
        case .recovery: "Kímélő mód"
        case .missing: "Hiányzó adat"
        case .offline: "Nincs net"
        }
    }

    var note: String {
        switch self {
        case .morning: "Jól aludtál és kipihent vagy: a vezető kártya élénk, meleg hangulatba vált, és a nap első teendőjét emeli ki."
        case .preWorkout: "Egy órán belül edzés jön: a felület összeszedett lesz, és az edzés kerül előre."
        case .restEvening: "Pihenőnap este: a felület lecsendesedik, alig mozog, és a lefekvés előtti rutin jön előre."
        case .recovery: "Kímélő módban (betegség, sérülés) a felület nyugodt és mozdulatlan, semmit nem sürget."
        case .missing: "Ha hiányzik az alvás vagy a reggeli kitöltés, Atlas nem találgat: semleges marad, és megmondja, mi hiányzik. A hiányzó adat nem rossz hír."
        case .offline: "Nincs net: a felület megtartja az utolsó állapotot, amíg az érvényes, utána a napszak szerinti semleges kinézetre vált."
        }
    }

    var mood: String {
        switch self {
        case .morning: "Energikus"
        case .preWorkout: "Összeszedett"
        case .restEvening, .recovery: "Pihentető"
        case .missing, .offline: "Nyugodt"
        }
    }

    var hue: PCHue {
        switch self {
        case .morning: .food
        case .preWorkout: .load
        case .restEvening: .lavender
        case .recovery: .recovery
        case .missing, .offline: .neutral
        }
    }

    var scene: String {
        switch self {
        case .morning: "reggel"
        case .preWorkout: "terem"
        case .restEvening: "piheno"
        case .recovery: "regen"
        case .missing: "meres"
        case .offline: "nincsnet"
        }
    }

    var object: String {
        switch self {
        case .morning: "pc-obj-reggel"
        case .preWorkout: "pc-obj-edzes"
        case .restEvening, .recovery: "pc-obj-sleep"
        case .missing, .offline: "pc-obj-naplo"
        }
    }

    /// Seconds per breath of the lead card's light: lively, gentle, still.
    var motion: (label: String, period: Double?) {
        switch self {
        case .morning: ("Élénken lüktet", 2.4)
        case .preWorkout: ("Élénken lüktet", 2.8)
        case .restEvening, .missing, .offline: ("Lassan lélegzik", 5)
        case .recovery: ("Nyugalomban áll", nil)
        }
    }

    var certainty: DemoCertainty {
        switch self {
        case .morning, .restEvening, .recovery: .sure
        case .preWorkout: .medium
        case .missing, .offline: .thin
        }
    }
}

struct LivingScreen: View {
    @State private var state = LivingState.initial(.morning)
    @Environment(\.demoOpen) private var open

    var body: some View {
        DemoPage(screen: .living, state: $state) { s in
            if s == .offline { DemoOfflineLine(text: "Nincs net · az utolsó állapot 07:40-es") }
            lead(s)
            if s == .missing { missingCard } else { nextCard(s) }
            dayCard(s)
            PCAtlasNote(title: "Miért ilyen most?", text: reasons(s))
        }
    }

    private func lead(_ s: LivingState) -> some View {
        PCSceneCard(hue: s.hue, scene: s.scene, object: s.object, fallback: "sun.horizon.fill", height: 196) {
            VStack(alignment: .leading, spacing: 10) {
                Text("A felület hangulata").font(PCFont.label).foregroundStyle(PC.ink2)
                HStack(spacing: 10) {
                    BreathingLight(hue: s.hue, period: s.motion.period).frame(width: 18, height: 18)
                    Text(s.mood).font(PCFont.display(30)).foregroundStyle(PC.ink)
                }
                Text(s.motion.label).font(PCFont.body).foregroundStyle(PC.ink2)
                DemoCertaintyPill(level: s.certainty)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func nextCard(_ s: LivingState) -> some View {
        let (symbol, title, line, hue): (String, String, String, PCHue) = switch s {
        case .morning: ("checklist", "Reggeli kitöltés", "Két perc, és pontosabb lesz a napod.", .recovery)
        case .preWorkout: ("dumbbell.fill", "Felsőtest · 18:00", "48 perc múlva. A bemelegítés a terv része.", .load)
        case .restEvening: ("moon.fill", "Esti rutin", "Nyújtás és a nap lezárása lefekvés előtt.", .lavender)
        case .recovery: ("bed.double.fill", "Pihenés", "Kímélő módban nincs edzés. Ha jobban vagy, szólj.", .recovery)
        case .missing, .offline: ("clock", "Következő teendő", "Az utoljára ismert terv szerint.", .neutral)
        }
        return Button { open(title) } label: {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    DemoCardHead(symbol: symbol, title: title, status: "Ami jön", hue: hue)
                    Text(line).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .buttonStyle(PCPress())
    }

    private var missingCard: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "checklist", title: "Ami hiányzik", status: "Alvás és reggeli kitöltés", hue: .food)
                Text("Amíg nincs meg, a felület semleges marad. Ez nem rossz hír, csak nem tudom.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                PCPrimaryButton("Kitöltöm most", compact: true) {}
            }
        }
    }

    private func dayCard(_ s: LivingState) -> some View {
        let share: Double? = switch s {
        case .morning: 0.15
        case .preWorkout: 0.45
        case .restEvening: 0.9
        case .recovery: 0.3
        case .missing, .offline: nil
        }
        return PCWell {
            HStack(spacing: 16) {
                PCDial(value: share.map { $0 * 100 }, hue: .recovery, size: 64,
                       valueText: share.map { "\(Int($0 * 100))" } ?? "–", unit: share == nil ? nil : "%",
                       accessibilityName: "A mai teendőkből kész")
                VStack(alignment: .leading, spacing: 3) {
                    Text("A mai nap").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(share == nil ? "Nincs mit mérni: nem tudom, mi a mai terv." : "A tervezett teendők ennyi része van meg.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func reasons(_ s: LivingState) -> String {
        switch s {
        case .morning: "7 óra 50 percet aludtál, a szokásos sávodban, és kipihentnek mértelek."
        case .preWorkout: "A heti tervben estére edzés áll, és a heted eddig kiegyensúlyozott."
        case .restEvening: "Ma pihenőnap van a tervben, és már este van: ilyenkor a levezetés jön."
        case .recovery: "Tegnap óta kímélő módban vagy, ilyenkor minden csendesebb."
        case .missing: "Tegnap éjjelről nincs alvásadat, és ma nem töltötted ki a reggeli kérdéseket. Ennyiből nem találgatok."
        case .offline: "9:00-ig ezt az állapotot mutatom, utána a napszak szerinti kinézet jön."
        }
    }
}

/// The lead card's living light in miniature: the mood's hue breathing at the motion's pace; still when reduced motion
/// is on or the state asks for stillness.
private struct BreathingLight: View {
    let hue: PCHue
    let period: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    var body: some View {
        Circle()
            .fill(hue.strong)
            .scaleEffect(up ? 1.0 : 0.7)
            .shadow(color: hue.strong.opacity(0.8), radius: up ? 10 : 3)
            .onAppear { restart() }
            .onChange(of: period) { restart() }
            .accessibilityHidden(true)
    }

    private func restart() {
        up = false
        guard let period, !reduceMotion else { up = true; return }
        withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true)) { up = true }
    }
}
