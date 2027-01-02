import SwiftUI
import BoopCore
import BoopDesign

/// The sleeps of the day (`mezo-r36n9.618`, owner, 2027-01-02: „külön jelölöm, nem rontja az átlagot"): a card of their
/// own, which says that the nights are counted without them. Nothing stands here in a fortnight without one.
struct PAlvasNappalCard: View {
    let sleeps: [DaytimeSleep]
    let today: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let (rows, count) = PAlvasText.naps(sleeps, today: today)
        if !rows.isEmpty {
            let head = PAlvasText.napsHead(rows)
            PCCalmCard(head.title, icon: head.icon, hue: .sleep, status: "Az éjszakáid átlagába nem számít bele.",
                       quiet: true, pressed: true, inset: true) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(rows) { s in
                        row(s).padding(.top, 12).padding(.bottom, s.id == rows.last?.id && count == rows.count ? 0 : 12)
                            .overlay(alignment: .top) { Rectangle().fill(PC.hairline).frame(height: 1) }
                    }
                    if count > rows.count {
                        Text("Az elmúlt két hétben összesen \(count) ilyen alvásod volt.")
                            .font(.subheadline).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func row(_ s: DaytimeSleep) -> some View {
        let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return line {
            VStack(alignment: .leading, spacing: 3) {
                Text(PAlvasText.napDay(s.date, today: today)).font(PCCalm.says).foregroundStyle(PC.ink)
                Text(PAlvasText.napTimes(s)).font(.subheadline).foregroundStyle(PC.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(PAlvasText.length(s.totalMin)).font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}
