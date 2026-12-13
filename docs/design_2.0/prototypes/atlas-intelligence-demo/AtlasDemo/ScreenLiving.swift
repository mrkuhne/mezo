import SwiftUI
import BoopDesign

// Élő felület (contract §3.2 AtlasLivingState): the server says the time of day, recovery, load, energy, what is next and
// how sure it is; the app turns that into the page's mood (the hero's light) and motion (how much it breathes). Never a
// raw state word on screen. Example data invented.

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
        case .morning: "Jól aludtál és kipihent vagy: a felület meleg, élénk hangulatba vált, és a nap első teendőjét emeli ki."
        case .preWorkout: "Egy órán belül edzés jön: a felület összeszedett lesz, és az edzés kerül előre."
        case .restEvening: "Pihenőnap este: lecsendesedik a felület, alig mozog, és a lefekvés előtti rutin jön előre."
        case .recovery: "Kímélő módban (betegség, sérülés) a felület nyugodt és mozdulatlan; nem sürget semmit."
        case .missing: "Ha hiányzik az alvás vagy a reggeli kitöltés, az Atlas nem találgat: semleges marad, és szól, mi hiányzik. A hiányzó adat nem rossz hír."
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

    var tone: VKHeroTone {
        switch self {
        case .morning: .terheles
        case .preWorkout: .ma
        case .restEvening: .alvas
        case .recovery: .regeneracio
        case .missing, .offline: .nodata
        }
    }

    /// The orb's light: the mood's own hue.
    var glow: Color {
        switch self {
        case .morning: VK.terheles2
        case .preWorkout: VK.terheles
        case .restEvening: VK.alvas2
        case .recovery: VK.regen2
        case .missing, .offline: VK.ink3
        }
    }

    /// Breaths per minute of the hero glow: lively, gentle, still.
    var motion: (label: String, period: Double?) {
        switch self {
        case .morning: ("Élénk", 2.4)
        case .preWorkout: ("Élénk", 2.8)
        case .restEvening, .missing, .offline: ("Lágy", 5)
        case .recovery: ("Mozdulatlan", nil)
        }
    }
}

struct LivingScreen: View {
    @State private var state = LivingState.initial(.morning)

    var body: some View {
        DemoPage(screen: .living, state: $state, tone: state.tone) { s in
            if s == .offline { DemoOfflineLine(text: "Nincs internet · az utolsó állapot 07:40-es") }
            moodCard(s)
            dayCard(s)
            if s == .missing { missingCard } else { nextCard(s) }
            whyCard(s)
        }
    }

    private func moodCard(_ s: LivingState) -> some View {
        VKCard {
            VStack(alignment: .leading, spacing: 14) {
                VKCardHead(icon: "sun.horizon", title: "Így érzi most a felület", arrow: false)
                HStack(spacing: 16) {
                    BreathingOrb(tone: s.tone, glow: s.glow, period: s.motion.period).frame(width: 84, height: 84)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(s.mood).font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                        Text("Mozgás: \(s.motion.label)").font(.subheadline).foregroundStyle(VK.ink2)
                        if s == .missing || s == .offline { UncertaintyChip(level: .insufficient) }
                        else if s == .preWorkout { UncertaintyChip(level: .moderate) }
                        else { UncertaintyChip(level: .low) }
                    }
                }
            }
        }
    }

    private func dayCard(_ s: LivingState) -> some View {
        let share: Double = switch s {
        case .morning: 0.15
        case .preWorkout: 0.45
        case .restEvening: 0.9
        case .recovery: 0.3
        case .missing, .offline: 0
        }
        return VKCard {
            VStack(alignment: .leading, spacing: 10) {
                VKCardHead(icon: "chart.bar.fill", title: "A mai nap", trailing: share == 0 ? "nincs mit mérni" : "\(Int(share * 100)) % kész", arrow: false)
                VKTickBar(fraction: share, hue: VK.terheles2)
                Text(share == 0 ? "Ma nincs tervezett teendő, ezért nincs mit kipipálni." : "A tervezett teendők ennyi része van meg.")
                    .font(.footnote).foregroundStyle(VK.ink2)
            }
        }
    }

    private func nextCard(_ s: LivingState) -> some View {
        let (icon, title, line): (String, String, String) = switch s {
        case .morning: ("checklist", "Reggeli kitöltés", "Most érdemes: két perc, és pontosabb lesz a napod.")
        case .preWorkout: ("figure.strengthtraining.traditional", "Felsőtest edzés · 18:00", "48 perc múlva. A bemelegítés a terv része.")
        case .restEvening: ("moon.stars", "Esti rutin", "Lefekvés előtti nyújtás és a nap lezárása.")
        case .recovery: ("bed.double", "Pihenés", "Kímélő módban nincs edzés. Ha jobban vagy, szólj.")
        case .missing, .offline: ("clock", "Következő teendő", "Az utoljára ismert terv szerint.")
        }
        return VKCard {
            VStack(alignment: .leading, spacing: 8) {
                VKCardHead(icon: icon, title: "Ami jön", arrow: false)
                Text(title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var missingCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 10) {
                VKCardHead(icon: "questionmark.circle", title: "Ami hiányzik", arrow: false)
                Text("A tegnap éjszakai alvás és a reggeli kitöltés.").font(.subheadline).foregroundStyle(VK.ink)
                Text("Amíg nincs meg, a felület semleges marad. Ez nem rossz hír, csak nem tudom.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Kitöltöm most", primary: true, height: 46) {}.vkHug()
            }
        }
    }

    private func whyCard(_ s: LivingState) -> some View {
        let reasons: [String] = switch s {
        case .morning: ["Alvás: 7 óra 50 perc, a szokásos sávodban (például)", "Regeneráció: kipihent", "Reggel 07:40"]
        case .preWorkout: ["Edzés 18:00-kor a heti tervben", "Terhelés: kiegyensúlyozott hét", "Délután 17:12"]
        case .restEvening: ["Pihenőnap a tervben", "Este 21:30 — levezetés"]
        case .recovery: ["Kímélő mód bekapcsolva tegnap óta", "Ilyenkor minden csendesebb"]
        case .missing: ["Nincs alvásadat tegnap éjjelről", "Nincs reggeli kitöltés", "Bizonyosság: alacsony, ezért semleges"]
        case .offline: ["Az utolsó letöltött állapot 07:40-es", "Érvényes 09:00-ig, utána a napszak szerinti kinézet"]
        }
        return BlockCard(title: "Miért ilyen most?", icon: "questionmark.bubble") {
            SourcesBlock(items: reasons)
        }
    }
}

/// The hero's living light in miniature: the page tone's colours breathing at the motion's pace; still when reduced motion
/// is on or the state asks for stillness.
private struct BreathingOrb: View {
    let tone: VKHeroTone
    let glow: Color
    let period: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    var body: some View {
        let colors = tone.colors
        Circle()
            .fill(RadialGradient(colors: [glow, glow.opacity(0.55), colors[7]], center: .init(x: 0.42, y: 0.38), startRadius: 2, endRadius: 46))
            .overlay(Circle().strokeBorder(VK.hairline, lineWidth: 1))
            .scaleEffect(up ? 1.0 : 0.9)
            .shadow(color: glow.opacity(0.55), radius: up ? 18 : 6)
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
