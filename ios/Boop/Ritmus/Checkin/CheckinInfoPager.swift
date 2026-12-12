import SwiftUI
import BoopCore
import BoopDesign

/// The summary's info cards (mezo-r36n9.340 spec §5.4, §5.7) in the same peeking pager as the charts, dots under it:
/// *Amit most kiszámoltunk* · *Boop tanul rólad* · *Javaslat*. Only real figures; an empty card is not there.
struct CheckinInfoPager: View {
    let cards: [CheckinSummaryModel.InfoCard]
    let choosing: Bool
    let deciding: Set<String>
    let chooseLighter: (Bool) -> Void
    let acceptProposal: (KapacitasProposal) -> Void
    let declineProposal: (KapacitasProposal) -> Void
    @State private var page: String?

    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 12) {
                    ForEach(cards) { card in
                        content(card)
                            .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background { VKCardBackground() }
                            .containerRelativeFrame(.horizontal) { w, _ in w * 0.84 }
                            .scrollTransition(.interactive, axis: .horizontal) { c, phase in
                                c.opacity(phase.isIdentity ? 1 : 0.4).scaleEffect(phase.isIdentity ? 1 : 0.94)
                            }
                            .id(card.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 32, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .frame(minHeight: 250)
            if cards.count > 1 {
                HStack(spacing: 6) {
                    ForEach(cards) { card in
                        let on = card.id == (page ?? cards.first?.id)
                        Capsule().fill(on ? VK.ink : VK.ink3).frame(width: on ? 20 : 7, height: 7)
                    }
                }
                .animation(.easeInOut(duration: 0.25), value: page)
                .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder private func content(_ card: CheckinSummaryModel.InfoCard) -> some View {
        switch card {
        case .computed(let rows): computed(rows)
        case .learning(let l): learning(l)
        case .suggestion(let s): suggestion(s)
        }
    }

    private func head(_ title: String) -> some View {
        Text(title.uppercased()).font(.caption.weight(.semibold)).tracking(1.2).foregroundStyle(VK.ink2)
            .accessibilityAddTraits(.isHeader)
    }

    private func computed(_ rows: [CheckinSummaryModel.StatRow]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            head("Amit most kiszámoltunk")
            ForEach(rows) { row in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 3).fill(color(row.tone)).frame(width: 5, height: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        Text(row.note).font(.caption).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Text(row.value).font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(color(row.tone))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func color(_ tone: CheckinSummaryModel.StatRow.Tone) -> Color {
        switch tone {
        case .terheles: VK.terheles
        case .forma: VK.regen
        case .item(let key): CheckinPalette.look(key).strong
        }
    }

    private func learning(_ l: LearningCard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            head("Atlas tanul rólad")
            Text(l.title).font(.title3.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(LinearGradient(colors: [VK.alvas2, VK.alvas], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * CGFloat(l.done) / CGFloat(max(1, l.needed)))
                }
            }
            .frame(height: 12)
            .accessibilityHidden(true)
            Text("\(l.done) / \(l.needed) nap").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            Text("Még \(l.needed - l.done) nap, és megmondom.").font(.subheadline).foregroundStyle(VK.ink2)
        }
    }

    private static let reasonWords: [String: String] = [
        "rested": "kipihentséget", "soreness": "izomlázat", "energy": "energiát", "body": "fizikai fáradtságot",
        "stress": "feszültséget", "mood": "hangulatot", "mental": "fejtisztaságot", "pain": "fájdalmat",
    ]

    @ViewBuilder private func suggestion(_ s: CheckinSuggestion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            head("Javaslat")
            switch s {
            case .lighten(let reasons):
                Text("Könnyebb edzés ma").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                Text(Self.lightenWhy(reasons)).font(.subheadline).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    VKButton("Marad", primary: false) { chooseLighter(false) }.frame(width: 110)
                    VKButton("Kérem") { chooseLighter(true) }
                }
                .disabled(choosing)
            case .capacity(let p):
                Text(p.title).font(.title3.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                Text(p.why.first ?? p.move).font(.subheadline).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    VKButton("Hagyjuk", primary: false) { declineProposal(p) }.frame(width: 110)
                    VKButton(p.isCalendarTodo ? "Felírom" : "Jóváhagyom") { acceptProposal(p) }
                }
                .disabled(deciding.contains(p.id))
            }
        }
    }

    /// „Reggel 3-as kipihentséget és 6-os izomlázat jeleztél: ma kevesebb sorozattal venném."
    static func lightenWhy(_ reasons: [ReadinessLite.Reason]) -> String {
        let parts = reasons.compactMap { r in reasonWords[r.item].map { "\(CheckinMood.numbered(r.value)) \($0)" } }
        guard !parts.isEmpty else { return "A mai válaszaid alapján könnyebbre venném a mai edzést." }
        let list = parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " és " + parts.last!
        return "Reggel \(list) jeleztél: ma könnyebbre venném az edzést."
    }
}
