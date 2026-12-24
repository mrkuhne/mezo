import SwiftUI
import BoopCore
import BoopDesign

// The shared waiting tile's bridge (mezo-r36n9.526): the server's or the phone's `WaitProgress` → the kit's
// `PCWaitTile` / `PCWaitLine`. A place that waits draws one of these in the slot of its future result; it never
// writes its own „még tanulom…" line.

extension PCWaitCount {
    init(_ c: WaitProgress.Count) {
        self.init(have: c.have, need: c.need, unit: waitUnitWord(c.unit))
    }
}

extension PCWaitTile.State {
    init(_ w: WaitProgress) {
        switch w.state {
        case .collecting: self = .collecting(w.counts.map(PCWaitCount.init))
        case .noFinding: self = .noFinding
        }
    }
}

extension PCWaitTile {
    /// The slot-size tile from a wait as it arrived.
    init(symbol: String, hue: PCHue, title: String, wait: WaitProgress, sentence: String) {
        self.init(symbol: symbol, hue: hue, title: title, state: .init(wait), sentence: sentence)
    }
}

extension PCWaitLine {
    /// The inline size (inside a card that already has its own title).
    init(_ wait: WaitProgress, sentence: String? = nil, hue: PCHue, stacked: Bool = false) {
        self.init(wait.counts.map(PCWaitCount.init), sentence: sentence, hue: hue, stacked: stacked)
    }
}

/// The small „új" mark's memory for the signed-in user (which waiting places were seen waiting).
@MainActor enum PNewMarks {
    static var store: NewMarkStore { NewMarkStore(userKey: ReminderHub.userKey ?? "anon") }
}

#if DEBUG
/// `-previewWait YES` (+ `-porcelan YES`): every state of the waiting tile on one page, for stills and the
/// largest-text / narrow-width / light-look checks. Invented counts.
struct PWaitGallery: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Várakozó hely")
                PCWaitTile(symbol: "flame.fill", hue: .load, title: "Heti terhelés",
                           wait: .collecting(have: 4, need: 6, .trainingDay),
                           sentence: "Hat edzésnap után össze tudom vetni a heteidet.")
                PCWaitTile(symbol: "moon.zzz.fill", hue: .lavender, title: "Alvás és étel",
                           wait: WaitProgress(state: .collecting, counts: [
                               .init(have: 3, need: 5, unit: .shortNight), .init(have: 10, need: 10, unit: .otherNight),
                           ]), sentence: "Figyelem, másképp eszel-e egy rövid éjszaka után.")
                PCWaitTile(symbol: "calendar", hue: .sky, title: "A terhelhetőséged",
                           wait: WaitProgress(state: .collecting, counts: [
                               .init(have: 9, need: 14, unit: .day), .init(have: 2, need: 5, unit: .closedDay),
                           ]), sentence: "Utána a saját napjaidhoz mérem, mennyi fér egy napodba.")
                PCWaitTile(symbol: "heart.fill", hue: .recovery, title: "Pulzus",
                           wait: .collecting(have: 21, need: 30, .measurement),
                           sentence: "Harminc mérés után látom, mi a szokásos nálad.")
                PCWaitTile(symbol: "moon.zzz.fill", hue: .lavender, title: "Alvás és étel", wait: WaitProgress(state: .noFinding, counts: []),
                           sentence: "")
                PCGroupHead("Egy kártyán belül")
                PCWell(padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Az elmúlt 7 nap").font(PCFont.tile).foregroundStyle(PC.ink)
                        PCWaitLine(WaitProgress.collecting(have: 4, need: 6, .trainingDay), sentence: "Utána a szokásos hetedhez mérem.",
                                   hue: .load)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                PCWell(padding: 14) {
                    PCWaitLine(WaitProgress.collecting(have: 2, need: 7, .night), hue: .recovery, stacked: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                PCGroupHead("Megérkezett")
                HStack(spacing: 8) {
                    Text("Heti terhelés").font(PCFont.tile).foregroundStyle(PC.ink)
                    PCNewMark()
                }
            }
            .padding(PC.gap)
        }
        .background(PC.ground.ignoresSafeArea())
    }
}
#endif

/// One waiting place's memory: it remembers that he saw the place waiting, tells the ready card to wear the „új"
/// mark the first time, and takes the mark off once the card was looked at. `waiting` nil = not known yet.
private struct PNewMarkTracker: ViewModifier {
    let place: String
    let waiting: Bool?
    @Binding var isNew: Bool

    func body(content: Content) -> some View {
        content
            .onAppear { sync() }
            .onChange(of: waiting) { _, _ in sync() }
            .onDisappear { if waiting == false { PNewMarks.store.seen(place) } }
    }

    private func sync() {
        switch waiting {
        case true?: PNewMarks.store.sawWaiting(place); isNew = false
        case false?: isNew = PNewMarks.store.isNew(place)
        case nil: break
        }
    }
}

extension View {
    func pNewMark(_ place: String, waiting: Bool?, isNew: Binding<Bool>) -> some View {
        modifier(PNewMarkTracker(place: place, waiting: waiting, isNew: isNew))
    }
}
