import SwiftUI
import BoopCore
import BoopDesign

/// **One credit pack in Porcelán** (`CreditPackSheet`'s content, `mezo-r36n9.421.24`): what it is, the balance now
/// and after, and the one button with the App Store price. Buying goes through the same `StorePurchaser`.
struct PCreditPackSheet: View {
    let overview: CreditOverview
    let purchaser: StorePurchaser
    @Environment(\.dismiss) private var dismiss

    static let height: CGFloat = 350

    var body: some View {
        let pack = overview.packTenths
        PCSheetPage("\(KeretemRules.packAmount(pack)) kredit", onClose: { dismiss() }) {
            Text("Egyszeri vásárlás. A kredit nem jár le, és mindenre jó, ami kreditbe kerül.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            PKreditBeforeAfter(before: overview.balanceTenths, after: overview.balanceTenths + pack,
                               spoken: "Egyenleg utána: \(creditText(overview.balanceTenths + pack)) kredit")
            PCPrimaryButton(purchaser.busy == StorePurchaser.pack ? "Egy pillanat…"
                            : "Megveszem · \(KeretemRules.packPrice(purchaser: purchaser))") {
                Task { if await purchaser.buy(StorePurchaser.pack) { dismiss() } }
            }
            .disabled(purchaser.busy != nil)
            .padding(.top, 4)
        }
        .task { await purchaser.load() }
    }
}

/// **The unlock moment in Porcelán** (`CreditUnlockSheet`'s content, `mezo-r36n9.421.24`): „Ez 1,0 kredit”, why, the
/// balance now and after, one button. With too little credit the button becomes „Kredit vásárlása” (until selling is
/// live, the calm „hamarosan” line instead), exactly as in the old sheet.
struct PCreditUnlockSheet: View {
    let denial: CreditDenial
    let storeEnabled: Bool
    let what: String
    let why: String
    let onUnlock: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(StorePurchaser.self) private var purchaser: StorePurchaser?
    @Environment(CreditStore.self) private var credit: CreditStore?
    @State private var buyingPack = false

    static let height: CGFloat = 370

    var body: some View {
        PCSheetPage("Ez \(creditText(denial.priceTenths)) kredit", onClose: { dismiss() }) {
            Text(why).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            PKreditBeforeAfter(before: denial.balanceTenths, after: denial.balanceTenths - denial.priceTenths,
                               short: denial.needsCredit,
                               spoken: denial.needsCredit
                                   ? "Most \(creditText(denial.balanceTenths)) kredited van, ez nem elég"
                                   : "Egyenleg utána: \(creditText(denial.balanceTenths - denial.priceTenths)) kredit")
            if denial.needsCredit && !storeEnabled {
                PCSheetNote("Kreditet venni hamarosan itt lehet. Addig a megtervezett napod hoz egy keveset.")
            } else {
                PCPrimaryButton(denial.needsCredit ? "Kredit vásárlása" : what) {
                    if denial.needsCredit, purchaser != nil, credit?.overview != nil { buyingPack = true }
                    else { onUnlock(); dismiss() }
                }
                .padding(.top, 4)
            }
        }
        .sheet(isPresented: $buyingPack, onDismiss: { dismiss() }) {
            if let purchaser, let o = credit?.overview {
                PCreditPackSheet(overview: o, purchaser: purchaser).pcSheetStyle([.height(PCreditPackSheet.height), .large])
            }
        }
    }
}
