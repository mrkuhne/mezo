import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.458 spec §5.4 — the unlock moment: „Ez 1,0 kredit”, the balance after, one button. With too little
/// credit the button becomes „Kredit vásárlása” (until selling is live, a calm „hamarosan” line instead).
struct CreditUnlockSheet: View {
    let denial: CreditDenial
    let storeEnabled: Bool
    let what: String
    let why: String
    let onUnlock: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(StorePurchaser.self) private var purchaser: StorePurchaser?
    @Environment(CreditStore.self) private var credit: CreditStore?
    @State private var buyingPack = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                VKCreditGlyph(size: 26)
                Text("Ez \(creditText(denial.priceTenths)) kredit").font(.nkSerif(28)).foregroundStyle(VK.fg)
                Spacer()
                NKCloseButton { dismiss() }
            }
            Text(why).nkFont(16).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("Egyenleg utána").nkFont(15).foregroundStyle(VK.ink2)
                Spacer()
                Text(creditText(denial.balanceTenths)).font(.nkNumber(18)).foregroundStyle(VK.ink3).strikethrough()
                Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                    .accessibilityHidden(true)
                Text(creditText(denial.balanceTenths - denial.priceTenths)).font(.nkNumber(22))
                    .foregroundStyle(denial.needsCredit ? VK.ink3 : VK.fg)
            }
            .monospacedDigit()
            .padding(14).nkGlass(18)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(denial.needsCredit
                ? "Most \(creditText(denial.balanceTenths)) kredited van, ez nem elég"
                : "Egyenleg utána: \(creditText(denial.balanceTenths - denial.priceTenths)) kredit")
            if denial.needsCredit && !storeEnabled {
                Text("Kreditet venni hamarosan itt lehet. Addig a megtervezett napod hoz egy keveset.")
                    .nkFont(15).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
                NKPill(denial.needsCredit ? "Kredit vásárlása" : what) {
                    if denial.needsCredit, purchaser != nil, credit?.overview != nil { buyingPack = true }
                    else { onUnlock(); dismiss() }
                }
            }
        }
        .padding(22)
        .background(NKGround(hue: .forma).ignoresSafeArea())
        .vkScheme()
        .sheet(isPresented: $buyingPack, onDismiss: { dismiss() }) {
            if let purchaser, let o = credit?.overview {
                CreditPackSheet(overview: o, purchaser: purchaser).presentationDetents([.height(340)])
            }
        }
    }
}
