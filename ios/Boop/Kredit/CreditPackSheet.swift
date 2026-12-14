import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.458 — one credit pack: what it is, the App Store price, the balance after, one button.
struct CreditPackSheet: View {
    let overview: CreditOverview
    let purchaser: StorePurchaser
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let pack = overview.packTenths
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                VKCreditGlyph(size: 26)
                Text("\(pack % 10 == 0 ? "\(pack / 10)" : creditText(pack)) kredit").font(.nkSerif(28)).foregroundStyle(VK.fg)
                Spacer()
                NKCloseButton { dismiss() }
            }
            Text("Egyszeri vásárlás. A kredit nem jár le, és mindenre jó, ami kreditbe kerül.")
                .nkFont(16).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("Egyenleg utána").nkFont(15).foregroundStyle(VK.ink2)
                Spacer()
                Text(creditText(overview.balanceTenths)).font(.nkNumber(18)).foregroundStyle(VK.ink3)
                Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                    .accessibilityHidden(true)
                Text(creditText(overview.balanceTenths + pack)).font(.nkNumber(22)).foregroundStyle(VK.fg)
            }
            .monospacedDigit()
            .padding(14).nkGlass(18)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Egyenleg utána: \(creditText(overview.balanceTenths + pack)) kredit")
            NKPill(purchaser.busy == StorePurchaser.pack ? "Egy pillanat…"
                   : "Megveszem · \(purchaser.product(StorePurchaser.pack)?.displayPrice ?? "1 990 Ft")") {
                Task { if await purchaser.buy(StorePurchaser.pack) { dismiss() } }
            }
            .disabled(purchaser.busy != nil)
        }
        .padding(22)
        .background(NKGround(hue: .forma).ignoresSafeArea())
        .vkScheme()
        .task { await purchaser.load() }
    }
}
