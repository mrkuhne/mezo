import SwiftUI
import BoopCore
import BoopDesign

/// **Keretem in Porcelán** (Átépítés 7, `mezo-r36n9.421.24`): `KeretemPage`'s content, unchanged in what it does —
/// the tier and its price, the balance against the ceiling with the next grant, the planned day's credit and the week,
/// what is still left, what one credit buys, and the two actions (tier, credit pack). No area hue (#274).
struct PKeretemPage: View {
    let store: CreditStore
    @AppStorage("keretem.warned") private var warnedCycle = ""
    @State private var showWarning = false
    @State private var soon = false
    @State private var choosing = false
    @State private var buyingPack = false
    @Environment(StorePurchaser.self) private var purchaser: StorePurchaser?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollViewReader { proxy in
            page
            #if DEBUG
                .task(id: store.overview != nil) { PKreditPreviewScroll.apply(proxy) }
            #endif
        }
    }

    private var page: some View {
        PCSheetPage("Keretem", scene: "tervez", onClose: { dismiss() }) {
            if let o = store.overview {
                hero(o)
                if showWarning {
                    PCAtlasNote(text: "A havi mély válaszaid 80 %-át elhasználtad. Ha elfogynak, egy kredit egy újabbat ad.")
                }
                if let day = store.day {
                    PKeretemNap(day: day).id("day")
                } else if store.dayFailed {
                    PCSheetNote("A mai napod kreditjei most nem töltődtek be.")
                }
                group("Ami még maradt") { meters(o) }.id("meters")
                group("Mit ér egy kredit") { prices(o) }.id("prices")
                actions(o).id("actions")
            } else if store.failed {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Most nem sikerült betölteni a kereted.").font(PCFont.body).foregroundStyle(PC.ink2)
                    PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await store.refresh() } }
                }
            } else {
                skeleton
            }
        }
        .task {
            async let day: Void = store.refreshDay(today: KeretemPage.today())
            await store.refresh(); markWarning()
            await day
            #if DEBUG
            previewHook()
            #endif
        }
        .sheet(item: Binding(get: { store.denial.map(DenialBox.init) }, set: { if $0 == nil { store.denial = nil } })) { box in
            CreditUnlockDoor(denial: box.denial, storeEnabled: store.overview?.storeEnabled == true,
                             what: "Kredit vásárlása", why: KeretemPage.why(box.denial))
        }
        .sheet(isPresented: $choosing) {
            if let purchaser, let o = store.overview { PSzintValaszto(overview: o, purchaser: purchaser).pcSheetStyle([.large]) }
        }
        .sheet(isPresented: $buyingPack) {
            if let purchaser, let o = store.overview {
                PCreditPackSheet(overview: o, purchaser: purchaser).pcSheetStyle([.height(PCreditPackSheet.height), .large])
            }
        }
    }

    private func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PCGroupHead(title)
            content()
        }
        .padding(.top, 6)
    }

    // MARK: hero — read, never tapped: one well

    private func hero(_ o: CreditOverview) -> some View {
        let free = o.tier == "FREE"
        let ceiling = max(o.ceilingTenths, 100)
        let share = Int((min(1, max(0, Double(o.balanceTenths) / Double(ceiling))) * 100).rounded())
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        return PCWell(padding: PC.tilePadding) {
            VStack(alignment: .leading, spacing: 14) {
                Group {
                    // the price is never cut: at accessibility sizes the pill's one line would truncate it
                    if typeSize.isAccessibilitySize {
                        Text(KeretemRules.title(o)).font(PCFont.tile).foregroundStyle(PC.actionText)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        PCStatusPill(KeretemRules.title(o), hue: .action)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Szinted: \(KeretemRules.title(o))")
                layout {
                    PCDial(value: Double(o.balanceTenths), max: Double(ceiling), hue: .action,
                           band: o.nextGrantTenths > 0 && o.balanceTenths < ceiling
                               ? Double(o.balanceTenths)...Double(min(ceiling, o.balanceTenths + o.nextGrantTenths)) : nil,
                           size: 124, valueText: "\(share) %",
                           accessibilityName: "Az egyenleg a plafonból")
                        .environment(\.pcGroove, PC.grooveInWell)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(free ? "Gyűjtött kredit" : "Egyenleg").pcLabel()
                        PKreditAmount(tenths: o.balanceTenths, size: 38)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Kredit: \(creditText(o.balanceTenths))")
                        if free {
                            Text("A megtervezett napod hozza a kreditet.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if let renews = o.renewsOn.flatMap(creditDay) {
                            Text("\(renews) +\(creditText(o.nextGrantTenths)) · plafon \(creditText(o.ceilingTenths))")
                                .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            Text("Megújul \(renews)").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        }
                    }
                    Spacer(minLength: 0)
                }
                if store.stale, let at = store.fetchedAt {
                    Text("Utoljára frissítve \(at.formatted(date: .omitted, time: .shortened))")
                        .font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
            }
        }
    }

    // MARK: meters — readings in one well, the extra evening or night is the one raised thing in a row

    private func meters(_ o: CreditOverview) -> some View {
        let rows = KeretemRules.meters(o)
        return PCWell(padding: 0) {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.feature) { i, a in
                    meter(a, o)
                    if i < rows.count - 1 { PCRule() }
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder private func meter(_ a: CreditAllowance, _ o: CreditOverview) -> some View {
        let label = KeretemLabels.label(for: a.feature) ?? ""
        let background = KeretemRules.isBackground(a.feature)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                PCGlyphSeat(PKredit.symbol(for: a.feature), size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    if !(background && !a.unlimited) {
                        Text(KeretemRules.unit(a, o)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                }
                Spacer(minLength: 8)
                if background {
                    Text(KeretemRules.backgroundValue(a)).font(PCFont.body).foregroundStyle(PC.ink2)
                } else if a.unlimited {
                    Text("korlátlan").font(PCFont.body).foregroundStyle(PC.ink2)
                } else {
                    (Text("\(a.left)").font(PCFont.number(20, .semibold, relativeTo: .title3))
                     + Text(" / \(a.total)").font(.system(.footnote, design: .rounded)))
                        .foregroundStyle(PC.ink).monospacedDigit()
                }
            }
            if !background && !a.unlimited {
                PCBar(fraction: a.total > 0 ? Double(a.left) / Double(a.total) : 0, hue: .action, height: 7)
                    .padding(.leading, 50)
            }
            if background && !a.unlimited {
                extra(a, o).padding(.leading, 50)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func extra(_ a: CreditAllowance, _ o: CreditOverview) -> some View {
        let night = a.feature == "NIGHT_SEARCH"
        let price = KeretemRules.extraPrice(a, o)
        if a.used > 0 {
            Text(night ? "Ma éjjel lesz egy plusz" : "Ma este lesz egy plusz").font(PCFont.footnote).foregroundStyle(PC.ink2)
        } else {
            PCSecondaryButton("\(night ? "+1 éjszaka" : "+1 este") ma · \(creditText(price))") {
                Task { await store.buyExtra(feature: a.feature, date: KeretemPage.today()) }
            }
            .accessibilityLabel("\(night ? "Egy éjszakai felismerés" : "Egy szakértői este") ma, \(creditText(price)) kredit")
        }
    }

    // MARK: prices

    private func prices(_ o: CreditOverview) -> some View {
        let rows = o.prices.compactMap { p in KeretemLabels.label(for: p.feature).map { (p.feature, $0, p.priceTenths) } }
        return PCWell(padding: 0) {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                    HStack(spacing: 12) {
                        PCGlyphSeat(PKredit.symbol(for: row.0), size: 36)
                        Text(row.1).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        VKCreditGlyph(color: PC.ink2, size: 13)
                        Text(creditText(row.2)).font(PCFont.number(17, .semibold, relativeTo: .body)).monospacedDigit()
                            .foregroundStyle(PC.ink)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.1): \(creditText(row.2)) kredit")
                    if i < rows.count - 1 { PCRule() }
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: actions

    private func actions(_ o: CreditOverview) -> some View {
        let canBuy = o.storeEnabled && purchaser != nil
        return VStack(alignment: .leading, spacing: 12) {
            PCPrimaryButton("Szint váltása") { if canBuy { choosing = true } else { soon = true } }
            // at the accessibility text sizes the short form keeps the price on screen
            HStack {
                Spacer(minLength: 0)
                PCSecondaryButton("\(typeSize.isAccessibilitySize ? "" : "Kredit vásárlása · ")\(KeretemRules.packAmount(o.packTenths)) kredit · \(KeretemRules.packPrice(purchaser: purchaser))") {
                    if canBuy { buyingPack = true } else { soon = true }
                }
                Spacer(minLength: 0)
            }
            if soon && !o.storeEnabled {
                PCSheetNote("Szintet váltani és kreditet venni hamarosan itt lehet.")
            }
        }
        .padding(.top, 10)
    }

    private var skeleton: some View {
        VStack(spacing: 14) {
            PCBone(height: 168, radius: PC.wellRadius)
            PCBone(height: 220, radius: PC.wellRadius)
            PCBone(height: 120, radius: PC.wellRadius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Betöltés")
    }

    /// The 80 % note: once per cycle in total (Keretem and the chat share the key).
    private func markWarning() {
        guard let o = store.overview, KeretemRules.deepNearlyUsed(o) else { return }
        let cycle = o.renewsOn ?? ""
        if warnedCycle != cycle {
            showWarning = true
            warnedCycle = cycle
        }
    }

    #if DEBUG
    /// Simulator review: `-previewKredit szint|pack|unlock|unlockShort` opens that sheet over Keretem once.
    private func previewHook() {
        guard !PKreditPreviewOnce.done, let raw = UserDefaults.standard.string(forKey: "previewKredit"),
              let o = store.overview else { return }
        PKreditPreviewOnce.done = true
        switch raw {
        case "szint": choosing = purchaser != nil
        case "pack": buyingPack = purchaser != nil
        case "unlock":
            store.present(CreditDenial(reason: "NOT_ENOUGH_CREDIT", feature: "NIGHT_SEARCH", priceTenths: 10,
                                       balanceTenths: min(o.balanceTenths, 6)))
        case "unlockUsed":
            store.present(CreditDenial(reason: "ALLOWANCE_USED", feature: "DEEP_ANSWER", priceTenths: 10,
                                       balanceTenths: o.balanceTenths))
        default: break
        }
    }
    #endif
}

#if DEBUG
@MainActor enum PKreditPreviewOnce { static var done = false }

/// Simulator review: `-previewKreditScroll <id>` scrolls a Kredit sheet to that group (stills without a finger).
@MainActor enum PKreditPreviewScroll {
    static func apply(_ proxy: ScrollViewProxy) {
        guard let id = UserDefaults.standard.string(forKey: "previewKreditScroll") else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            proxy.scrollTo(id, anchor: .top)
        }
    }
}
#endif
