import SwiftUI
import BoopDesign
import BoopCore

// The Rutin wizard's motion kit (mezo-r36n9.317, spec §5a): a living hero, staggered entrances, count-up numbers,
// self-drawing charts, the info interstitials, the plan-building loader and the calibration finale.

#if DEBUG
/// Review launch: `-previewRutin wizard [-rutinStep N]` — fixtures only, nothing is sent.
struct RutinPreviewRoot: View {
    /// The sample profile the Porcelán review reads (sex, birth date, height, body fat), so its pages show real-looking
    /// numbers instead of empty rows.
    static let previewBody: TestadatokStore = {
        let raw = RawJSONClient(transport: PreviewTransport(), baseURL: URL(string: "https://preview.invalid")!, token: { "preview" })
        let store = TestadatokStore(client: TestadatokClient(raw: raw), evad: EvadPreviewFixtures.client, cache: nil)
        Task { await store.load() }
        return store
    }()
    /// `-rutinFull YES` (28b): a half-answered wizard with training and sport days set, the fixture kitchen behind the
    /// food steps, and eight recipes picked, so the later steps show a real-looking week.
    static let previewFull: RTModel = {
        var draft = RutinDraft()
        draft.gymDays = [0: 1, 1: 1, 3: 1, 4: 1]; draft.sportOn = true; draft.sportSlots = [
            EvadSportSlot(dayOfWeek: 2, time: "19:00", durationMin: 90, sport: "volleyball", kind: "training", location: "Sportcsarnok"),
            EvadSportSlot(dayOfWeek: 5, time: "10:00", durationMin: 120, sport: "volleyball", kind: "match", location: "Sportcsarnok")]
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("preview"), transport: PreviewTransport()))
        let model = RTModel(draft: draft, client: nil, body: previewBody, weights: SulyClient(raw: SulyPreview.raw), store: nil, food: food)
        if UserDefaults.standard.object(forKey: "rutinPicked") as? String != "0" {
            Task { @MainActor in await model.loadFood(); for r in model.recipes.prefix(8) where !model.isPicked(r) { model.togglePick(r) } }
        }
        return model
    }()
    var body: some View {
        PRVWizard(model: UserDefaults.standard.bool(forKey: "rutinFull") ? Self.previewFull : RTModel(client: nil, body: Self.previewBody, weights: SulyClient(raw: SulyPreview.raw), store: nil),
                  plan: PlanPreview.client,
                  videos: PlanPreview.videos, startAt: UserDefaults.standard.integer(forKey: "rutinStep"))
    }
}
#endif

// MARK: - Motion kit

/// A staggered entrance: rises and fades in, `order` × 70 ms after the page appears.
struct RTIn: ViewModifier {
    let order: Int
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on || reduceMotion ? 0 : 22)
            .scaleEffect(on || reduceMotion ? 1 : 0.97)
            .onAppear {
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.6, bounce: 0.25).delay(0.12 + Double(order) * 0.07)) { on = true }
            }
    }
}
extension View { func rtIn(_ order: Int) -> some View { modifier(RTIn(order: order)) } }

func rtNum(_ v: Double) -> String {
    let f = NumberFormatter(); f.numberStyle = .decimal; f.groupingSeparator = " "; f.maximumFractionDigits = 0
    return f.string(from: NSNumber(value: v.rounded())) ?? "\(Int(v))"
}

