import SwiftUI
import BoopCore
import BoopDesign

// MARK: - 4. Atlas: who the companion is, and the offer of the full Rutin

/// 17 · „Szia, Atlas vagyok." What it sees, what it remembers, what it never does on its own. „Tovább" asks for the
/// notifications (the morning message is the reason, said on this page).
struct PIAtlasPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage(nil, mark: m.mark, onBack: m.backAction) {
            VStack(spacing: 14) {
                PCAtlasMark(size: 88).padding(.top, 6)
                Text("Szia, Atlas vagyok.").font(PCFont.display(31, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                    .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                Text("Mesterséges intelligencia vagyok, nem ember.").font(PCFont.body).foregroundStyle(PC.ink2)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 18) {
                PIFactRow(symbol: "chart.bar.fill", title: "Ezt látom", line: "Amit rögzítesz, az Egészség adatait és a naptárad.")
                PIFactRow(symbol: "brain.fill", title: "Erre emlékszem",
                          line: "Amit elmondasz magadról. Bármikor megnézheted és törölheted.")
                PIFactRow(symbol: "lock.fill", title: "Te döntesz", line: "Semmit nem változtatok a koppintásod nélkül.")
            }
            PCAtlasNote(text: "Holnap reggel jelentkezem az első üzenetemmel.")
            Text("Nem orvosi eszköz.").font(PCFont.footnote).foregroundStyle(PC.ink3).frame(maxWidth: .infinity)
        } foot: {
            PCStepFoot("Tovább", busy: m.busy) { Task { await m.meetAtlas() } }
        }
    }
}

/// 18 · „Építsük fel a teljes terved?" The full Rutin now, or later from the Ma page.
struct PIRutinPage: View {
    @Bindable var m: IndulasModel
    /// Opens the existing Rutin wizard; nil in the replay (the page then only ends the flow).
    var onBuild: (() -> Void)?
    var body: some View {
        PCStepPage("Építsük fel a teljes terved?", why: "Kb. 10 perc. Amit eddig megadtál, azt nem kérdezem újra.", scene: "tervez",
                   mark: m.mark, onBack: m.backAction) {
            VStack(alignment: .leading, spacing: 18) {
                PIFactRow(symbol: "dumbbell.fill", title: "Edzés", line: "A heted beosztása a célodhoz.")
                PIFactRow(symbol: "fork.knife", title: "Étkezés", line: "A napi kereted étkezésekre bontva.")
                PIFactRow(symbol: "moon.fill", title: "Alvás", line: "A lefekvés és az ébredés ritmusa.")
            }
        } foot: {
            // after the wizard has run, the main button ends the run (a failed final mark is retried from here)
            PCStepFoot(m.rutinAction(canBuild: onBuild != nil) == .build ? "Most felépítem" : "Kész", busy: m.busy, problem: m.problem,
                       quiet: m.rutinOpened ? nil : "Később", onQuiet: { Task { await m.finish() } }) {
                if m.rutinAction(canBuild: onBuild != nil) == .build, let onBuild { onBuild() } else { Task { await m.finish() } }
            }
        }
    }
}
