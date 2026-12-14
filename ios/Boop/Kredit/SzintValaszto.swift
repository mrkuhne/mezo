import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.458 spec §5.3 — the tier chooser (spike `FSzintek`): Free / Plus / Pro as a carousel of glass cards
/// (never inside a card, dots under it), what each gives before the purchase (App Store 3.1.2(c)), the real App Store
/// price, the 7-day trial on Plus while it is open, then the renewal terms, Terms of Use, Privacy and restore.
struct SzintValaszto: View {
    let overview: CreditOverview
    let purchaser: StorePurchaser
    @Environment(\.openURL) private var openURL
    /// the cards grow with the text size, so the largest Dynamic Type never clips a line
    @ScaledMetric(relativeTo: .body) private var cardHeight: CGFloat = 500

    private let hue: Hue = .forma

    private struct Card: Identifiable { let row: CreditTierRow; var id: String { row.tier } }

    var body: some View {
        NKSheetFrame(hue: hue, eyebrow: "SZINTEK", title: "Mennyi Boop kell?") {
            VStack(alignment: .leading, spacing: 22) {
                Text("A naplózás, a tervek és a grafikonok minden szinten teljesek. A szintek abban különböznek, mennyit gondolkodik veled Boop.")
                    .nkFont(15).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                NKCarousel(overview.tiers.map(Card.init), hue: hue, height: min(cardHeight, 1400), widthFraction: 0.84, initial: "PLUS") { c in
                    card(c.row)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(renewalText).nkFont(13).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 16) {
                        link("Felhasználási feltételek") { openURL(StoreLinks.terms) }
                        link("Adatkezelés") { openURL(StoreLinks.privacy) }
                    }
                    link("Vásárlások visszaállítása") { Task { await purchaser.restore() } }
                    if purchaser.failed {
                        Text("A vásárlás megtörtént, de még nem ért át hozzánk. Az app legközelebb újra elküldi.")
                            .nkFont(13).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .task { await purchaser.load() }
    }

    private var renewalText: String {
        // a price never breaks across lines
        let plus = (purchaser.product(StorePurchaser.plus)?.displayPrice ?? "6 990 Ft")
            .replacingOccurrences(of: " ", with: "\u{00A0}")
        return "Az előfizetés havonta megújul, amíg le nem mondod az App Store-ban, legalább 24 órával a megújulás előtt. A próbahét után a Plus \(plus) / hó."
    }

    private func link(_ t: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(t).nkFont(14, .semibold).foregroundStyle(VK.fg).underline().frame(minHeight: 44) }
            .buttonStyle(.plain)
    }

    private func productId(_ tier: String) -> String? {
        tier == "PLUS" ? StorePurchaser.plus : tier == "PRO" ? StorePurchaser.pro : nil
    }

    private func name(_ tier: String) -> String { tier.prefix(1) + tier.dropFirst().lowercased() }

    private func price(_ row: CreditTierRow) -> String {
        if let id = productId(row.tier), let p = purchaser.product(id) { return p.displayPrice }
        return row.priceHuf == 0 ? "0 Ft" : "\(row.priceHuf.formatted(.number.locale(Locale(identifier: "hu_HU")))) Ft"
    }

    @ViewBuilder private func card(_ row: CreditTierRow) -> some View {
        let mine = row.tier == overview.tier
        let trial = row.tier == "PLUS" && (purchaser.product(StorePurchaser.plus)?.introOffer ?? false)
        let deep = row.allowance["DEEP_ANSWER"] ?? 0
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(name(row.tier)).font(.nkSerif(30)).foregroundStyle(VK.fg)
                Spacer()
                if mine { NKTag("A tiéd") } else if trial { NKTag("7 nap ingyen") }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                // the price is always whole on screen (App Store 3.1.2), shrinking before it would cut
                Text(price(row)).font(.nkNumber(26)).foregroundStyle(VK.fg).lineLimit(1).minimumScaleFactor(0.4)
                    .layoutPriority(1)
                if row.priceHuf > 0 { Text("/ hó").nkFont(14).foregroundStyle(VK.ink3).lineLimit(1).fixedSize() }
            }
            VStack(alignment: .leading, spacing: 6) {
                NKLevelBar(level: Double(max(0, deep)) / 250, hue: hue)
                Text(deep <= 0 ? "mély válasz csak kreditből" : "\(deep) mély válasz / hó").nkFont(12).foregroundStyle(VK.ink3)
            }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(KeretemLabels.tierLines(row), id: \.self) { l in
                    HStack(alignment: .top, spacing: 9) {
                        NKGlyph("check-ink", VK.ink2, size: 15).padding(.top, 2).accessibilityHidden(true)
                        Text(l).nkFont(14.5).foregroundStyle(VK.fg).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Spacer(minLength: 0)
            if mine {
                if overview.comped {
                    Text("Ajándék \(name(row.tier)) — köszönjük, hogy az elsők között vagy.").nkFont(13).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let renews = overview.renewsOn.flatMap(creditDay) {
                    Text("Megújul \(renews)").nkFont(13).foregroundStyle(VK.ink2)
                }
            } else if let id = productId(row.tier) {
                NKPill(purchaser.busy == id ? "Egy pillanat…" : trial ? "Kipróbálom 7 napig" : "\(name(row.tier))-ra váltok") {
                    Task { await purchaser.buy(id) }
                }
                .disabled(purchaser.busy != nil)
            } else {
                Text("A Free-re váltáshoz mondd le az előfizetést az App Store-ban.").nkFont(13).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
        .nkGlass()
        .accessibilityElement(children: .contain)
    }
}

/// The two pages App Review asks to be one tap from the purchase. The privacy page is the owner's to publish
/// (plan Task 12); Apple's standard licence stands in for the terms.
enum StoreLinks {
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacy = URL(string: "https://46.225.112.172.sslip.io/adatkezeles")!
}
