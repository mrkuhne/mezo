import SwiftUI
import BoopCore
import BoopDesign

/// The zárójelentés as graphics (mezo-r36n9.177, spike `MezoReportSpike`): the frozen report the server wrote at the
/// close — planned against done per week, the adherence ring, strength up and down, his own words and Boop's, which
/// it polls for while Boop is still writing (stopped when the page goes).
struct MezoReportPage: View {
    let blockId: String
    let hue: Hue
    let onBack: () -> Void
    @State var model: MezoReportModel

    init(blockId: String, plan: PlanClient, hue: Hue, onBack: @escaping () -> Void) {
        self.blockId = blockId
        self.hue = hue
        self.onBack = onBack
        _model = State(initialValue: MezoReportModel(client: plan))
    }

    @ViewBuilder private var face: some View {
        porcelainFace
    }

    var body: some View {
        face
        .task { await model.load(blockId: blockId) }
        .onDisappear { model.stop() }
    }

}

/// One week of the report: the working sets planned and done, summed over the muscles.
struct MezoReportWeek: Identifiable, Equatable {
    let week: Int, planned: Int, actual: Int
    var id: Int { week }
}

/// Σ planned vs Σ actual per week from the report's per-muscle arcs; empty when the report carries no volume.
func mezoReportWeeks(_ r: WireReport) -> [MezoReportWeek] {
    var planned: [Int: Int] = [:], actual: [Int: Int] = [:]
    for m in r.volume?.muscles ?? [] {
        for w in m.weeks ?? [] {
            planned[w.week, default: 0] += w.planned ?? 0
            actual[w.week, default: 0] += w.actual ?? 0
        }
    }
    return Set(planned.keys).union(actual.keys).sorted().map { MezoReportWeek(week: $0, planned: planned[$0] ?? 0, actual: actual[$0] ?? 0) }
}

