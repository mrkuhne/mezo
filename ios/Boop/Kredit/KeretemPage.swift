import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.458 spec §5.2 — Keretem: the tier and its renewal, the balance as a ring against the ceiling with the
/// next grant ghosted in, what is still left, what one credit buys, and the two actions at the bottom. Ported from the
/// approved spike (`FKeretem`), on the live overview.
struct KeretemPage: View {
    let store: CreditStore
    @AppStorage("keretem.warned") private var warnedCycle = ""
    @State private var showWarning = false
    @State private var soon = false
    @State private var choosing = false
    @State private var buyingPack = false
    @Environment(StorePurchaser.self) private var purchaser: StorePurchaser?
    @Environment(\.dynamicTypeSize) private var typeSize

    private let hue: Hue = .forma

    var body: some View {
        NKSheetFrame(hue: hue, eyebrow: "KERETEM", title: title) {
            VStack(alignment: .leading, spacing: 26) {
                if let o = store.overview {
                    hero(o)
                    if store.stale, let at = store.fetchedAt {
                        Text("Utoljára frissítve \(at.formatted(date: .omitted, time: .shortened))")
                            .nkFont(13).foregroundStyle(VK.ink3)
                    }
                    if showWarning {
                        NKNote("A havi mély válaszaid 80 %-át elhasználtad. Ha elfogynak, egy kredit egy újabbat ad.", hue: hue)
                    }
                    if let day = store.day {
                        KeretemNap(hue: hue, day: day)
                    } else if store.dayFailed {
                        Text("A mai napod kreditjei most nem töltődtek be.").nkFont(14).foregroundStyle(VK.ink3)
                    }
                    NKBare("Ami még maradt", hue: hue) {
                        VStack(spacing: 10) { ForEach(meters(o), id: \.feature) { meter($0, o) } }
                    }
                    NKBare("Mit ér egy kredit", hue: hue) { prices(o) }
                    actions(o)
                } else if store.failed {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Most nem sikerült betölteni a kereted.").nkFont(16).foregroundStyle(VK.ink2)
                        NKPill("Újra") { Task { await store.refresh() } }
                    }
                } else {
                    skeleton
                }
            }
        }
        .task {
            async let day: Void = store.refreshDay(today: Self.today())
            await store.refresh(); markWarning()
            await day
        }
        .sheet(item: Binding(get: { store.denial.map(DenialBox.init) }, set: { if $0 == nil { store.denial = nil } })) { box in
            CreditUnlockSheet(denial: box.denial, storeEnabled: store.overview?.storeEnabled == true,
                              what: "Kredit vásárlása", why: KeretemPage.why(box.denial)) {}
                .presentationDetents([.height(360)])
        }
    }

    private var title: String {
        guard let o = store.overview else { return "Keretem" }
        let name = o.tier.prefix(1) + o.tier.dropFirst().lowercased()
        guard let row = o.tiers.first(where: { $0.tier == o.tier }), row.priceHuf > 0 else { return String(name) }
        return "\(name) · \(row.priceHuf.formatted(.number.locale(Locale(identifier: "hu_HU")))) Ft / hó"
    }

    static func why(_ d: CreditDenial) -> String {
        let what = d.feature.flatMap(KeretemLabels.label(for:)) ?? "Ez"
        return d.needsCredit
            ? "\(what): \(creditText(d.priceTenths)) kredit kellene, most \(creditText(d.balanceTenths)) van."
            : "\(what) a mostani keretedben elfogyott."
    }

    // MARK: hero

    private func hero(_ o: CreditOverview) -> some View {
        // at the accessibility sizes the ring goes above the words, so a sentence never breaks inside a word
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18)) : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
        return layout {
            KeretemRing(balance: o.balanceTenths, ceiling: max(o.ceilingTenths, 100), next: o.nextGrantTenths, hue: hue)
                .frame(width: 128, height: 128)
            VStack(alignment: .leading, spacing: 8) {
                NKMono(o.tier == "FREE" ? "GYŰJTÖTT KREDIT" : "EGYENLEG")
                HStack(spacing: 7) {
                    VKCreditGlyph(size: 22)
                    Text(creditText(o.balanceTenths)).font(.nkNumber(40)).monospacedDigit().foregroundStyle(VK.fg)
                        .minimumScaleFactor(0.6).lineLimit(1)
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("Kredit: \(creditText(o.balanceTenths))")
                if o.tier == "FREE" {
                    Text("A megtervezett napod hozza a kreditet.").nkFont(14).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let renews = o.renewsOn.flatMap(creditDay) {
                    Text("\(renews) +\(creditText(o.nextGrantTenths)) · plafon \(creditText(o.ceilingTenths))")
                        .nkFont(14).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    Text("Megújul \(renews)").nkFont(13).foregroundStyle(VK.ink3)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .nkGlass()
    }

    // MARK: meters

    private func meters(_ o: CreditOverview) -> [CreditAllowance] {
        KeretemLabels.order.compactMap { f in
            guard let a = o.allowance(f), KeretemLabels.label(for: f) != nil else { return nil }
            // a feature the tier has none of and cannot buy is not a meter („Gyors válasz” on Free is in the price list)
            if a.total == 0 && f != "COUNCIL" && f != "NIGHT_SEARCH" { return nil }
            // unlimited everyday items need no meter
            if a.unlimited && (f == "QUICK_ANSWER" || f == "BASE_AI") { return nil }
            return a
        }
    }

    private func isBackground(_ f: String) -> Bool { f == "COUNCIL" || f == "NIGHT_SEARCH" }

    private func unit(_ a: CreditAllowance, _ o: CreditOverview) -> String {
        if a.feature == "MA_REFRESH" && o.tier == "FREE" { return "e héten" }
        return KeretemLabels.unit(for: a.feature)
    }

    @ViewBuilder private func meter(_ a: CreditAllowance, _ o: CreditOverview) -> some View {
        let label = KeretemLabels.label(for: a.feature) ?? ""
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(label).nkFont(16, .semibold).foregroundStyle(VK.fg)
                Spacer()
                if isBackground(a.feature) {
                    Text(a.unlimited ? "minden nap" : (a.total == 0 ? "nincs benne" : "hetente \(a.total)"))
                        .nkFont(15).foregroundStyle(VK.ink2)
                } else if a.unlimited {
                    Text("korlátlan").nkFont(15).foregroundStyle(VK.ink2)
                } else {
                    (Text("\(a.left)").font(.nkNumber(20)) + Text(" / \(a.total)").font(.system(size: 14)))
                        .foregroundStyle(VK.fg).monospacedDigit()
                }
            }
            if !isBackground(a.feature) && !a.unlimited {
                NKLevelBar(level: a.total > 0 ? Double(a.left) / Double(a.total) : 0, hue: hue)
            }
            if isBackground(a.feature) && !a.unlimited {
                extraButton(a, o)
            } else {
                Text(unit(a, o)).nkFont(13).foregroundStyle(VK.ink3)
            }
        }
        .padding(16)
        .nkGlass(22)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func extraButton(_ a: CreditAllowance, _ o: CreditOverview) -> some View {
        let night = a.feature == "NIGHT_SEARCH"
        let price = o.price(a.feature) ?? (night ? 10 : 5)
        if a.used > 0 {
            Text(night ? "Ma éjjel lesz egy plusz" : "Ma este lesz egy plusz").nkFont(13).foregroundStyle(VK.ink2)
        } else {
            Button {
                Task { await store.buyExtra(feature: a.feature, date: Self.today()) }
            } label: {
                Text("\(night ? "+1 éjszaka" : "+1 este") ma · \(creditText(price))")
                    .nkFont(14, .semibold).foregroundStyle(VK.fg)
                    .padding(.horizontal, 14).frame(minHeight: 44)
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(night ? "Egy éjszakai felismerés" : "Egy szakértői este") ma, \(creditText(price)) kredit")
        }
    }

    static func today() -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        let d = c.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", d.year ?? 2026, d.month ?? 1, d.day ?? 1)
    }

    // MARK: prices + actions

    private func prices(_ o: CreditOverview) -> some View {
        let rows = o.prices.compactMap { p in KeretemLabels.label(for: p.feature).map { ($0, p.priceTenths) } }
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                HStack {
                    Text(row.0).nkFont(15).foregroundStyle(VK.fg)
                    Spacer()
                    VKCreditGlyph(color: VK.ink2, size: 13)
                    Text(creditText(row.1)).font(.nkNumber(17)).monospacedDigit().foregroundStyle(VK.fg)
                }
                .padding(.vertical, 11)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(row.0): \(creditText(row.1)) kredit")
                if i < rows.count - 1 { Divider().overlay(VK.fg.opacity(0.08)) }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 4)
        .nkGlass(22)
    }

    private func actions(_ o: CreditOverview) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NKPill("Szint váltása") { if o.storeEnabled && purchaser != nil { choosing = true } else { soon = true } }
            // at the accessibility text sizes the short form keeps the price on screen
            NKPill("\(typeSize.isAccessibilitySize ? "" : "Kredit vásárlása · ")\(o.packTenths % 10 == 0 ? "\(o.packTenths / 10)" : creditText(o.packTenths)) kredit · \(purchaser?.product(StorePurchaser.pack)?.displayPrice ?? "1 990 Ft")",
                   primary: false) { if o.storeEnabled && purchaser != nil { buyingPack = true } else { soon = true } }
            if soon && !o.storeEnabled {
                Text("Szintet váltani és kreditet venni hamarosan itt lehet.").nkFont(14).foregroundStyle(VK.ink2)
                    .transition(.opacity)
            }
        }
        .padding(.top, 4)
        .animation(.easeInOut(duration: 0.3), value: soon)
        .sheet(isPresented: $choosing) {
            if let purchaser { SzintValaszto(overview: o, purchaser: purchaser).vkSheetStyle([.large]) }
        }
        .sheet(isPresented: $buyingPack) {
            if let purchaser { CreditPackSheet(overview: o, purchaser: purchaser).presentationDetents([.height(340)]) }
        }
    }

    private var skeleton: some View {
        VStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 26).fill(VK.fg.opacity(0.06)).frame(height: 164)
            RoundedRectangle(cornerRadius: 22).fill(VK.fg.opacity(0.06)).frame(height: 96)
            RoundedRectangle(cornerRadius: 22).fill(VK.fg.opacity(0.06)).frame(height: 96)
        }
        .accessibilityLabel("Betöltés")
    }

    /// The 80 % note: once per cycle in total (Keretem and the chat share the key).
    private func markWarning() {
        guard let o = store.overview, o.tier != "FREE", let deep = o.allowance("DEEP_ANSWER"), deep.total > 0,
              Double(deep.used) / Double(deep.total) >= 0.8 else { return }
        let cycle = o.renewsOn ?? ""
        if warnedCycle != cycle {
            showWarning = true
            warnedCycle = cycle
        }
    }
}

/// `CreditDenial` as a sheet item.
struct DenialBox: Identifiable {
    let denial: CreditDenial
    var id: String { "\(denial.reason)-\(denial.feature ?? "")-\(denial.priceTenths)" }
}

/// The balance as a ring against the ceiling; the next monthly grant is a faint dashed arc after it.
struct KeretemRing: View {
    let balance: Int, ceiling: Int, next: Int
    let hue: Hue
    var body: some View {
        let b = min(1, max(0, Double(balance) / Double(ceiling)))
        let n = min(1, Double(balance + next) / Double(ceiling))
        ZStack {
            Circle().stroke(VK.fg.opacity(0.10), lineWidth: 10)
            if next > 0 {
                Circle().trim(from: b, to: n)
                    .stroke(VK.fg.opacity(0.28), style: StrokeStyle(lineWidth: 10, lineCap: .round, dash: [2, 5]))
                    .rotationEffect(.degrees(-90))
            }
            Circle().trim(from: 0, to: b)
                .stroke(LinearGradient(colors: hue.sky, startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Text("\(Int((b * 100).rounded())) %").font(.nkNumber(22)).foregroundStyle(VK.fg)
                Text("a plafonból").nkFont(11).foregroundStyle(VK.ink3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Az egyenleg a plafon \(Int((b * 100).rounded())) százaléka")
    }
}
