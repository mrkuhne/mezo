import SwiftUI
import BoopCore
import BoopDesign

/// The Rutin page in Porcelán (row 27, `mezo-r36n9.421.32`). The same stores, the same wizard, the same close and stop
/// actions and the same confirmations, word for word, as `RutinPage`; only the look is new:
/// glance = the lead scene card (the season's name and dates, the week dial, the pace) · explore = the weight course,
/// the three parts of the Rutin on one read-only shelf, the two chains · the two actions at the foot.
struct PRutinPage: View {
    let hub: RutinHub
    @Environment(EvadStore.self) private var store: EvadStore?
    /// The Súly snapshot: the latest weigh-in shown beside the trend (mezo-r36n9.337).
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @Environment(\.planClient) private var plan
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The training block running now (mezo-r36n9.357): the close dialog offers to stop it too; nil = none runs.
    @State private var runningBlock: WireBlock?
    @State private var launch: RutinLaunch?
    @State private var confirmClose = false
    @State private var confirmStopBlock = false
    @State private var closing = false
    @State private var problem: String?
    @State private var szokasokRoom = false

    var body: some View {
        PRutinBackPage(onClose: { dismiss() }) {
            if let o = overview {
                content(o)
            } else if loading {
                skeleton
            } else if let failed = failure {
                status(failed)
            } else {
                empty
            }
        }
        .fullScreenCover(item: $launch) { l in RutinWizardCover(launch: l, hub: hub) }
        .navigationDestination(isPresented: $szokasokRoom) { if let szokasok { SzokasokDoor.room(store: szokasok) } }
        .confirmationDialog("Lezárod a Rutint?", isPresented: $confirmClose, titleVisibility: .visible) {
            if let block = runningBlock {
                Button("Lezárom az edzésblokkal együtt", role: .destructive) { Task { await close(stopping: block) } }
                    .accessibilityHint("A Rutin és az edzésblokkod (\(block.title)) is ma véget ér")
                Button("Csak a Rutint zárom le") { Task { await close(stopping: nil) } }
                    .accessibilityHint("Az edzésblokk fut tovább, az Edzésben továbbra is látod a napjait")
            } else {
                Button("Lezárom", role: .destructive) { Task { await close(stopping: nil) } }
            }
            Button("Mégse", role: .cancel) {}
        } message: {
            if let block = runningBlock {
                Text("A Rutin ma véget ér. Az edzésblokkod (\(block.title)) még fut: ha nem állítod le, az Edzés továbbra is mutatja a napjait. Az adataid megmaradnak.")
            } else {
                Text("A Rutin ma véget ér. Az adataid megmaradnak.")
            }
        }
        .confirmationDialog("Leállítod az edzésblokkot?", isPresented: $confirmStopBlock, titleVisibility: .visible) {
            Button("Leállítom", role: .destructive) { Task { await stopBlock() } }
            Button("Mégse", role: .cancel) {}
        } message: { Text("Ma véget ér, az Edzés nem mutat több napot belőle. Az eddigi edzéseid megmaradnak.") }
        .task {
            await store?.load(); await suly?.load()
            runningBlock = try? await plan?.runningBlock()
            #if DEBUG
            if PRutinPreview.state == "block" { runningBlock = PRutinPreview.block }
            #endif
        }
    }

    // MARK: State (a DEBUG still can force one: `-pRutinState loading|empty|offline|failed|block`)

    private var overview: EvadOverview? {
        #if DEBUG
        if ["loading", "empty", "offline", "failed", "block"].contains(PRutinPreview.state) { return nil }
        #endif
        return store?.overview
    }
    private var loading: Bool {
        #if DEBUG
        if PRutinPreview.state == "loading" { return true }
        if PRutinPreview.state != nil { return false }
        #endif
        return store?.loading ?? false
    }
    private var failure: PlanFetchError? {
        #if DEBUG
        switch PRutinPreview.state {
        case "offline": return .offline
        case "failed": return .server
        case "empty", "block": return nil
        default: break
        }
        #endif
        return store?.problem
    }

    /// „Ma mérve 81,6 kg" / „3 napja mérve 81,6 kg" from the Súly snapshot; nil before it loads or with no weigh-in.
    private var latestLine: String? {
        let r = weightReading(suly?.snapshot, today: testDay(Date()))
        return PRutinLines.latest(kg: r.latestKg, daysAgo: r.lastWeighInDaysAgo)
    }

    // MARK: The running Rutin

    @ViewBuilder private func content(_ o: EvadOverview) -> some View {
        lead(o)
        if store?.offline == true, let age = store?.ageText {
            Text(age).font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
        if let kg = o.weight.kgPerWeek { weight(o, kgPerWeek: kg) }
        pillars(o)
        if SzokasokFeature.enabled, let szokasok { PRutinChainsTile(store: szokasok) { szokasokRoom = true } }
        VStack(alignment: .leading, spacing: 12) {
            if let problem { problemLine(problem) }
            PCPrimaryButton("Rutin módosítása", symbol: "pencil") { launch = hub.modifyLaunch(o.season) }
            PCSecondaryButton(closing ? "Lezárom…" : "Rutin lezárása", destructive: true) { confirmClose = true }
                .disabled(closing)
        }
    }

    /// The hero: the season's name and dates beside the figure; the week dial and the pace on the white panel.
    private func lead(_ o: EvadOverview) -> some View {
        let h = o.head
        let pace = PRutinLines.pace(h.status)
        return PCSceneCard(hue: PRutin.hue, scene: "cel", object: "pc-obj-test", fallback: "target", height: 150) {
            VStack(alignment: .leading, spacing: 6) {
                Text(h.title).font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(PRutinLines.dates(start: o.season.startDate, end: o.season.endDate))
                    .font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
        } foot: {
            let dial = PCDial(value: Double(h.week), max: Double(max(h.weeks, 1)), hue: PRutin.hue, size: 64,
                              valueText: "\(h.week).", accessibilityName: "Rutin")
            Group {
                if typeSize.isAccessibilitySize {
                    // the largest sizes: one under the other, the pace as words that may wrap
                    VStack(alignment: .leading, spacing: 8) {
                        dial
                        Text("hét / \(h.weeks)").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Text(pace).font(PCFont.bodyStrong).foregroundStyle(PRutin.hue.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(spacing: 14) {
                        dial
                        VStack(alignment: .leading, spacing: 6) {
                            Text("hét / \(h.weeks)").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            PCStatusPill(pace, hue: PRutin.hue)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(h.week). hét a \(h.weeks)-ból. \(pace)")
        }
    }

    /// The weight course the Rutin plans, read-only: the trend and the last weigh-in over the drawn line.
    private func weight(_ o: EvadOverview, kgPerWeek: Double) -> some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 12) {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                          : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                layout {
                    Text("Súlyod").pcLabel()
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                    VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                        Text(PRutinLines.trend(o.weight.trendKg)).font(PCFont.number(17, .semibold, relativeTo: .headline))
                            .foregroundStyle(PC.ink)
                        if let l = latestLine { Text(l).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                    }
                }
                .accessibilityElement(children: .combine)
                PCSpark(values: PRutinLines.course(kgPerWeek: kgPerWeek, weeks: o.head.weeks), hue: PRutin.hue)
                    .frame(height: 80)
                    .accessibilityHidden(true)
            }
        }
    }

    /// The Rutin's three parts on one read-only shelf; each in its own area's colour, on its mark only.
    private func pillars(_ o: EvadOverview) -> some View {
        let p = o.pillars
        return PCWell(padding: 0, radius: PC.tileRadius) {
            VStack(spacing: 0) {
                pillar("dumbbell.fill", .load, p.block.title ?? "Edzésblokk",
                       PRutinLines.block(gymDays: p.block.gymDays.count, sport: p.block.sport.count),
                       PRutinLines.weekFraction(week: o.head.week, weeks: o.head.weeks))
                PCRule()
                pillar("fork.knife", .food, "Étel",
                       PRutinLines.food(train: p.food.trainDayKcal, rest: p.food.restDayKcal, protein: p.food.proteinG)
                        .replacingOccurrences(of: " kcal", with: "\u{00A0}kcal").replacingOccurrences(of: " g ", with: "\u{00A0}g "), nil)
                PCRule()
                pillar("moon.fill", .lavender, "Alvás",
                       PRutinLines.sleep(needMin: p.sleep.needMin, bedtime: p.sleep.bedtime),
                       PRutinLines.sleepFraction(avgMin: p.sleep.avgMin, needMin: p.sleep.needMin))
            }
            .padding(.vertical, 4)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A Rutinod")
    }

    private func pillar(_ symbol: String, _ hue: PCHue, _ title: String, _ line: String, _ fraction: Double?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PCShelfRow(symbol: symbol, hue: hue, title: title, line: line.isEmpty ? nil : line)
            if let fraction {
                PCBar(fraction: fraction, hue: hue, height: 6).padding(.leading, 66).padding(.trailing, 16).padding(.bottom, 12)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Loading, failure, no Rutin

    private var skeleton: some View {
        VStack(alignment: .leading, spacing: PC.groupGap) {
            PCBone(height: 230, radius: PC.tileRadius)
            PCBone(height: 150, radius: PC.tileRadius)
            PCBone(height: 190, radius: PC.tileRadius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a Rutinodat")
    }

    /// No overview and the server could not be read: one line and a retry (the old page showed „Nincs futó Rutinod").
    private func status(_ error: PlanFetchError) -> some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            HStack(spacing: 12) {
                PCGlyphSeat(error == .offline ? "wifi.slash" : "exclamationmark.triangle.fill", hue: .neutral, size: 40)
                Text(evadErrorText(error)).font(PCFont.body).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                PCRoundButton("arrow.clockwise", label: "Újra") { Task { await store?.load(force: true) } }
            }
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: PC.groupGap) {
            PCSceneCard(hue: PRutin.hue, scene: "tervez", object: "pc-obj-test", fallback: "sparkles", height: 150) {
                Text("Nincs futó Rutinod").font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 12) {
                if let problem { problemLine(problem) }
                PCPrimaryButton("Építsük fel", symbol: "plus") { launch = hub.startLaunch() }
            }
            // A block left running without a Rutin (mezo-r36n9.357): Edzés no longer ends blocks, so it is ended here.
            if let block = runningBlock {
                PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top, spacing: 12) {
                            PCGlyphSeat("dumbbell.fill", hue: .load, size: 38)
                            Text("Még fut egy edzésblokkod (\(block.title)), ezért az Edzés mutatja a napjait.")
                                .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        PCSecondaryButton(closing ? "Leállítom…" : "Leállítom az edzésblokkot", destructive: true) {
                            confirmStopBlock = true
                        }
                        .disabled(closing)
                    }
                }
            }
        }
    }

    private func problemLine(_ text: String) -> some View {
        Text(text).font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Actions (the old page's, unchanged)

    /// Closes the Rutin and, when `block` is given, the running training block with it (mezo-r36n9.357).
    func close(stopping block: WireBlock?) async {
        guard let season = store?.overview?.season else { return }
        closing = true; problem = nil
        defer { closing = false }
        let plan = self.plan
        do throws(PlanFetchError) {
            let outcome = try await RutinClose.run(
                closeSeason: { () async throws(PlanFetchError) in try await hub.close(season) },
                blockId: block?.id,
                closeBlock: { (id: String) async throws(PlanFetchError) in
                    guard let plan else { throw .offline }
                    _ = try await plan.closeBlock(id: id, selfEval: nil)
                })
            await store?.load(force: true)
            switch outcome {
            case .done: dismiss()
            case .blockStillRunning:
                runningBlock = try? await plan?.runningBlock()
                problem = "A Rutin lezárult, de az edzésblokkot nem sikerült leállítani. Próbáld újra lent."
            }
        } catch { problem = evadErrorText(error) }
    }

    /// Ends a block that runs without a Rutin (mezo-r36n9.357).
    func stopBlock() async {
        guard let block = runningBlock, let plan else { problem = evadErrorText(.offline); return }
        closing = true; problem = nil
        defer { closing = false }
        do throws(PlanFetchError) {
            _ = try await plan.closeBlock(id: block.id, selfEval: nil)
            runningBlock = nil
        } catch {
            problem = error == .offline ? evadErrorText(error) : "Az edzésblokkot nem sikerült leállítani. Próbáld újra később."
        }
    }
}

/// The two chains at a glance (spec §4.9), as the old page's tile: a small dial and the streak each; a tap opens
/// the Szokások page.
struct PRutinChainsTile: View {
    let store: HabitStore
    let open: () -> Void

    var body: some View {
        let chains = Array(store.chains.filter(\.isActive).prefix(2))
        Button(action: open) {
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Szokások").font(PCFont.tile).foregroundStyle(PC.ink)
                        Spacer(minLength: 8)
                        PCSymbol("arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(PC.actionText)
                            .frame(width: 40, height: 40).background(Circle().fill(PC.actionSoft)).accessibilityHidden(true)
                    }
                    if chains.allSatisfy({ $0.habits.isEmpty }) {
                        Text("Még nincs láncod. Építs egyet a reggeledre vagy az estédre.").font(PCFont.footnote)
                            .foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    } else {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 12) { ForEach(chains, id: \.key) { half($0) } }
                            VStack(alignment: .leading, spacing: 12) { ForEach(chains, id: \.key) { half($0) } }
                        }
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityHint("Megnyitja a Szokások szobát")
    }

    private func half(_ c: SzChainView) -> some View {
        let h = PSz.hue(c.hue)
        let days = c.streak?.streakDays ?? 0
        return HStack(spacing: 10) {
            PCDial(value: Double(c.done), max: Double(max(c.total, 1)), hue: h, size: 48, valueText: "\(c.done)/\(c.total)",
                   accessibilityName: c.title)
            VStack(alignment: .leading, spacing: 4) {
                Text(c.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2).minimumScaleFactor(0.8)
                HStack(spacing: 4) {
                    PCSymbol(days == 0 ? "arrow.counterclockwise" : "flame.fill").font(.caption.weight(.semibold))
                        .foregroundStyle(days == 0 ? PC.ink3 : h.strong)
                    if days > 0 {
                        Text("\(days)").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.title), \(c.done) kész a \(c.total)-ból. \(PSzWeekBeads.spoken(c.streak))")
    }
}

#if DEBUG
/// Stills: `-pMaOpen rutin` opens the page from Ma; `-pRutinState loading|empty|offline|failed|block` forces a state.
enum PRutinPreview {
    static var state: String? { UserDefaults.standard.string(forKey: "pRutinState") }
    static var block: WireBlock? {
        let json = #"{"id":"preview-block","title":"Erő · 8 hét","status":"ACTIVE","weeks":8,"currentWeek":3,"phaseCurve":[]}"#
        return try? JSONDecoder().decode(WireBlock.self, from: Data(json.utf8))
    }
}
#endif
