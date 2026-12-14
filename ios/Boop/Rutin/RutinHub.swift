import SwiftUI
import BoopCore
import BoopDesign

/// The Rutin release switch (spec §8): everything new hides behind it until the release flips `defaultOn`.
/// `-rutinEnabled YES|NO` overrides it on a test launch.
enum RutinFeature {
    static let defaultOn = true
    static var enabled: Bool {
        let d = UserDefaults.standard
        return d.object(forKey: "rutinEnabled") == nil ? defaultOn : d.bool(forKey: "rutinEnabled")
    }
}

/// One wizard launch: a fresh, a half-done or a modify draft.
struct RutinLaunch: Identifiable {
    let id = UUID()
    let draft: RutinDraft
    /// The page to open on (the summary when modifying); nil = where the draft left off.
    var startAt: Int? = nil
}

/// Where the Rutin lives in the app (mezo-r36n9.317): the half-done wizard on disk, how to build the wizard's model,
/// and closing a running Rutin. The season itself is `EvadStore`'s.
@MainActor @Observable final class RutinHub {
    private(set) var saved: RutinDraft?
    @ObservationIgnored let drafts: RutinDraftStore?
    @ObservationIgnored let evad: EvadClient?
    @ObservationIgnored private let make: @MainActor (RutinDraft) -> RTModel

    init(drafts: RutinDraftStore?, evad: EvadClient?, make: @escaping @MainActor (RutinDraft) -> RTModel) {
        self.drafts = drafts; self.evad = evad; self.make = make
        saved = drafts?.load()
    }

    func reload() { saved = drafts?.load() }
    func model(_ draft: RutinDraft) -> RTModel { make(draft) }

    /// A new Rutin, or the half-done one.
    func startLaunch() -> RutinLaunch { RutinLaunch(draft: saved ?? RutinDraft()) }
    /// „Módosítás": the running Rutin in the wizard, opened on the summary.
    func modifyLaunch(_ season: EvadSeason) -> RutinLaunch {
        if let saved, saved.seasonId == season.id { return RutinLaunch(draft: saved) }
        return RutinLaunch(draft: RutinDraft(modifying: season.draft, seasonId: season.id), startAt: RutinStep.flow.firstIndex(of: .jovahagy))
    }

    /// Boop's draft from the chat takes the half-done one's place (he was asked first when there was one).
    func chatLaunch(_ draft: RutinDraft) -> RutinLaunch {
        drafts?.save(draft)
        reload()
        return RutinLaunch(draft: draft, startAt: RutinStep.flow.firstIndex(of: .jovahagy))
    }

    func close(_ season: EvadSeason) async throws(PlanFetchError) {
        guard let evad else { throw .offline }
        _ = try await evad.close(id: season.id)
    }

    static func today(_ now: Date = Date()) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: now)
    }
    static func day(_ wire: String) -> String {
        let p = DateFormatter(); p.locale = Locale(identifier: "en_US_POSIX"); p.dateFormat = "yyyy-MM-dd"
        guard let d = p.date(from: wire) else { return wire }
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMM d."
        return f.string(from: d)
    }
}

/// The wizard as a full-screen page, wired to the app.
struct RutinWizardCover: View {
    let launch: RutinLaunch
    let hub: RutinHub
    var finished: () -> Void = {}
    @Environment(\.planClient) private var plan
    @Environment(EvadStore.self) private var evad: EvadStore?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Group {
            if let plan = plan.orPreview {
                RTWizard(model: hub.model(launch.draft), plan: plan, startAt: launch.startAt,
                         close: { hub.reload(); dismiss() },
                         done: {
                             hub.reload()
                             Task { await evad?.load(force: true) }
                             finished()
                             dismiss()
                         })
            }
        }
        .vkScheme()
    }
}

// MARK: - Ma card

struct RutinMaCard: View {
    let state: RutinCardState
    var overview: EvadOverview?
    let tap: () -> Void
    @State private var ring = 0.0
    var target: Double {
        switch state {
        case .none, .planned: 0
        case .halfDone(let step): Double(step) / Double(RutinStep.count)
        case .active(let w, let n): Double(w) / Double(max(n, 1))
        case .ended: 1
        }
    }
    var eyebrow: String {
        switch state {
        case .none: "Rutin"
        case .halfDone: "Rutin"   // the coin carries the step
        case .planned(let start): "Rutin · indul: \(RutinHub.day(start))"
        case .active: "Rutin"   // the coin carries the week
        case .ended: "Rutin"
        }
    }
    var title: String {
        switch state {
        case .none: "Építsük fel a Rutinod"
        case .halfDone: "Folytasd"
        case .planned: "Hamarosan indul a Rutinod"
        case .active: overview?.head.title ?? "A Rutinod"
        case .ended: "Jöhet a következő Rutin"
        }
    }
    var line: String {
        switch state {
        case .none: "Kb. 10 perc."
        case .halfDone: ""
        case .planned: [overview?.season.title, overview?.pillars.block.title].compactMap { $0 }.joined(separator: " · ")
        case .active:
            [overview?.pillars.food.trainDayKcal.map { "\($0)" }, overview?.pillars.food.restDayKcal.map { "\($0)" }]
                .compactMap { $0 }.joined(separator: " / ") + (overview?.pillars.food.trainDayKcal == nil && overview?.pillars.food.restDayKcal == nil ? "" : " kcal")
        case .ended: "Az előzőből kitöltöm az újat."
        }
    }
    /// What the dropped eyebrow words said, for VoiceOver.
    private var spokenState: String {
        switch state {
        case .halfDone(let step): "Félbehagyva, \(step) / \(RutinStep.count). lépés"
        case .active(let w, let n): "\(w). hét a \(n)-ből; edzésnapon és pihenőnapon kcal"
        case .ended: "Véget ért"
        default: ""
        }
    }
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 14) {
                coin
                VStack(alignment: .leading, spacing: 4) {
                    Text(eyebrow).rzLabel(RZ.copperText, tracking: 1.6)
                    Text(title).font(RZType.title).foregroundStyle(RZ.ink).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if !line.isEmpty {
                        Text(line).font(.footnote).foregroundStyle(RZ.ink2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.vk(.white.opacity(0.05), light: .white.opacity(0.35))))
                    .overlay(Circle().strokeBorder(RZ.copper.opacity(0.35), lineWidth: 1))
            }
            .rzPane(padding: 16, radius: RZ.Radius.hero)
            .contentShape(Rectangle())
        }
        .buttonStyle(RZPress(scale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityValue(spokenState)
        .onAppear { withAnimation(.spring(duration: 1.1).delay(0.3)) { ring = target } }
        .onChange(of: target) { _, t in ring = t }
    }

    /// The progress struck as a coin: the week or step in serif on a copper arc; a plain jewel before there is any.
    @ViewBuilder private var coin: some View {
        switch state {
        case .active(let w, _): RZGaugeMedal(value: ring, text: "\(w)", hue: RZ.copper, size: 68)
        case .halfDone(let s): RZGaugeMedal(value: ring, text: "\(s)", hue: RZ.copper, size: 68)
        case .ended: RZMedal("checkmark", size: 56, style: .cocoa)
        default: RZMedal("sparkles", size: 56, style: .cocoa)
        }
    }
}

#if DEBUG
struct RTMaPreview: View {
    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                RutinMaCard(state: .none) {}
                RutinMaCard(state: .halfDone(step: 5)) {}
                RutinMaCard(state: .planned(start: "2026-12-14")) {}
                RutinMaCard(state: .active(week: 2, weeks: 8)) {}
                RutinMaCard(state: .ended) {}
            }.padding(.horizontal, 16).padding(.vertical, 60)
        }
        .background(VK.ground.ignoresSafeArea()).vkScheme()
    }
}
#endif

// MARK: - Rutin page

struct RutinPage: View {
    let hub: RutinHub
    @Environment(EvadStore.self) private var store: EvadStore?
    /// The Súly snapshot: the latest weigh-in shown beside the trend (mezo-r36n9.337).
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(\.planClient) private var plan
    @Environment(\.dismiss) private var dismiss
    @State private var ring = 0.0
    /// The training block running now (mezo-r36n9.357): the close dialog offers to stop it too; nil = none runs.
    @State private var runningBlock: WireBlock?
    @State private var launch: RutinLaunch?
    @State private var confirmClose = false
    @State private var confirmStopBlock = false
    @State private var closing = false
    @State private var problem: String?
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @State private var szokasokRoom = false

    var body: some View {
        ScrollView {
            if let o = store?.overview {
                content(o)
            } else if store?.loading ?? false {
                VKSkeletonList("Töltöm a Rutinodat", heights: [320, 170, 120, 120]).padding(.horizontal, 16).padding(.top, 110)
            } else {
                VStack(spacing: 16) {
                    Text("Nincs futó Rutinod").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    if let problem { Text(problem).font(.footnote.weight(.medium)).foregroundStyle(VK.worse).multilineTextAlignment(.center) }
                    VKButton("Építsük fel") { launch = hub.startLaunch() }
                    // A block left running without a Rutin (mezo-r36n9.357): Edzés no longer ends blocks, so it is ended here.
                    if let block = runningBlock {
                        Text("Még fut egy edzésblokkod (\(block.title)), ezért az Edzés mutatja a napjait.")
                            .font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center).padding(.top, 8)
                        VKButton(closing ? "Leállítom…" : "Leállítom az edzésblokkot", primary: false) { confirmStopBlock = true }
                            .disabled(closing)
                    }
                }.padding(24).padding(.top, 120)
            }
        }
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: { dismiss() })
        .fullScreenCover(item: $launch) { l in RutinWizardCover(launch: l, hub: hub) }
        .navigationDestination(isPresented: $szokasokRoom) { if let szokasok { SzokasokRoom(store: szokasok).vkPage() } }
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
        }
        .vkScheme()
    }

    /// „Ma mérve 81,6 kg" / „3 napja mérve 81,6 kg" from the Súly snapshot; nil before it loads or with no weigh-in.
    private var latestLine: String? {
        let r = weightReading(suly?.snapshot, today: testDay(Date()))
        guard let kg = r.latestKg, let days = r.lastWeighInDaysAgo else { return nil }
        let when = days <= 0 ? "Ma mérve" : (days == 1 ? "Tegnap mérve" : "\(days) napja mérve")
        return "\(when) \(rtDec(kg)) kg"
    }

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

    @ViewBuilder func content(_ o: EvadOverview) -> some View {
        let w = o.weight, p = o.pillars
        VStack(spacing: VK.gap) {
            VStack(spacing: 10) {
                VKPageHead(o.head.title, line: "\(RutinHub.day(o.season.startDate)) – \(RutinHub.day(o.season.endDate))").padding(.top, 6).padding(.bottom, 8)
                ZStack {
                    Circle().stroke(VK.fg.opacity(0.18), lineWidth: 12)
                    Circle().trim(from: 0, to: ring).stroke(VK.fg, style: StrokeStyle(lineWidth: 12, lineCap: .round)).rotationEffect(.degrees(-90))
                    VStack(spacing: 0) { Text("\(o.head.week).").font(.system(size: 40, weight: .bold, design: .rounded)); Text("hét / \(o.head.weeks)").font(.subheadline) }
                        .foregroundStyle(VK.ink)
                }
                .frame(width: 140, height: 140).accessibilityElement(children: .combine).accessibilityLabel("\(o.head.week). hét a \(o.head.weeks)-ból")
                if let kg = w.trendKg { Text("Trend \(rtDec(kg)) kg").font(.subheadline).foregroundStyle(VK.ink2) }
                Text(Self.pace(o.head.status)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 14).padding(.vertical, 7).background(Capsule().fill(VK.fg.opacity(0.2)))
            }
            .padding(.horizontal, 16).padding(.bottom, 26).frame(maxWidth: .infinity)
            .background { RTLivingHero(tone: .regeneracio) }
            VStack(spacing: VK.gap) {
                if let kg = w.kgPerWeek {
                    RTCard {
                        HStack {
                            Text("Súlyod").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2); Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(w.trendKg.map { "Trend \(rtDec($0)) kg" } ?? "nincs mérés").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                                if let l = latestLine { Text(l).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2) }
                            }
                            .accessibilityElement(children: .combine)
                        }
                        RTCurveChart(weekKg: kg, weeks: o.head.weeks, hue: VK.regen).frame(height: 110)
                    }
                }
                VKSectionTitle("A Rutinod")
                tile("ikon-load", VK.terheles, p.block.title ?? "Edzésblokk",
                     "heti \(p.block.gymDays.count) nap" + (p.block.sport.isEmpty ? "" : " + \(p.block.sport.count) sport"),
                     Double(o.head.week) / Double(max(o.head.weeks, 1)))
                tile("ikon-facts", VKHue.kaja.strong, "Étel",
                     [p.food.trainDayKcal.map { "edzésnapon \($0) kcal" }, p.food.restDayKcal.map { "pihenőnapon \($0)" }, p.food.proteinG.map { "\($0) g fehérje" }]
                        .compactMap { $0 }.joined(separator: " · "), nil)
                tile("ikon-sleep-time", VK.alvas, "Alvás",
                     [p.sleep.needMin.map { "\($0 / 60) ó \(String(format: "%02d", $0 % 60))" }, p.sleep.bedtime.map { "lefekvés \($0)" }]
                        .compactMap { $0 }.joined(separator: " · "),
                     p.sleep.avgMin.flatMap { a in p.sleep.needMin.map { min(1, Double(a) / Double(max($0, 1))) } })
                if SzokasokFeature.enabled, let szokasok { szokasokTile(szokasok) }
                if let problem { Text(problem).font(.footnote.weight(.medium)).foregroundStyle(VK.worse) }
                VKButton("Rutin módosítása") { launch = hub.modifyLaunch(o.season) }
                VKButton(closing ? "Lezárom…" : "Rutin lezárása", primary: false) { confirmClose = true }.disabled(closing)
            }.padding(.horizontal, 16)
        }
        .padding(.bottom, 60)
        .onAppear { withAnimation(.spring(duration: 1.2).delay(0.3)) { ring = Double(o.head.week) / Double(max(o.head.weeks, 1)) } }
    }

    static func pace(_ status: String) -> String {
        switch status {
        case "on_course", "in_band": "Tempóban vagy"
        case "slower": "Lassabban halad a tervezettnél"
        case "faster": "Gyorsabban halad a tervezettnél"
        case "out_of_band": "Kiléptél a sávodból"
        default: "Még kevés a mérés a tempóhoz"
        }
    }

    /// The two chains at a glance (spec §4.9): a small ring and the streak each; a tap opens the Szokások room.
    func szokasokTile(_ store: HabitStore) -> some View {
        let chains = store.chains.filter(\.isActive).prefix(2)
        return Button { szokasokRoom = true } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Szokások").font(.headline).foregroundStyle(VK.ink)
                    Spacer()
                    Image(systemName: "chevron.right").font(.subheadline).foregroundStyle(VK.ink3)
                }
                if chains.allSatisfy({ $0.habits.isEmpty }) {
                    Text("Még nincs láncod. Építs egyet a reggeledre vagy az estédre.").font(.footnote).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { ForEach(Array(chains), id: \.key) { szokasHalf($0) } }
                        VStack(alignment: .leading, spacing: 12) { ForEach(Array(chains), id: \.key) { szokasHalf($0) } }
                    }
                }
            }
            .padding(16).background { VKGlass() }.vkTint(VK.terheles, strength: 0.10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a Szokások szobát")
    }

    private func szokasHalf(_ c: SzChainView) -> some View {
        HStack(spacing: 10) {
            SzRing(total: c.total, done: c.done, hue: c.hue.color, size: 44, line: 5, label: "\(c.done)/\(c.total)")
            VStack(alignment: .leading, spacing: 3) {
                Text(c.title).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                SzStreakView(streak: c.streak, hue: c.hue.color, compact: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    func tile(_ art: String, _ hue: Color, _ t: String, _ l: String, _ f: Double?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VKGlossIcon(symbol: "circle", hue: hue, size: 16, art: art).frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.headline).foregroundStyle(VK.ink)
                    if !l.isEmpty { Text(l).font(.footnote).foregroundStyle(VK.ink2) }
                }
                Spacer()
            }
            if let f { RTFillLine(fraction: f, color: hue, delay: 0.5) }
        }
        .padding(16).background { VKGlass() }.vkTint(hue, strength: 0.12)
        .accessibilityElement(children: .combine)
    }
}
