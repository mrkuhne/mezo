import SwiftUI
import BoopCore
import BoopDesign

// **Ma, the lower cards in the gauge line** — Heti tanulás, A heted, Rutin (card and scene), Szokások, Szakértők.
// Every one is a glass tile drawn like the three scores at the top: a thin half-circle arc with a knob, a big thin
// number, at most one short label. The words a gauge or a colour already says live in the accessibility labels.

// MARK: - The shared gauge

/// One half-circle gauge with its number sitting in the bowl (the `ParaMaScores` dial, reusable).
private struct ParaGauge: View {
    let value: Double
    let top: Double
    var band: ClosedRange<Double>? = nil
    var hue: Color = .white
    var center: String? = nil
    var empty = false
    var height: CGFloat = 60
    var maxWidth: CGFloat = 112

    var body: some View {
        ParaLoadGauge(value: value, top: top, band: band, hue: hue, empty: empty)
            .frame(height: height).frame(maxWidth: maxWidth)
            .overlay(alignment: .bottom) {
                if let center {
                    Text(center).font(.prNumberSmall).monospacedDigit().foregroundStyle(empty ? PR.ink3 : PR.ink)
                        .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText()).offset(y: 6)
                }
            }
            .accessibilityHidden(true)
    }
}

/// A gauge with a short label under it, as a column.
private struct ParaGaugeColumn: View {
    let gauge: ParaGauge
    var label: String? = nil
    var body: some View {
        VStack(spacing: 4) {
            gauge
            if let label {
                Text(label).font(.prLabel).foregroundStyle(PR.ink2).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// One thin line (a capsule track and its fill): the quiet way a tile says how far along something is.
private struct ParaThinBar: View {
    let value: Double
    var hue: Color = PR.regeneracio
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.16))
                Capsule().fill(hue).frame(width: max(geo.size.width * min(max(value, 0), 1), 3))
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

private func paraKg(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }

// MARK: - Heti tanulás

/// The weekly lesson, one line: its question, and a tiny ± mark that says whether this week's step is up or down.
/// Everything else (dates, numbers) is for VoiceOver and the page. „Rendben” (hide) is the round ✕.
struct ParaTanulasTile: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        let step = card.stepKcal
        PRTile(.glass, openLabel: "Heti tanulás megnyitása", onOpen: onOpen) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Mennyit égetsz valójában").font(.prHeadline).foregroundStyle(PR.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 46)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 12) {
                    stepMark(step)
                    Spacer(minLength: 0)
                    PRRoundButton("xmark", label: "Rendben, elrejtem a kártyát", action: onDismiss)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Heti tanulás, \(tdWeekRange(card.weekStart)). \(tdCardHeadline(card)). \(card.usableDays) jó nap a hétből, "
                            + "\(tdSigned(step)) kcal, az új alap \(tdKcal(card.appliedBaseKcal)) kcal, az előző \(tdKcal(card.appliedBaseKcal - step)) kcal volt."
                            + (tdSuspiciousLine(card).map { " \($0)" } ?? ""))
    }

    /// A tiny ± bar: the fill grows to the right (more burned than thought) or to the left (less), around a centre tick.
    private func stepMark(_ step: Int) -> some View {
        let hue = step > 0 ? PR.better : step < 0 ? PR.worse : PR.ink3
        let f = min(Double(abs(step)) / 300, 1)
        return HStack(spacing: 8) {
            Image(systemName: step > 0 ? "plus" : step < 0 ? "minus" : "equal").font(.system(size: 12, weight: .semibold)).foregroundStyle(hue)
            GeometryReader { geo in
                let half = geo.size.width / 2
                ZStack {
                    Capsule().fill(.white.opacity(0.16))
                    Capsule().fill(hue).frame(width: max(half * f, step == 0 ? 0 : 4)).frame(width: half, alignment: step >= 0 ? .leading : .trailing)
                        .offset(x: step >= 0 ? half / 2 : -half / 2)
                    Rectangle().fill(PR.ink3).frame(width: 1, height: 9)
                }
            }
            .frame(width: 72, height: 9)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - A heted

/// The Monday scene: the steps done as a gauge, what the week was called, what waits, the streak. The corner arrow
/// is „Kezdjük / Folytatom”.
struct ParaHetedTile: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let hasHeti = ahHasHeti(store, testadatok)
        let steps = store.steps(hasHeti: hasHeti), done = store.done(hasHeti: hasHeti)
        let title = week.memoir?.title ?? "Átnézzük a hetedet"
        let waiting = week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár"
        let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        PRTile(.glass, openLabel: done > 0 ? "A heted folytatása" : "A heted kezdése", onOpen: onOpen) {
            stack {
                ParaGaugeColumn(gauge: ParaGauge(value: Double(done), top: Double(max(steps, 1)), hue: PR.alvas,
                                                 center: steps > 0 ? "\(done)/\(steps)" : "–", empty: steps == 0))
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 120)
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.range).font(.prCaption).foregroundStyle(PR.ink3)
                    // the generic title ("Átnézzük a hetedet") is only the section's name: it stays for VoiceOver
                    if week.memoir?.title != nil {
                        Text(title).font(.prHeadline).foregroundStyle(PR.ink).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                    if !week.asks.isEmpty {
                        Text(ahWaitingLine(week)).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                    if store.streak > 0 {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 11, weight: .medium))
                            Text("\(store.streak). hét sorban")
                        }
                        .font(.prCaption).foregroundStyle(PR.ink2)
                    }
                }
                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("A heted, \(store.range). \(title). \(steps > 0 ? "\(done) lépés kész a \(steps)-ből. " : "")\(waiting)."
                                + (store.streak > 0 ? " \(store.streak). hete sorban." : ""))
        }
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}

// MARK: - Rutin (the Ma card: where the Rutin stands, or the way to start it)

struct ParaRutinCard: View {
    let state: RutinCardState
    var overview: EvadOverview?
    let tap: () -> Void

    var body: some View {
        // the copy per state is the legacy card's, so the two faces never say different things
        let legacy = RutinMaCard(state: state, overview: overview, tap: tap)
        let bar: Bool = {
            switch state {
            case .active, .halfDone: true
            default: false
            }
        }()
        return PRTile(.glass, openLabel: state == .none || state == .ended ? "Rutin felépítése" : "Rutin megnyitása", onOpen: tap) {
            VStack(alignment: .leading, spacing: 12) {
                Text(bar ? "Rutin" : legacy.title).font(.prHeadline).foregroundStyle(PR.ink)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true).padding(.trailing, 46)
                if bar { ParaThinBar(value: legacy.target) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([legacy.eyebrow, legacy.title, legacy.line].filter { !$0.isEmpty }.joined(separator: ". "))
        }
    }
}

// MARK: - Rutin (the running one: weeks, weight, the three pillars)

struct ParaRutinTile: View {
    let overview: EvadOverview
    let tap: () -> Void

    var body: some View {
        let h = overview.head, p = overview.pillars, wt = overview.weight
        let progress: Double? = {
            guard let start = wt.series.first?.kg, let now = wt.trendKg, let target = wt.targetKg, abs(start - target) > 0.05 else { return nil }
            return min(max((start - now) / (start - target), 0), 1)
        }()
        let sleep = p.sleep.needMin.map { "\($0 / 60) óra \($0 % 60) perc" } ?? "nincs adat"
        let kcal = p.food.trainDayKcal.map { "\($0) kalória edzésnapon" } ?? "nincs kalória"
        PRTile(.glass, openLabel: "Rutin megnyitása", onOpen: tap) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Rutin").font(.prHeadline).foregroundStyle(PR.ink).padding(.trailing, 46)
                ParaThinBar(value: Double(h.week) / Double(max(h.weeks, 1)))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Rutin, \(h.title). \(h.week). hét a \(h.weeks)-ből. "
                                + "Testsúly: " + (wt.trendKg.map { "\(paraKg($0)) kg" } ?? "még nincs adat")
                                + (wt.targetKg.map { ", cél \(paraKg($0)) kg" } ?? "")
                                + (progress.map { ", az út \(Int(($0 * 100).rounded())) százaléka megvan" } ?? "")
                                + ". \(kcal). Alvás: \(sleep)" + (p.sleep.bedtime.map { ", lefekvés \($0)" } ?? "")
                                + ". \(p.block.gymDays.count) edzés a héten.")
        }
    }
}

// MARK: - Szokások

/// Ma's habits: each chain a gauge (habits done of all) with its streak under it, the next habit as one row with its
/// one round button. The corner arrow opens the room; with no chain yet the tile is the way into the wizard.
struct ParaSzokasokCard: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    var now: () -> Date = { Date() }

    @State private var finishing = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        VStack(spacing: PR.gap) {
            if let pending = store.lancaidPending, !store.lancaidRunning { unfinished(pending) }
            if chains.allSatisfy({ $0.habits.isEmpty }) { empty } else { filled(chains) }
        }
    }

    private func hue(_ h: SzHue) -> Color { h == .evening ? PR.alvas : PR.terheles }

    /// The Rutin's chains could not all be created: how many are missing and one round retry.
    private func unfinished(_ plan: LancaidPlan) -> some View {
        let text = store.lancaidRemaining > 0 ? "\(store.lancaidRemaining) szokás még nem került be" : "Minden szokás bent van"
        return PRTile(.thin, padding: 14) {
            HStack(spacing: 12) {
                Text(text).font(.prLabel).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                PRRoundButton(finishing ? "ellipsis" : "arrow.clockwise", label: "Befejezem a láncaimat") {
                    finishing = true
                    Task { _ = await store.applyLancaid(plan); finishing = false }
                }
                .disabled(finishing)
            }
            .accessibilityElement(children: .contain)
        }
    }

    private var empty: some View {
        PRTile(.glass, openLabel: "Szokásláncok felépítése", onOpen: onOpenWizard) {
            HStack(spacing: 14) {
                ParaGauge(value: 0, top: 3, hue: PR.terheles, center: "+", empty: true).frame(width: 96)
                Text("Építsd fel a reggeli láncod").font(.prHeadline).foregroundStyle(PR.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 40)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Szokások. Építsd fel a reggeli láncod: három pici lépés, egymásra fűzve, kb. három perc.")
        }
    }

    private func filled(_ chains: [SzChainView]) -> some View {
        let lead = HabitChains.active(chains, now: now(), eveningFrom: store.eveningLead)
        let columns = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return PRTile(.glass, openLabel: "Szokások szobája", onOpen: onOpenRoom) {
            VStack(alignment: .leading, spacing: 12) {
                if store.phase == .offline {
                    Image(systemName: "wifi.slash").font(.system(size: 12, weight: .medium)).foregroundStyle(PR.ink3)
                        .padding(.trailing, 46).accessibilityLabel("Nincs net")
                }
                columns {
                    ForEach(Array(chains.prefix(2).enumerated()), id: \.element.key) { i, c in
                        if i > 0, !typeSize.isAccessibilitySize { Rectangle().fill(PR.faint).frame(width: 1).padding(.vertical, 14) }
                        chain(c)
                    }
                }
                if let lead {
                    PRDivider()
                    if let n = HabitChains.next(in: lead, after: store.lastTicked) { nextRow(n, hue: lead.hue) }
                    else if lead.isComplete { perfect(lead) }
                    else { waiting(lead) }
                }
                if let line = store.errorLine { Text(line).font(.prCaption).foregroundStyle(PR.ink3) }
            }
        }
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    /// Only the gauge ("3/5"); the chain's name, streak and week are for VoiceOver.
    private func chain(_ c: SzChainView) -> some View {
        let days = c.streak?.streakDays ?? 0
        return ParaGaugeColumn(gauge: ParaGauge(value: Double(c.done), top: Double(max(c.total, 1)), hue: hue(c.hue), center: "\(c.done)/\(c.total)"))
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(c.title), \(c.done) szokás kész a \(c.total)-ból, "
                                + (days == 0 ? "még nincs sorozat" : "\(days) napos sorozat")
                                + (c.streak?.forgivenThisWeek == true ? ", egy kihagyást ezen a héten elengedtünk" : "")
                                + weekSpoken(c))
    }

    private func weekSpoken(_ c: SzChainView) -> String {
        let w = c.streak?.week.map(\.state) ?? []
        guard w.count == 7 else { return "" }
        let done = w.filter { $0 == .done }.count
        return ". A héten \(done) nap kész"
    }

    private func nextRow(_ n: SzHabitView, hue h: SzHue) -> some View {
        let target = n.derived ? SzLogTarget.of(metric: n.metric) : nil
        let sub = (n.anchorCopy?.isEmpty == false ? n.anchorCopy : nil) ?? n.sourceLine
        return HStack(spacing: 12) {
            Text(n.title).font(.prBody).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(n.title + (sub.map { ". \($0)" } ?? ""))
            Spacer(minLength: 4)
            if !n.derived {
                PRRoundButton("checkmark", label: "\(n.title), \(n.accessibilityState), koppints a pipáláshoz") { Task { await store.tick(n.key) } }
            } else if let target {
                PRRoundButton("plus", label: "\(n.title), \(n.accessibilityState), koppints a rögzítéshez") { onOpenLog(target) }
            }
        }
    }

    private func perfect(_ c: SzChainView) -> some View {
        let cheer = c.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
        return HStack(spacing: 10) {
            Image(systemName: "checkmark.circle").font(.system(size: 22, weight: .light)).foregroundStyle(hue(c.hue)).accessibilityHidden(true)
            Text(c.hue.perfect).font(.prBody).foregroundStyle(PR.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.hue.perfect). Ünneplésül: \(cheer)")
    }

    /// Only habits that decide themselves later are left (the evening): nothing to tap now.
    private func waiting(_ c: SzChainView) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "clock").font(.system(size: 18, weight: .light)).foregroundStyle(PR.ink2).accessibilityHidden(true)
            Text("Most nincs több").font(.prLabel).foregroundStyle(PR.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Minden megvan, amit most tehetsz. A többi este dől el, vagy holnap reggel az alvásodból.")
    }
}

// MARK: - Szakértők

/// „Szakértők” on Ma: the same navigation as the legacy row (the experts' page, today's cards in a sheet), the card
/// itself drawn in the gauge line.
struct ParaSzakertokRow: View {
    private static let zoom = "szakertok-card"
    let store: SzakertokStore
    @State private var pageOpen = false
    @State private var todayOpen = false
    @Environment(RitmusRouter.self) private var router: RitmusRouter?

    var body: some View {
        Group {
            if let today = store.today {
                ParaSzakertokCard(cards: today.cards, errorLine: store.errorLine,
                                  onOpenPage: { pageOpen = true }, onOpenToday: { todayOpen = true },
                                  onTick: { did in Task { await store.tick(did: did) } },
                                  onCheckin: router.map { r in { r.open(.checkin) } })
                    .vkZoomSource(Self.zoom, radius: PR.radius)
            } else if let line = store.errorLine {
                Text(line).font(.prLabel).foregroundStyle(PR.ink2).padding(.horizontal, 4)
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
}

struct ParaSzakertokCard: View {
    let cards: [SzCardData]
    let errorLine: String?
    let onOpenPage: () -> Void
    let onOpenToday: () -> Void
    let onTick: (Bool) -> Void
    var onCheckin: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let d = SzMaDigest(cards)
        let e = (d.lead ?? d.experiment)?.expert ?? .boop
        let copy = d.lead.map { SzakertokMaCard.copy($0, allAnswered: d.allAnswered) }
        let gauge = progress(d, expert: e)
        let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        PRTile(.glass, openLabel: "Szakértők oldala", onOpen: onOpenPage) {
            VStack(alignment: .leading, spacing: 12) {
                stack {
                    if let gauge {
                        ParaGaugeColumn(gauge: gauge.gauge)
                            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 120)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(gauge.label)
                    }
                    if let copy {
                        Button(action: onOpenToday) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(copy.label).font(.prCaption).foregroundStyle(PR.ink3).multilineTextAlignment(.leading)
                                Text(copy.text).font(.prHeadline).foregroundStyle(PR.ink).multilineTextAlignment(.leading)
                                    .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: PR.touch, alignment: .leading)
                            .padding(.trailing, gauge == nil || typeSize.isAccessibilitySize ? 46 : 40)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PRPressStyle(scale: 0.985))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Szakértők, \(e.name). \(copy.label). \(copy.text)")
                        .accessibilityHint("Megnyitja a szakértők mai kártyáit")
                    } else {
                        Text("Hét szakértő figyel rád").font(.prHeadline).foregroundStyle(PR.ink).padding(.trailing, 46)
                    }
                }
                if d.lead != nil || d.more > 0 {
                    HStack(spacing: 10) {
                        if let lead = d.lead { actions(lead) }
                        Spacer(minLength: 0)
                        if d.more > 0 {
                            PRChip("+\(d.more)", action: onOpenToday)
                                .accessibilityLabel("\(d.more) további kártya ma")
                                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
                        }
                    }
                }
                if let errorLine { Text(errorLine).font(.prCaption).foregroundStyle(PR.ink3) }
            }
        }
    }

    /// The running experiment's day, else the prediction record; nothing when neither exists.
    private func progress(_ d: SzMaDigest, expert e: SzExpertKey) -> (gauge: ParaGauge, label: String)? {
        if let c = d.experiment, let days = c.days, let n = c.dayIndex {
            let total = c.totalDays ?? days.count
            return (ParaGauge(value: Double(n), top: Double(max(total, 1)), hue: e.light, center: "\(n)/\(total)"),
                    "\(c.title ?? "Kísérlet"): \(n). nap a \(szBol(total)). \(szDaysLabel(days))")
        }
        if let r = d.record, !r.isEmpty {
            let hits = r.filter { $0 }.count
            return (ParaGauge(value: Double(hits), top: Double(r.count), hue: e.light, center: "\(hits)/\(r.count)"),
                    "Jóslatok: \(szRecordLabel(r))")
        }
        return nil
    }

    @ViewBuilder private func actions(_ c: SzCardData) -> some View {
        switch c.kind {
        case .tick where !c.answered:
            PRRoundButton("checkmark", label: "Igen", action: { onTick(true) })
            PRRoundButton("xmark", label: "Nem", action: { onTick(false) })
        case .tick: PRRoundButton("arrow.right", label: "Rögzítem a mérést", action: onOpenToday)
        case .experimentResult where !c.answered: PRRoundButton("arrow.right", label: "Döntök", action: onOpenToday)
        case .confirm where !c.answered: PRRoundButton("arrow.right", label: "Válaszolok", action: onOpenToday)
        case .experimentOffer where !c.answered: PRRoundButton("arrow.right", label: "Megnézem a próbát", action: onOpenToday)
        case .waiting where !c.ready:
            if let onCheckin { PRRoundButton("arrow.right", label: "Reggeli kérdés kitöltése", action: onCheckin) }
        default: EmptyView()
        }
    }
}
