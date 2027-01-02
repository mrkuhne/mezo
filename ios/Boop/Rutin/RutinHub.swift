import SwiftUI
import BoopCore
import BoopDesign

/// One wizard launch: a fresh, a half-done or a modify draft.
struct RutinLaunch: Identifiable {
    let id = UUID()
    let draft: RutinDraft
    /// The page to open on (the summary when modifying); nil = where the draft left off.
    var startAt: Int? = nil
}

/// Where the Rutin lives in the app (mezo-r36n9.317): the half-done wizard on disk, how to build the wizard's model,
/// and closing a running Rutin. The season itself is `EvadStore`'s.
@MainActor @Observable final class RutinHub {
    private(set) var saved: RutinDraft?
    @ObservationIgnored let drafts: RutinDraftStore?
    @ObservationIgnored let evad: EvadClient?
    @ObservationIgnored private let make: @MainActor (RutinDraft) -> RTModel

    init(drafts: RutinDraftStore?, evad: EvadClient?, make: @escaping @MainActor (RutinDraft) -> RTModel) {
        self.drafts = drafts; self.evad = evad; self.make = make
        saved = drafts?.load()
    }

    func reload() { saved = drafts?.load() }
    func model(_ draft: RutinDraft) -> RTModel { make(draft) }

    /// A new Rutin, or the half-done one.
    func startLaunch() -> RutinLaunch { RutinLaunch(draft: saved ?? RutinDraft()) }
    /// „Módosítás": the running Rutin in the wizard, opened on the summary.
    func modifyLaunch(_ season: EvadSeason) -> RutinLaunch {
        if let saved, saved.seasonId == season.id { return RutinLaunch(draft: saved) }
        return RutinLaunch(draft: RutinDraft(modifying: season.draft, seasonId: season.id, alternates: season.blockAlternates == true), startAt: RutinStep.flow.firstIndex(of: .jovahagy))
    }

    /// Boop's draft from the chat takes the half-done one's place (he was asked first when there was one).
    func chatLaunch(_ draft: RutinDraft) -> RutinLaunch {
        drafts?.save(draft)
        reload()
        return RutinLaunch(draft: draft, startAt: RutinStep.flow.firstIndex(of: .jovahagy))
    }

    func close(_ season: EvadSeason) async throws(PlanFetchError) {
        guard let evad else { throw .offline }
        _ = try await evad.close(id: season.id)
    }

    static func today(_ now: Date = Date()) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: now)
    }
    static func day(_ wire: String) -> String {
        let p = DateFormatter(); p.locale = Locale(identifier: "en_US_POSIX"); p.dateFormat = "yyyy-MM-dd"
        guard let d = p.date(from: wire) else { return wire }
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMM d."
        return f.string(from: d)
    }
}

/// The wizard as a full-screen page, wired to the app.
struct RutinWizardCover: View {
    let launch: RutinLaunch
    let hub: RutinHub
    var finished: () -> Void = {}
    @Environment(\.planClient) private var plan
    @Environment(EvadStore.self) private var evad: EvadStore?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Group {
            if let plan = plan.orPreview {
                let close = { hub.reload(); dismiss() }
                let done = {
                    hub.reload()
                    Task { await evad?.load(force: true) }
                    finished()
                    dismiss()
                }
                // the one door every caller goes through (Átépítés 28, 28b)
                PRVWizard(model: hub.model(launch.draft), plan: plan, startAt: launch.startAt, close: close, done: done)
            }
        }
        .vkScheme()
    }
}

// MARK: - Ma card

// MARK: - Rutin page

enum RutinPage {

    static func pace(_ status: String) -> String {
        switch status {
        case "on_course", "in_band": "Tempóban vagy"
        case "slower": "Lassabban halad a tervezettnél"
        case "faster": "Gyorsabban halad a tervezettnél"
        case "out_of_band": "Kiléptél a sávodból"
        default: "Még kevés a mérés a tempóhoz"
        }
    }

}
