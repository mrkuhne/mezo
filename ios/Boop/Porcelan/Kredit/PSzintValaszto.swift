import SwiftUI
import BoopCore
import BoopDesign

/// **The tier chooser in Porcelán** (`SzintValaszto`'s content, `mezo-r36n9.421.24`): Free / Plus / Pro with what
/// each gives before the purchase (App Store 3.1.2(c)), the real App Store price, the 7-day trial on Plus while it is
/// open, the renewal terms, Terms of Use, Privacy and restore. Prices, names and lines come from the same rules as the
/// old chooser (`KeretemRules`, `KeretemLabels.tierLines`); buying goes through the same `StorePurchaser`.
///
/// The three tiers are raised tiles in one row with the chosen one pressed in (`PCChoiceTiles`); what the chosen tier
/// gives is read in a well under them, and its one action is the page's primary button.
struct PSzintValaszto: View {
    let overview: CreditOverview
    let purchaser: StorePurchaser
    @State private var picked = "PLUS"
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollViewReader { proxy in
            page
            #if DEBUG
                .task { PKreditPreviewScroll.apply(proxy) }
            #endif
        }
    }

    private var page: some View {
        PCSheetPage("Mennyi Atlas kell?", scene: "cel", onClose: { dismiss() }) {
            Text("A naplózás, a tervek és a grafikonok minden szinten teljesek. A szintek abban különböznek, mennyit gondolkodik veled Atlas.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            chooser
            legal.id("legal")
        }
        .task { await purchaser.load() }
    }

    // MARK: the chosen tier under three tiles

    private var rows: [CreditTierRow] { overview.tiers }
    private var chosen: CreditTierRow? { rows.first { $0.tier == picked } ?? rows.first }

    @ViewBuilder private var chooser: some View {
        PCChoiceTiles(rows.map(\.tier), selected: chosen?.tier ?? picked, name: KeretemRules.tierName,
                      hint: { tier in rows.first { $0.tier == tier }.map { "\(price($0))\($0.priceHuf > 0 ? " havonta" : "")" + (tag($0).map { ", \($0)" } ?? "") } },
                      onPick: { picked = $0 }) { tier in
            if let row = rows.first(where: { $0.tier == tier }) { tileArt(row) }
        }
        if let row = chosen {
            PCWell(padding: PC.tilePadding) { detail(row) }
            action(row)
        }
    }

    /// A tile's drawing: the price, „/ hó” and the tag.
    private func tileArt(_ row: CreditTierRow) -> some View {
        VStack(spacing: 3) {
            Text(tag(row) ?? " ").font(.system(.caption2, design: .rounded).weight(.semibold))
                .foregroundStyle(PC.actionText)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(Capsule().fill(tag(row) == nil ? .clear : PC.actionSoft))
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(price(row)).font(PCFont.number(19, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                .lineLimit(1).minimumScaleFactor(0.5)
            Text(row.priceHuf > 0 ? "/ hó" : " ").font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink3)
        }
        .padding(.horizontal, 4)
        .accessibilityHidden(true)
    }

    // MARK: what a tier gives

    private func tag(_ row: CreditTierRow) -> String? {
        if row.tier == overview.tier { return "A tiéd" }
        if row.tier == "PLUS" && (purchaser.product(StorePurchaser.plus)?.introOffer ?? false) { return "7 nap ingyen" }
        return nil
    }

    private func price(_ row: CreditTierRow) -> String { KeretemRules.tierPrice(row, purchaser: purchaser) }

    @ViewBuilder private func detail(_ row: CreditTierRow) -> some View {
        let deep = row.allowance["DEEP_ANSWER"] ?? 0
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                // the price is always whole on screen (App Store 3.1.2), shrinking before it would cut
                Text(price(row)).font(PCFont.number(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .lineLimit(1).minimumScaleFactor(0.4).layoutPriority(1)
                if row.priceHuf > 0 { Text("/ hó").font(PCFont.body).foregroundStyle(PC.ink3).lineLimit(1).fixedSize() }
            }
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: 6) {
                PCBar(fraction: Double(max(0, deep)) / 250, hue: .action, height: 7)
                Text(deep <= 0 ? "mély válasz csak kreditből" : "\(deep) mély válasz / hó").font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
            VStack(alignment: .leading, spacing: 9) {
                ForEach(KeretemLabels.tierLines(row), id: \.self) { l in
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(PC.actionText)
                            .accessibilityHidden(true)
                        Text(l).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The tier's one action: buy (or try) it, or what is true when it is already his or is Free.
    @ViewBuilder private func action(_ row: CreditTierRow) -> some View {
        let mine = row.tier == overview.tier
        let trial = row.tier == "PLUS" && (purchaser.product(StorePurchaser.plus)?.introOffer ?? false)
        let name = KeretemRules.tierName(row.tier)
        if mine {
            if overview.comped {
                PCSheetNote("Ajándék \(name) — köszönjük, hogy az elsők között vagy.")
            } else if let renews = overview.renewsOn.flatMap(creditDay) {
                PCSheetNote("Megújul \(renews)")
            }
        } else if let id = KeretemRules.productId(row.tier) {
            PCPrimaryButton(purchaser.busy == id ? "Egy pillanat…" : trial ? "Kipróbálom 7 napig" : "\(name)-ra váltok") {
                Task { await purchaser.buy(id) }
            }
            .disabled(purchaser.busy != nil)
            .opacity(purchaser.busy != nil && purchaser.busy != id ? 0.5 : 1)
        } else {
            PCSheetNote("A Free-re váltáshoz mondd le az előfizetést az App Store-ban.")
        }
    }

    // MARK: renewal terms, the two pages, restore

    private var legal: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(KeretemRules.renewalText(purchaser: purchaser)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { terms; privacy }
                VStack(alignment: .leading, spacing: 0) { terms; privacy }
            }
            link("Vásárlások visszaállítása") { Task { await purchaser.restore() } }
            if purchaser.failed {
                Text("A vásárlás megtörtént, de még nem ért át hozzánk. Az app legközelebb újra elküldi.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 8)
    }

    private var terms: some View { link("Felhasználási feltételek") { openURL(StoreLinks.terms) } }
    private var privacy: some View { link("Adatkezelés") { openURL(StoreLinks.privacy) } }

    private func link(_ t: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText).underline()
                .frame(minHeight: 44)
        }
        .buttonStyle(PCPress(tick: false))
    }
}
