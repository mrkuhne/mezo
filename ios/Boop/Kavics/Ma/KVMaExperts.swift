import SwiftUI
import BoopCore
import BoopDesign

/// „Szakértők” on Ma in the Kavics look: a flat block — the seven experts, the one card that leads as a quote, the
/// running experiment or the prediction record, the one action, „+N további ma”. The presentations (the experts' page,
/// today's cards) and the loading are the old `SzakertokRow`'s.
struct KVMaExperts: View {
    private static let zoom = "szakertok-card"
    let store: SzakertokStore
    @State private var pageOpen = false
    @State private var todayOpen = false
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if let today = store.today {
                card(today.cards)
                    .vkZoomSource(Self.zoom, radius: KV.rCard)
            } else if let line = store.errorLine {
                Text(line).font(KVType.caption).foregroundStyle(KV.ink2).padding(.horizontal, 4)
            }
        }
        .navigationDestination(isPresented: $pageOpen) {
            SzakertokPage(store: store, onClose: { pageOpen = false }).vkZoomPage(Self.zoom).vkPage()
        }
        .sheet(isPresented: $todayOpen) {
            SzakertokTodaySheet(store: store, onAll: { todayOpen = false; pageOpen = true },
                                onCheckin: router.map { r in { todayOpen = false; r.open(.checkin) } })
                .vkSheetStyle([.large])
        }
        .task { await store.load() }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "szakertokPage") { pageOpen = true } }
        .task { if UserDefaults.standard.bool(forKey: "szakertokToday") { todayOpen = true } }
        #endif
    }

    private func atlas(_ s: String) -> String { s.replacingOccurrences(of: "Boop", with: "Atlas") }

    private func card(_ cards: [SzCardData]) -> some View {
        let d = SzMaDigest(cards)
        let e = (d.lead ?? d.experiment)?.expert ?? .boop
        return VStack(alignment: .leading, spacing: KV.s16) {
            Button { pageOpen = true } label: {
                HStack(spacing: KV.s8) {
                    HStack(spacing: -7) {
                        ForEach(SzExpertKey.council) { SzExpertOrb(expert: $0, size: typeSize.isAccessibilitySize ? 24 : 30) }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(KVHue.sage.ink)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Összes szakértő" + (e == .boop ? "" : ", \(e.name)"))
            .accessibilityHint("Megnyitja Atlas szakértőinek oldalát")
            .accessibilityAddTraits(.isButton)

            if let lead = d.lead {
                let t = SzakertokMaCard.copy(lead, allAnswered: d.allAnswered)
                Button { todayOpen = true } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(lead.expert == .boop ? "Atlas" : lead.expert.name).kvLabel(KVHue.sage.ink)
                        Text(atlas(t.label)).font(KVType.callout).foregroundStyle(KV.ink2)
                            .multilineTextAlignment(.leading)
                        Text(atlas(t.text)).font(KVType.headline).foregroundStyle(KV.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.kvPress)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            }
            graphic(d)
            if let lead = d.lead { actions(lead) }
            if d.more > 0 {
                Button { todayOpen = true } label: {
                    HStack(spacing: 6) {
                        Text("+\(d.more)").font(KVType.callout)
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(KVHue.sage.ink)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.kvPress)
                .accessibilityLabel("\(d.more) további kártya ma")
                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            }
            if let line = store.errorLine { Text(line).font(KVType.caption).foregroundStyle(KV.ink2) }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.surfaceLo)
    }

    /// The mini graphic: the running experiment's days, else the prediction record.
    @ViewBuilder private func graphic(_ d: SzMaDigest) -> some View {
        if let c = d.experiment, let days = c.days, let n = c.dayIndex {
            VStack(alignment: .leading, spacing: 8) {
                dayDots(days)
                Text(c.title ?? "Kísérlet")
                    .font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("\(c.title ?? "Kísérlet"), \(n). nap a \(szBol(c.totalDays ?? days.count))")
            }
        } else if let r = d.record {
            HStack(spacing: 12) {
                HStack(spacing: 5) {
                    ForEach(Array(r.enumerated()), id: \.offset) { _, hit in
                        Circle().fill(hit ? KVHue.sage.strong : Color.clear).frame(width: 11, height: 11)
                            .overlay(Circle().strokeBorder(KVHue.sage.strong, lineWidth: hit ? 0 : 1.5))
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Jóslatok: \(szRecordLabel(r))")
        }
    }

    /// The experiment's days as dots: filled = done, ring = missed, lit ring = waiting, dashed = past and unanswered,
    /// faint = still to come. At the accessibility sizes they wrap into two rows of seven.
    private func dayDots(_ days: [SzDayState]) -> some View {
        let rows = typeSize.isAccessibilitySize && days.count > 7 ? [Array(days.prefix(7)), Array(days.dropFirst(7))] : [days]
        return VStack(spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 0) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, s in dot(s).frame(maxWidth: .infinity) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(szDaysLabel(days))
    }

    @ViewBuilder private func dot(_ s: SzDayState) -> some View {
        let h = KVHue.sage
        Group {
            switch s {
            case .done: Circle().fill(h.strong)
            case .missed: Circle().strokeBorder(KV.ink3, lineWidth: 1.5)
            case .pending: Circle().strokeBorder(h.strong, lineWidth: 2).overlay(Circle().fill(h.tint))
            case .open: Circle().strokeBorder(KV.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2.5]))
            case .future: Circle().fill(KV.well)
            }
        }
        .frame(width: 12, height: 12)
    }

    @ViewBuilder private func actions(_ c: SzCardData) -> some View {
        switch c.kind {
        case .tick where !c.answered:
            HStack(spacing: 12) { yes; no; Spacer(minLength: 0) }
        case .tick: icon("plus", "Rögzítem a mérést", primary: true) { todayOpen = true }
        case .experimentResult where !c.answered: icon("arrow.right", "Döntök", primary: true) { todayOpen = true }
        case .confirm where !c.answered: icon("arrow.right", "Válaszolok", primary: true) { todayOpen = true }
        case .experimentOffer where !c.answered: icon("arrow.right", "Megnézem a próbát", primary: true) { todayOpen = true }
        case .waiting where !c.ready:
            if let r = router { icon("plus", "Reggeli kérdés kitöltése", primary: true) { r.open(.checkin) } }
        default: EmptyView()
        }
    }

    private var yes: some View { icon("checkmark", "Igen", primary: true) { Task { await store.tick(did: true) } } }
    private var no: some View { icon("xmark", "Nem", primary: false) { Task { await store.tick(did: false) } } }

    private func icon(_ symbol: String, _ label: String, primary: Bool, action: @escaping () -> Void) -> some View {
        KVRoundButton(symbol: symbol, label: label, hint: "A szakértő mai kártyájához tartozik", size: 52,
                      primary: primary, action: action)
    }
}
