import SwiftUI
import BoopCore
import BoopDesign

// The Ma blocks of Atlas · Zúzmara (mezo-r36n9.439). Each keeps every control and line of the card it replaces.

// MARK: - A mai napod: Étel · Edzés · Test as a bento

struct ZMMaDayBento: View {
    let brief: Brief
    let kajaPoints: Int?
    let today: Bool
    let vitals: VitalsStore?
    let onKaja: () -> Void
    let onSport: () -> Void
    let onHealth: () -> Void

    let day: String
    let onNaplo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            ZMPair(ratio: 0.5) { etel } b: {
                VStack(spacing: ZM.gap) {
                    edzes
                    ZMMaNaploTile(day: day, onOpen: onNaplo)
                }
            }
            if today { ZMMaHealthTile(vitals: vitals, onOpen: onHealth) }
        }
        .zmSilentTitle(today ? "A mai napod" : "Aznap")
    }

    /// Étkezés: the drawn bowl in an arc gauge (eaten against the day's budget) and the big kcal number; the macros and
    /// the remainder are in the spoken label and on the Étel page.
    private var etel: some View {
        let d = brief.day
        let left = d.kcalTarget - d.kcalSoFar
        let spokenLeft = left >= 0 ? "még \(left) kilokalória fér bele" : "\(-left) kilokalóriával a cél fölött"
        return ZMTapTile(.topic(.food), label: "Étel: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából, \(spokenLeft). Fehérje \(d.proteinG) gramm, szénhidrát \(d.carbsG) gramm, zsír \(d.fatG) gramm\(kajaPoints.map { ". \($0) pont" } ?? "")",
                         hint: "Megnyitja az Étel oldalt", action: onKaja) {
            VStack(alignment: .center, spacing: 8) {
                HStack {
                    ZMGlyphView(.etel, size: 18).foregroundStyle(ZMTopic.food.ink)
                    Spacer(minLength: 4)
                    if let kajaPoints { ZMChip("\(kajaPoints) pont", on: true) }
                }
                Spacer(minLength: 0)
                ZMBowlGauge(fraction: Double(d.kcalSoFar) / Double(max(d.kcalTarget, 1)), size: 112)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(maThousands(d.kcalSoFar)).font(.system(.title, weight: .light).monospacedDigit()).foregroundStyle(ZM.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("kcal").font(.footnote).foregroundStyle(ZM.ink2)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .vkZoomSource(ShellPage.room(RoomEntry(.fuel)))
    }

    private struct Item { let title: String; let detail: String; let time: String?; let done: Bool }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time, done: sp.done)
        }
        return nil
    }

    private var edzes: some View {
        let d = brief.day
        let it = item
        var a11y = ["Edzés"]
        if let it { a11y.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")") }
        else { a11y.append("ma pihenőnap") }
        if let steps = d.steps { a11y.append("\(steps) lépés a \(d.stepsGoal)-ből") }
        return ZMTapTile(.slate, padding: 14, label: a11y.joined(separator: ". "), hint: "Megnyitja az Edzés oldalt", action: onSport) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    ZMGlyphView(.edzes, size: 16).foregroundStyle(ZMTopic.move.onSlate)
                    if let t = it?.time { Text(t).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.onSlate2) }
                    Spacer(minLength: 4)
                    // the whole tile opens Edzés: the glyph only shows the state (done / ready to start)
                    if let it, it.done { ZMGlyphView(.check, size: 16, weight: 2).foregroundStyle(ZM.onSlate) }
                    else if it != nil, today { ZMGlyphView(.play, size: 16, weight: 2).foregroundStyle(ZM.onSlate) }
                }
                Text(it?.title ?? "Pihenőnap").font(.system(.title3, design: .serif).weight(.medium)).foregroundStyle(ZM.onSlate)
                    .lineLimit(2).minimumScaleFactor(0.75)
                if let it, !it.detail.isEmpty {
                    Text(it.detail).font(.caption).foregroundStyle(ZM.onSlate2).lineLimit(2).minimumScaleFactor(0.85)
                }
                if let steps = d.steps {
                    HStack(spacing: 5) {
                        ZMGlyphView(.steps, size: 13).foregroundStyle(ZM.onSlate2)
                        Text(maThousands(steps)).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.onSlate)
                    }
                    .padding(.top, 2)
                }
            }
        }
    }
}

/// The health watch on Ma: how many watched values sit in the usual range, or why there is no answer yet.
struct ZMMaHealthTile: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gapHeadline
        let sub = summary.map(maHealthSub) ?? gapSub
        ZMTapTile(.milk, label: "Egészségfigyelő: \(headline). \(sub)", hint: "Megnyitja a Test oldalt", action: onOpen) {
            HStack(alignment: .center, spacing: 14) {
                if let summary {
                    ZMCoin("\(summary.normal)/\(summary.checked)", label: nil,
                           progress: Double(summary.normal) / Double(max(summary.checked, 1)), style: .outline, size: 72)
                } else {
                    ZMCoin("–", label: nil, progress: nil, style: .outline, size: 72)
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) { ZMGlyphView(.heart, size: 15).foregroundStyle(ZM.glacier); ZMLabel("Egészségfigyelő") }
                    // all values in the usual range: the coin says it. Only a deviation or a missing reading earns words.
                    if let summary, summary.normal >= summary.checked {} else {
                        Text(headline).font(.headline).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private enum Gap { case loading, unavailable, noMeasurement, learning(have: Int) }
    private var gap: Gap {
        guard let vitals, vitals.loaded else { return .loading }
        if vitals.unavailable { return .unavailable }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) { return .noMeasurement }
        if let have = watched.compactMap(\.calibrating?.have).max() { return .learning(have: have) }
        return .unavailable
    }
    private var gapHeadline: String {
        switch gap {
        case .loading: "Betöltöm…"
        case .unavailable: "Nem látom az Egészség adataidat"
        case .noMeasurement: "Az éjszakáról még nincs mérés"
        case .learning: "Még tanulom a szokásodat"
        }
    }
    private var gapSub: String {
        switch gap {
        case .loading: "Az Egészség adataidat olvasom."
        case .unavailable: "Ha az óra és az Egészség app adatot ad, itt látod."
        case .noMeasurement: "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."
        case .learning(let have): "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos."
        }
    }
}

// MARK: - Idővonal

struct ZMMaTimeline: View {
    let entries: [TimelineEntry]
    var body: some View {
        if !entries.isEmpty {
            ZMTile(.milk, padding: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                        row(e, last: i == entries.count - 1)
                    }
                }
            }
            .zmSilentTitle("Idővonal")
        }
    }

    private func glyph(_ k: TimelineEntry.Kind) -> ZMGlyph {
        switch k {
        case .sleep: .sleep
        case .checkin: .naplo
        case .meal: .etel
        case .workout: .edzes
        case .sport: .run
        case .bedtime: .clock
        }
    }

    private func row(_ e: TimelineEntry, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(e.time).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink3)
                .frame(width: 42, alignment: .leading).padding(.top, 9)
            VStack(spacing: 0) {
                ZStack {
                    Circle().fill(e.planned ? Color.clear : ZM.glacierSoft)
                    Circle().strokeBorder(e.planned ? ZM.hairline : ZM.glacier.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: e.planned ? [3, 3] : []))
                    ZMGlyphView(glyph(e.kind), size: 15).foregroundStyle(e.planned ? ZM.ink3 : ZM.glacier)
                }
                .frame(width: 34, height: 34)
                if !last { Rectangle().fill(ZM.hairline).frame(width: 1).frame(minHeight: 14) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title).font(.subheadline.weight(.semibold)).foregroundStyle(e.planned ? ZM.ink2 : ZM.ink)
                if !e.detail.isEmpty { Text(e.detail).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true) }
            }
            .padding(.top, 7).padding(.bottom, last ? 0 : 10)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(e.time), \(e.title)\(e.detail.isEmpty ? "" : ", \(e.detail)")\(e.planned ? ", még hátravan" : "")")
    }
}

// MARK: - Szokások

struct ZMMaSzokasok: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    @State private var finishing = false

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        VStack(spacing: ZM.gap) {
            if let pending = store.lancaidPending, !store.lancaidRunning {
                ZMTile(.tinted, padding: 14) {
                    HStack(spacing: 12) {
                        Text("Fejezd be a láncaid").font(.headline).foregroundStyle(ZM.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        ZMRoundButton(.check, label: "Befejezem a láncaimat",
                                      hint: store.lancaidRemaining > 0 ? "A Rutinodból \(store.lancaidRemaining) szokás még nem került be."
                                                                       : "Minden szokás bent van, egy koppintás, és kész.",
                                      kind: .prominent, busy: finishing) {
                            finishing = true
                            Task { _ = await store.applyLancaid(pending); finishing = false }
                        }
                        .disabled(finishing)
                    }
                }
            }
            if chains.allSatisfy({ $0.habits.isEmpty }) { empty } else { filled(chains) }
        }
        .sensoryFeedback(.success, trigger: chains.first?.isComplete == true)
    }

    private var empty: some View {
        ZMTapTile(.milk, label: "Szokások. Építsd fel a reggeli láncod. 3 pici lépés, egymásra fűzve, kb. 3 perc.",
                  hint: "Elindítja a szokásvarázslót", action: onOpenWizard) {
            HStack(spacing: 14) {
                ZMCoin("3", label: nil, progress: 0, size: 60)
                VStack(alignment: .leading, spacing: 3) {
                    ZMLabel("Szokások")
                    Text("Építsd fel a reggeli láncod").font(.headline).foregroundStyle(ZM.ink)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func filled(_ chains: [SzChainView]) -> some View {
        let lead = HabitChains.active(chains, now: Date(), eveningFrom: store.eveningLead)
        return ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: onOpenRoom) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            ZMLabel("Szokások")
                            if store.phase == .offline { ZMChip("nincs net") }
                            Spacer(minLength: 0)
                        }
                        HStack(spacing: 12) {
                            ForEach(chains.prefix(2)) { c in
                                HStack(spacing: 10) {
                                    ZMCoin("\(c.done)/\(c.total)", label: nil, progress: Double(c.done) / Double(max(c.total, 1)), size: 54)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(c.title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                                            .lineLimit(2).minimumScaleFactor(0.8)
                                        if let s = c.streak, s.streakDays > 0 {
                                            HStack(spacing: 3) {
                                                ZMGlyphView(.flame, size: 12).foregroundStyle(ZM.glacier)
                                                Text("\(s.streakDays)").font(.caption.weight(.semibold)).monospacedDigit()
                                                    .foregroundStyle(ZM.ink2)
                                            }
                                            .accessibilityLabel("\(s.streakDays) napos sorozat")
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .frame(maxWidth: .infinity)
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Megnyitja a Szokások szobát")
                if let lead {
                    if let n = HabitChains.next(in: lead, after: store.lastTicked) {
                        next(n)
                    } else if lead.isComplete {
                        let cheer = lead.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
                        line(.check, lead.hue.perfect, cheer, tint: ZM.good)
                    } else {
                        line(.clock, "Minden megvan, amit most tehetsz", "", tint: ZM.ink3)
                    }
                }
                if let l = store.errorLine { Text(l).font(.footnote).foregroundStyle(ZM.ink2) }
            }
        }
    }

    private func next(_ n: SzHabitView) -> some View {
        let target = n.derived ? SzLogTarget.of(metric: n.metric) : nil
        return HStack(spacing: 12) {
            Text(n.title).font(.headline).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Most jön: \(n.title)" + ((n.anchorCopy ?? n.sourceLine).map { ", \($0)" } ?? ""))
            Spacer(minLength: 4)
            if !n.derived {
                ZMRoundButton(.check, label: "Megvan: \(n.title), \(n.accessibilityState), koppints a pipáláshoz", kind: .prominent) {
                    Task { await store.tick(n.key) }
                }
            } else if let target {
                ZMRoundButton(.plus, label: "Rögzítem: \(n.title), \(n.accessibilityState), koppints a rögzítéshez", kind: .prominent) {
                    onOpenLog(target)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).fill(ZM.sunk))
    }

    private func line(_ g: ZMGlyph, _ title: String, _ sub: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            ZMGlyphView(g, size: 18).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).fill(ZM.sunk))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Szakértők

struct ZMMaSzakertok: View {
    private static let zoom = "szakertok-card"
    let store: SzakertokStore
    @State private var pageOpen = false
    @State private var todayOpen = false
    @Environment(RitmusRouter.self) private var router: RitmusRouter?

    var body: some View {
        Group {
            if let today = store.today { card(SzMaDigest(today.cards)).vkZoomSource(Self.zoom) }
            else if let line = store.errorLine { Text(line).font(.footnote).foregroundStyle(ZM.ink2).padding(.horizontal, 4) }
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
    }

    private func card(_ d: SzMaDigest) -> some View {
        let e = (d.lead ?? d.experiment)?.expert ?? .boop
        return ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Button { pageOpen = true } label: {
                    HStack(spacing: 8) {
                        ZMLabel("Szakértők")
                        if e != .boop { ZMChip(e.name) }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Szakértők" + (e == .boop ? "" : ", \(e.name)"))
                .accessibilityHint("Megnyitja a szakértők oldalát")
                if let lead = d.lead {
                    let t = SzakertokMaCard.copy(lead, allAnswered: d.allAnswered)
                    Button { todayOpen = true } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(t.label).font(.footnote.weight(.semibold)).foregroundStyle(ZM.ink2)
                            Text(t.text).font(.system(.title3, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Megnyitja a szakértők mai kártyáit")
                }
                graphic(d)
                if let lead = d.lead { actions(lead) }
                if d.more > 0 {
                    Button { todayOpen = true } label: {
                        ZMChip("+\(d.more)").frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(ZMPressStyle(tick: false))
                    .accessibilityLabel("+\(d.more) további ma")
                    .accessibilityHint("Megnyitja a szakértők mai kártyáit")
                }
                if let l = store.errorLine { Text(l).font(.footnote).foregroundStyle(ZM.ink2) }
            }
        }
    }

    @ViewBuilder private func graphic(_ d: SzMaDigest) -> some View {
        if let c = d.experiment, let days = c.days, let n = c.dayIndex {
            let total = c.totalDays ?? days.count
            VStack(alignment: .leading, spacing: 6) {
                ZMTicks(Double(n) / Double(max(total, 1)), count: max(total, 1)).frame(height: 14)
                Text(c.title ?? "Kísérlet").font(.footnote).foregroundStyle(ZM.ink2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(c.title ?? "Kísérlet") · \(n). nap a \(szBol(total))")
        } else if let r = d.record {
            HStack(spacing: 5) {
                ForEach(Array(r.enumerated()), id: \.offset) { _, hit in
                    Circle().fill(hit ? ZM.glacier : Color.clear).overlay(Circle().strokeBorder(ZM.glacier.opacity(0.6)))
                        .frame(width: 11, height: 11)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Jóslatok: \(szRecordLabel(r))")
        }
    }

    @ViewBuilder private func actions(_ c: SzCardData) -> some View {
        let tick: (Bool) -> Void = { did in Task { await store.tick(did: did) } }
        switch c.kind {
        case .tick where !c.answered:
            HStack(spacing: 12) {
                ZMRoundButton(.check, label: "Igen", kind: .prominent) { tick(true) }
                ZMRoundButton(.close, label: "Nem", kind: .quiet) { tick(false) }
            }
        case .tick: ZMRoundButton(.plus, label: "Rögzítem a mérést", kind: .prominent) { todayOpen = true }
        case .experimentResult where !c.answered: ZMButton("Döntök") { todayOpen = true }
        case .confirm where !c.answered: ZMRoundButton(.pen, label: "Válaszolok", kind: .prominent) { todayOpen = true }
        case .experimentOffer where !c.answered: ZMButton("Megnézem a próbát") { todayOpen = true }
        case .waiting where !c.ready:
            if let router { ZMRoundButton(.pen, label: "Reggeli kérdés kitöltése", kind: .prominent) { router.open(.checkin) } }
        default: EmptyView()
        }
    }
}

// MARK: - Rutin

struct ZMMaRutinTile: View {
    let card: RutinMaCard
    let tap: () -> Void
    var body: some View {
        ZMTapTile(.milk, label: "\(card.eyebrow). \(card.title). \(card.line)", hint: "Megnyitja a Rutint", action: tap) {
            HStack(spacing: 14) {
                ZMCoin(coinText, label: nil, progress: card.target, size: 58)
                VStack(alignment: .leading, spacing: 3) {
                    ZMLabel(card.eyebrow)
                    Text(card.title).font(.headline).foregroundStyle(ZM.ink).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
        }
    }
    private var coinText: String {
        switch card.state {
        case .active(let w, _): "\(w)"
        case .halfDone(let s): "\(s)"
        case .ended: "kész"
        default: "R"
        }
    }
}

struct ZMMaRutinScene: View {
    let overview: EvadOverview
    let tap: () -> Void
    var body: some View {
        let h = overview.head, p = overview.pillars
        ZMTapTile(.milk, padding: 16, label: "Rutin, \(h.week). hét a \(h.weeks)-ből. \(h.title)", hint: "Megnyitja a Rutint", action: tap) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    ZMLabel("Rutin")
                    Spacer(minLength: 0)
                }
                Text(h.title).font(.system(.title2, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 4) {
                    ForEach(1...max(h.weeks, 1), id: \.self) { i in
                        Capsule().fill(i < h.week ? ZM.glacier : (i == h.week ? ZM.glacier.opacity(0.55) : ZM.sunk))
                            .frame(height: i == h.week ? 10 : 6)
                    }
                }
                .accessibilityHidden(true)
                HStack(alignment: .top, spacing: 0) {
                    figure(p.food.trainDayKcal.map { maThousands($0) } ?? "–", "kcal edzésnapon")
                    figure(p.sleep.needMin.map { "\($0 / 60) ó \($0 % 60) p" } ?? "–", p.sleep.bedtime.map { "alvás · \($0)" } ?? "alvás")
                    figure("\(p.block.gymDays.count)×", "edzés a héten")
                }
            }
        }
    }
    private func figure(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.system(.title3, design: .rounded).weight(.light)).monospacedDigit().foregroundStyle(ZM.ink)
            Text(l).font(.caption).foregroundStyle(ZM.ink2).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - A heted · Heti tanulás

struct ZMMaHeted: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    var body: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        ZMTapTile(.slate, padding: 18, label: "A heted, \(store.range). \(week.memoir?.title ?? "Átnézzük a hetedet")",
                  hint: "Megnyitja a heti átnézést", action: onOpen) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) { ZMLabel("A heted"); ZMChip(store.range); Spacer() }
                Text(week.memoir?.title ?? "Átnézzük a hetedet").font(.system(.title2, design: .serif).weight(.medium))
                    .foregroundStyle(ZM.onSlate).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    if steps > 0 { ZMCoin("\(done)/\(steps)", label: nil, progress: Double(done) / Double(steps), style: .outline, size: 60) }
                    VStack(alignment: .leading, spacing: 4) {
                        if !week.asks.isEmpty {
                            Text("\(week.asks.count) kérdés").font(.headline).foregroundStyle(ZM.onSlate)
                                .accessibilityLabel("\(week.asks.count) gyors kérdés vár. \(ahWaitingLine(week))")
                        }
                        if store.streak > 0 {
                            HStack(spacing: 4) {
                                ZMGlyphView(.flame, size: 13)
                                Text("\(store.streak)").font(.caption.weight(.semibold)).monospacedDigit()
                            }
                            .foregroundStyle(ZM.onSlate2)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(store.streak) hete egyhuzamban")
                        }
                    }
                    Spacer(minLength: 0)
                    ZMGlyphView(.play, size: 20, weight: 1.9).foregroundStyle(ZM.slateA)
                        .frame(width: 44, height: 44).background(Circle().fill(ZM.onSlate))
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

struct ZMMaTanulas: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void

    /// What the card says aloud: the old headline, the range, the base before → after and the suspicious-day question.
    private var spoken: String {
        var parts = ["Heti tanulás, \(tdWeekRange(card.weekStart))", tdCardHeadline(card),
                     "\(tdKcal(card.appliedBaseKcal - card.stepKcal)) kcalról \(tdKcal(card.appliedBaseKcal)) kcalra"]
        if let line = tdSuspiciousLine(card) { parts.append(line) }
        return parts.joined(separator: ". ")
    }

    var body: some View {
        ZMTile(.slate, padding: 18) {
            HStack(alignment: .center, spacing: 12) {
                Button(action: onOpen) {
                    HStack(alignment: .center, spacing: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            ZMGlyphView(.calendar, size: 16).foregroundStyle(ZM.onSlate2)
                            weekBar
                        }
                        // the base moved by this many kcal; no good or bad is known for a base, so the arrow stays plain
                        HStack(alignment: .center, spacing: 8) {
                            ZMNumeral(tdSigned(card.stepKcal), size: 46)
                            if card.stepKcal != 0 { ZMTestArrow(up: card.stepKcal > 0, size: 22).foregroundStyle(ZM.onSlate) }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
                .accessibilityHint("Megnyitja a heti tanulás részleteit")
                ZMRoundButton(.check, label: "Rendben, elrejtem", hint: "Elrejti a heti tanulás kártyáját",
                              kind: .onSlate, action: onDismiss)
            }
        }
    }

    /// The week as seven slices: the days the learning could use are filled.
    private var weekBar: some View {
        HStack(spacing: 3) {
            ForEach(0..<7, id: \.self) { i in
                Capsule().fill(i < card.usableDays ? ZM.onSlate : ZM.onSlate.opacity(0.22)).frame(width: 7, height: 16)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - A nap íve (the ridge)

/// „A nap íve": Atlas's predicted energy for the day as a mountain ridge, the „most" marker, the day's check-ins as dots
/// on the crest, and the latest energy answer in the ring. The curve is `brief.energy.hourly` — with no curve there is
/// no tile (never an invented one); the check-ins are the Ritmus ledger's own.
struct ZMMaRidgeTile: View {
    let brief: Brief
    let day: String
    let today: Bool
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.dynamicTypeSize) private var type

    private var hourly: [Double] { brief.energy.hourly }

    private var checkIns: [LedgerCheckIn] {
        (ritmus?.ledger.ledger(for: day).checkIns ?? []).sorted { $0.capturedAt < $1.capturedAt }
    }

    /// The latest check-in that answered the energy question.
    private var latest: (value: Int, time: String)? {
        guard let ritmus, let c = checkIns.last(where: { $0.values["energy"] != nil }), let v = c.values["energy"] else { return nil }
        return (v, CheckinFlow.clock(c.capturedAt, ritmus.calendar))
    }

    private var dots: [ZMRidge.Dot] {
        guard let ritmus else { return [] }
        return checkIns.map { ZMRidge.Dot(id: $0.id.uuidString, hour: EnergyCurveGeometry.hour(of: $0.capturedAt, calendar: ritmus.calendar)) }
    }

    private var nowHour: Double? {
        guard today, let ritmus else { return nil }
        return EnergyCurveGeometry.hour(of: BoopClock.now(), calendar: ritmus.calendar)
    }

    /// The hour Atlas expects the day's peak (06:00 is index 0).
    private var peakHour: Int? {
        guard let i = hourly.indices.max(by: { hourly[$0] < hourly[$1] }) else { return nil }
        return Int(EnergyCurveGeometry.startHour) + i
    }

    var body: some View {
        if hourly.count > 1 {
            ZMTile(.topic(.energy), padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    // the ridge draws the day, the dial the last answer: no title, no peak chip, no caption
                    HStack(alignment: .center, spacing: 14) {
                        ZMGlyphView(.wave, size: 18).foregroundStyle(ZMTopic.energy.ink)
                        Spacer(minLength: 4)
                        ring
                    }
                    ZMRidge(hourly: hourly, now: nowHour, dots: dots, height: 92)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        }
    }

    private var ring: some View {
        ZMDial(value: latest.map { Double($0.value) }, max: 10, text: latest.map { "\($0.value)" } ?? "–",
               word: latest?.time, size: 84)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var spoken: String {
        var parts = ["A nap íve. Atlas várható energiagörbéje"]
        if let peakHour { parts[0] += ", a csúcs \(peakHour) óra körül" }
        if let latest { parts.append("Legutóbbi energia-válaszod \(latest.value) a tízből, \(latest.time)-kor") }
        else { parts.append("Még nincs energia-válasz") }
        if !checkIns.isEmpty { parts.append("\(checkIns.count) bejelentkezés") }
        return parts.joined(separator: ". ")
    }
}

/// „A heted előrejelzése" (round 2, the reference's weather grid): the week's load verdicts from the capacity model
/// (`GET /api/capacity/week`) as weather — laza = derült, rendben = fátyolfelhő, szoros = szél, túl sok = hófúvás.
/// Shown only when at least one day of the week knows the calendar; one tap opens the week's Átrendezés page.
struct ZMMaForecastTile: View {
    let week: KapacitasWeek
    let today: String
    let onOpen: () -> Void

    private static let short = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    private static let long = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]

    private var todayDay: KapacitasWeekDay? { week.days.first { $0.date == today } }

    var body: some View {
        ZMTapTile(.slate, label: spoken, hint: "Megnyitja a heted átrendezését", action: onOpen) {
            VStack(alignment: .leading, spacing: 14) {
                ZMLabel("A heted előrejelzése")
                HStack(spacing: 0) {
                    ForEach(Array(week.days.prefix(7).enumerated()), id: \.offset) { i, d in
                        column(i, d)
                    }
                }
            }
        }
    }

    private func column(_ i: Int, _ d: KapacitasWeekDay) -> some View {
        let isToday = d.date == today
        let past = d.date < today
        return VStack(spacing: 6) {
            Text(Self.short[min(i, 6)]).font(.caption2.weight(.semibold)).zmInk(isToday ? .primary : .secondary)
            ZStack {
                if isToday { Circle().fill(ZM.onSlate.opacity(0.16)).frame(width: 36, height: 36) }
                ZMWeatherGlyph(ZMDayWeather.kind(verdict: d.verdict), size: 22, weight: 1.5)
                    .foregroundStyle(ZM.onSlate)
            }
            .frame(height: 36)
        }
        .frame(maxWidth: .infinity)
        .opacity(past ? 0.5 : 1)
    }

    private var spoken: String {
        var parts = ["A heted előrejelzése"]
        for (i, d) in week.days.prefix(7).enumerated() where d.calendarKnown {
            parts.append("\(Self.long[min(i, 6)]): \(d.label)" + (d.date == today ? ", ma" : ""))
        }
        return parts.joined(separator: ". ")
    }
}
