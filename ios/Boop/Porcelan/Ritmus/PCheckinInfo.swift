import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — the payoff's info (the old `CheckinInfoPager`'s three cards, same content and actions), as one
/// group each instead of a pager: *Amit most kiszámoltunk* and *Atlas tanul rólad* are readings (pressed-in wells),
/// *Javaslat* asks for a choice (a raised tile with its two buttons). Only real figures; an empty one is not there.
struct PCheckinInfo: View {
    let cards: [CheckinSummaryModel.InfoCard]
    let choosing: Bool
    let deciding: Set<String>
    let chooseLighter: (Bool) -> Void
    let acceptProposal: (KapacitasProposal) -> Void
    let declineProposal: (KapacitasProposal) -> Void

    var body: some View {
        VStack(spacing: PC.gap) {
            ForEach(cards) { card in
                switch card {
                case .computed(let rows): computed(rows)
                case .learning(let l): learning(l)
                case .suggestion(let s): suggestion(s)
                }
            }
        }
    }

    private func head(_ title: String) -> some View {
        Text(title.uppercased()).font(PCFont.label).tracking(1.4).foregroundStyle(PC.ink2)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Amit most kiszámoltunk

    private func computed(_ rows: [CheckinSummaryModel.StatRow]) -> some View {
        PCWell(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                head("Amit most kiszámoltunk")
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                    if i > 0 { Rectangle().fill(PC.hairline).frame(height: 1) }
                    HStack(spacing: 12) {
                        Capsule().fill(Self.hue(row.tone).strong).frame(width: 5, height: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            Text(row.note).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Text(row.value).font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(Self.hue(row.tone).text)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// Another area's figure wears that area's hue (Terhelés rose, Regeneráció teal); a check-in item is Ma's teal.
    static func hue(_ tone: CheckinSummaryModel.StatRow.Tone) -> PCHue {
        switch tone {
        case .terheles: .load
        case .forma, .item: .recovery
        }
    }

    // MARK: - Atlas tanul rólad

    private func learning(_ l: LearningCard) -> some View {
        PCWell(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                head("Atlas tanul rólad")
                Text(l.title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                PCBar(fraction: Double(l.done) / Double(max(1, l.needed)), hue: .recovery, height: 10)
                    .accessibilityHidden(true)
                HStack(alignment: .firstTextBaseline) {
                    Text("\(l.done) / \(l.needed) nap").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Spacer(minLength: 8)
                    Text("Még \(l.needed - l.done) nap, és megmondom.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: - Javaslat

    @ViewBuilder private func suggestion(_ s: CheckinSuggestion) -> some View {
        PCTile(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                head("Javaslat")
                switch s {
                case .lighten(let reasons):
                    Text("Könnyebb edzés ma").font(PCFont.tile).foregroundStyle(PC.ink)
                    Text(CheckinInfoPager.lightenWhy(reasons)).font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        PCSecondaryButton("Marad") { chooseLighter(false) }
                        PCSecondaryButton("Kérem", symbol: "checkmark") { chooseLighter(true) }
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 4)
                    .disabled(choosing)
                case .capacity(let p):
                    Text(p.title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Text(p.why.first ?? p.move).font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        PCSecondaryButton("Hagyjuk") { declineProposal(p) }
                        PCSecondaryButton(p.isCalendarTodo ? "Felírom" : "Jóváhagyom", symbol: "checkmark") { acceptProposal(p) }
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 4)
                    .disabled(deciding.contains(p.id))
                }
            }
        }
    }
}
