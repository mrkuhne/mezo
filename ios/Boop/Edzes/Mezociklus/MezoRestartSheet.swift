import SwiftUI
import BoopCore
import BoopDesign

/// „Újrakezded ma az 1. héttől?" — one server step: the running one closes with its report and starts again today,
/// week 1, with every phone edit (mezo-r36n9.177, spike `MezoRestartSheetSpike`). A failure changes nothing.
struct MezoRestartSheet: View {
    let card: MezoCard
    let model: MezociklusokModel
    let hue: Hue
    let onDone: () -> Void
    let onCancel: () -> Void
    @State private var updateTemplate = false

    var body: some View {
        let stats = MezociklusokModel.restartStats(running: card)
        VKSheetFrame(tone: .terheles, eyebrow: "Mezociklus · újraindítás", title: "Újrakezded ma az 1. héttől?",
                     closable: !model.busy) {
            Text("A „\(card.title)” a mostani állapotával, minden módosításoddal együtt indul újra. A mostani futam (\(stats.week). hét \(mezoOf(stats.of))) lezárul, és zárójelentéssel megmarad a lezártak között.")
                .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            // Edzés redesign (spec 2026-11-27 §5.4, mezo-r36n9.197.4): each section a card, the structure unchanged.
            VKStatRow(statsRow(stats), hue: VK.terheles)
            ForEach(MezociklusokModel.restartDrops(running: card, upcoming: model.groups.upcoming, today: Date())) { p in
                VKNote(title: "Elmarad egy tervezett mezociklus",
                       line: "A tervezett „\(p.title)” (\(p.dateText)) ezzel elmarad: az újraindított futam az ő heteire esik.")
            }
            VKGlassCard(padding: 16) {
                Toggle(isOn: $updateTemplate) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("A sablont is frissítem").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("A későbbi indítások is a módosításaiddal jönnek").font(.footnote).foregroundStyle(VK.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(VK.terheles)
                .frame(minHeight: 44)
            }
            if let error = model.lastError {
                Text(error).font(.footnote).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            MezoButton(title: "Újraindítás ma", style: .destructive, busy: model.busy) {
                Task { if await model.restart(running: card, updateTemplate: updateTemplate) != nil { onDone() } }
            }
            .disabled(model.busy)
            MezoButton(title: "Mégse", style: .secondary, action: onCancel)
                .disabled(model.busy)
        }
        .interactiveDismissDisabled(model.busy)
    }

    /// Where he stands; the missed-workout count only when it was counted from logged data (it never is guessed).
    private func statsRow(_ s: (week: Int, of: Int, done: Int?)) -> [VKStat] {
        var out = [VKStat(value: "\(s.week)", unit: "/ \(s.of)", label: "hétnél tartasz", hot: true)]
        if let done = s.done { out.append(VKStat(value: "\(done)", label: "edzés kész")) }
        else { out.append(VKStat(value: "\(max(0, s.of - s.week))", label: "hét volt még hátra")) }
        return out
    }
}
