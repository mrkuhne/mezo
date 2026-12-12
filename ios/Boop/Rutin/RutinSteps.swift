import SwiftUI
import BoopCore
import BoopDesign

// The Rutin wizard's pages and steps (mezo-r36n9.317, spec §5a). Each step's live
// graphic sits full-bleed in the hero, the controls lie on the ground in bare sections, the button is pinned over a fade.

typealias RTPage = RutinStep
extension RutinStep { var step: Int? { number } }
let rtFlow = RutinStep.flow

let rtDays = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
let rtDayNames = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]
func rtTime(_ minutes: Int) -> String { let m = ((minutes % 1440) + 1440) % 1440; return "\(m / 60):\(String(format: "%02d", m % 60))" }
func rtDec(_ v: Double, _ digits: Int = 1) -> String { String(format: "%.\(digits)f", v).replacingOccurrences(of: ".", with: ",") }

// MARK: - The wizard

struct RTWizard: View {
    @State private var draft: RTModel
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    let plan: PlanClient
    var videos: TechniqueVideoModel?
    /// He leaves half-way: the draft is already saved, the caller only dismisses.
    var close: () -> Void
    /// The Rutin is approved and the finale has played.
    var done: () -> Void
    @State private var index: Int
    @State private var how = false
    @State private var leaving = false
    @State private var approved = false
    @State private var built = false
    @State private var problem: String?
    @State private var picked: WireCandidate?
    @State private var working = false
    @State private var builder: BlockBuilderModel
    @State private var intake: NewBlockModel?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: RTModel, plan: PlanClient, videos: TechniqueVideoModel? = nil, startAt: Int? = nil,
         close: @escaping () -> Void = {}, done: @escaping () -> Void = {}) {
        _draft = State(initialValue: model)
        self.plan = plan; self.videos = videos; self.close = close; self.done = done
        _index = State(initialValue: startAt ?? RutinStep.resume(index: model.draft.step, lancaidOn: SzokasokFeature.enabled))
        _builder = State(initialValue: BlockBuilderModel(client: plan, source: model.draft.blockTemplateId.map { .template(id: $0) } ?? .running))
    }

    var page: RTPage { rtFlow[min(index, rtFlow.count - 1)] }

    var body: some View {
        ZStack {
            content.id(index)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                  removal: .move(edge: .leading).combined(with: .opacity)))
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.55, bounce: 0.18), value: index)
        .sheet(isPresented: $how) { RTHowSheet().environment(draft).vkScheme() }
        .onChange(of: index, initial: true) { old, new in
            draft.draft.step = RutinStep.resume(index: new)
            if rtFlow[min(old, rtFlow.count - 1)] == .eletmod, old != new { Task { await draft.saveLifestyle() } }
            if [.mezo, .napok, .izmok].contains(page), !draft.draft.blockFresh {
                // days, minutes or weeks changed since the programme was made: it no longer fits, choose again
                problem = "Változott a heted vagy az edzésidő, ezért a programot újra kell választani."
                index = rtFlow.firstIndex(of: .hangsuly) ?? new
            }
            syncIntake()
        }
        .task { await draft.load() }
        .confirmationDialog("Félbehagyod?", isPresented: $leaving, titleVisibility: .visible) {
            Button("Félbehagyom") { close() }
            Button("Folytatom", role: .cancel) {}
        } message: { Text("Ott folytatod, ahol abbahagytad.") }
        .environment(draft)
        .vkScheme()
    }

    func builderStep(_ mode: BlockBuilderPage.Mode, _ eyebrow: String, _ title: String, _ sub: String) -> some View {
        BlockBuilderPage(model: builder, initialMode: mode,
                         wizard: .init(step: page.step ?? 0, eyebrow: eyebrow, title: title, sub: sub, weeks: Int(draft.weeks), back: back, next: next),
                         onClose: back)
            .environment(videos)
            .task(id: builder.phase == .ready) {
                builder.minutesTarget = [45, 60, 75, 90][draft.minutes]
                let w = Int(draft.weeks)
                if let d = builder.draft, d.weeks != w { builder.draft?.setWeeks(w, lightWeek: w, started: 0) }
            }
    }

    /// The muscle tiers and the programme choices ride the real new-block model, fed with what the wizard already knows.
    func syncIntake() {
        guard page == .hangsuly || page == .program else { return }
        if draft.gymDays.isEmpty { draft.suggestWeek() }
        let days = draft.gymDays.keys.sorted()
        if intake == nil || intake?.days.count != days.count { intake = NewBlockModel(client: plan, seasonGymDays: days) }
        intake?.minutes = [45, 60, 75, 90][draft.minutes]
        intake?.weeks = Int(draft.weeks)
    }

    func next() {
        if page == .jovahagy, draft.draft.needsProgramme {
            // a Rutin talked through with Boop arrives without a programme
            index = rtFlow.firstIndex(of: .hangsuly) ?? index
            problem = "Egy dolog maradt: válaszd ki az edzésprogramodat."
            return
        }
        if page == .jovahagy { approve(); return }
        if page == .program { makeTemplate(); return }
        if page == .arany { draft.commitStyle() }
        problem = nil
        if index < rtFlow.count - 1 { index += 1 }
        if page == .lancaid, !SzokasokFeature.enabled, index < rtFlow.count - 1 { index += 1 }
    }

    /// Step 9 → 10: the picked programme becomes a template (nothing starts) and the builder opens on it.
    func makeTemplate() {
        guard let intake, let picked, !working else { return }
        working = true; problem = nil
        Task {
            defer { working = false }
            guard let id = await intake.createTemplate(picked) else {
                problem = intake.createError.map(evadErrorText) ?? "Nem sikerült elkészíteni a programot. Próbáld újra."
                return
            }
            if draft.draft.blockTemplateId != id { builder = BlockBuilderModel(client: plan, source: .template(id: id)) }
            draft.draft.blockTemplateId = id
            draft.draft.blockName = picked.template.title
            draft.draft.blockKey = draft.draft.blockInputs
            index += 1
        }
    }
    func back() {
        if index > 0 { index -= 1 }
        if page == .lancaid, !SzokasokFeature.enabled, index > 0 { index -= 1 }
    }

    /// „Jóváhagyom": the loader plays while the one server call runs; the finale only after both are done.
    func approve() {
        problem = nil; approved = false; built = false
        index = rtFlow.firstIndex(of: .epitem) ?? index
        let lancaid = SzokasokFeature.enabled
            ? LancaidProposal.plan(choice: draft.draft.lancaid, goal: draft.draft.goal, existing: szokasok?.chains ?? [],
                                 resting: szokasok?.restingMetrics ?? []) : nil
        Task {
            if draft.client == nil { approved = true }          // a review launch: nothing to send
            else {
                do throws(PlanFetchError) {
                    _ = try await draft.approve(); approved = true
                    // the chains follow the Rutin, best effort: a failure leaves „Fejezd be a láncaid" on Ma
                    if let lancaid, let szokasok {
                        Task {
                            if await szokasok.applyLancaid(lancaid) { await SzokasReminders.refresh(szokasok, askPermission: true) }
                        }
                    }
                }
                catch {
                    problem = evadErrorText(error)
                    index = rtFlow.firstIndex(of: .jovahagy) ?? index
                    return
                }
            }
            finishIfReady()
        }
    }
    func finishIfReady() {
        if approved, built, page == .epitem { index = rtFlow.firstIndex(of: .kesz) ?? index }
    }

    @ViewBuilder var content: some View {
        switch page {
        case .intro: RTIntro(next: next, close: close)
        case .ismerlek: RTInterstitial(kind: .ismerlek, next: next)
        case .etelKoz: RTInterstitial(kind: .etel, next: next)
        case .alvasKoz: RTInterstitial(kind: .alvas, next: next)
        case .epitem: RTBuilding(next: { built = true; finishIfReady() })
        case .kesz: RTKesz(done: done)
        case .mezo: builderStep(.blokk, "Mezociklus", "Milyen legyen az edzés?", "Edzésmód és technikák. A hossza a Rutinodé, az izmok és a program a következő lépés.")
        case .napok: builderStep(.napok, "Mezociklus", "A napjaid", "Gyakorlatok, sorozatok, ismétlések — bármit átírhatsz.")
        case .izmok: builderStep(.izmok, "Mezociklus", "Az izmaid", "Így oszlik el a heti munka a választott hangsúlyok szerint.")
        default: RTStepFrame(page: page, next: next, back: back, leave: { leaving = true },
                             problem: [.jovahagy, .program, .hangsuly].contains(page) ? problem : nil) { hero } content: { stepBody }
        }
    }

    @ViewBuilder var hero: some View {
        switch page {
        case .rolad: EmptyView()
        case .cel: RTCelHero()
        case .eletmod: RTEletmodHero()
        case .edzes: RTEdzesHero()
        case .sport: RTSportHero()
        case .het: RTHetHero()
        case .arany: RTAranyHero()
        case .hatas: RTHatasHero()
        case .etkezes: RTEtkezesHero()
        case .alvas: RTAlvasHero()
        case .lancaid: RTLancaidHero()
        default: EmptyView()
        }
    }

    @ViewBuilder var stepBody: some View {
        switch page {
        case .rolad: RTRolad()
        case .cel: RTCel()
        case .eletmod: RTEletmod(openHow: { how = true })
        case .edzes: RTEdzes()
        case .sport: RTSport()
        case .het: RTHet()
        case .arany: RTArany()
        case .hatas: RTHatas()
        case .etkezes: RTEtkezes()
        case .hangsuly: if let intake { RTHangsuly(model: intake) }
        case .program: if let intake { RTProgram(model: intake, picked: $picked) }
        case .celok: RTCelok()
        case .kiegeszitok: RTKiegeszitok()
        case .receptek: RTReceptek()
        case .kamra: RTKamra()
        case .menu: RTMenu()
        case .alvas: RTAlvas()
        case .lancaid: RTLancaid()
        case .jovahagy: RTJovahagy(go: { step in if let i = rtFlow.firstIndex(of: step) { index = i } })
        default: EmptyView()
        }
    }
}

/// One step: a living hero that holds the step's own graphic full-bleed, bare content on the ground, and the button
/// pinned over a fade so the page scrolls away under it.
struct RTStepFrame<H: View, C: View>: View {
    let page: RTPage
    let next: () -> Void
    let back: () -> Void
    var leave: () -> Void = {}
    /// A failure of the last approve, shown above the button of the approve step.
    var problem: String?
    @ViewBuilder let hero: H
    @ViewBuilder let content: C
    @Environment(RTModel.self) private var d

    /// Why he cannot go on from this step yet; nil = free to continue.
    var blocked: String? {
        switch page {
        case .rolad where d.body != nil && !d.profileComplete: "Add meg a nemed, a születési dátumod és a magasságod — ezekből számolok."
        case .het: d.warnings.first { !$0.mild }?.title
        case .jovahagy where d.client != nil && d.net == .offline: "Ehhez internet kell. Amint lesz net, jóváhagyhatod."
        default: nil
        }
    }
    /// What the numbers on this page are: nil when they are the server's.
    var status: String? {
        guard d.client != nil else { return nil }
        switch d.net {
        case .offline: return "Nincs net: a számok most becslések. Amint lesz, pontosítom."
        case .failed: return "Nem értem el a szervert: a számok most becslések."
        case .loading: return "Számolok…"
        default: return nil
        }
    }

    var meta: (String, String, String, VKHeroTone, String) {
        switch page {
        case .rolad: ("Rólad", "Hogy állsz most?", "Az Egészség appból kitöltöm, amit tudok.", .regeneracio, "Tovább")
        case .cel: ("Cél és energia", "Merre tartasz?", "Válassz célt és tempót — a görbe azonnal mutatja.", .terheles, "Tovább")
        case .eletmod: ("Cél és energia", "Milyen egy napod?", "Edzés nélkül, egy átlagos hétköznapon.", .terheles, "Tovább")
        case .edzes: ("Edzés", "Mennyit edzel?", "Boop hipertrófiás, vagyis izomépítő edzést ad.", .terheles, "Tovább")
        case .sport: ("Edzés", "Sportolsz mellette?", "Mit, hányszor és milyen keményen.", .regeneracio, "Tovább")
        case .het: ("Edzés", "Mikor edzel?", "Te mondod meg a napokat — én szólok, ha valami túl sűrű.", .terheles, "Tovább")
        case .hangsuly: ("Mezociklus", "Mire figyeljünk?", "Izmonként mondd meg: hangsúly, építés vagy tartás.", .terheles, "Tovább")
        case .program: ("Mezociklus", "Melyik program legyen?", "Ami belefér a napjaidba és az idődbe. Válassz egyet.", .terheles, "Tovább")
        case .arany: ("Étel", "Milyen arányban eszel?", "Boop ajánl egyet a sportjaid és a célod alapján.", .kaja, "Tovább")
        case .hatas: ("Étel", "Így oszlik el a heted", "Egy döntés: mennyire kövesse az étel a napjaidat.", .kaja, "Tovább")
        case .etkezes: ("Étel", "Hányszor eszel?", "Az ébredésedhez, a lefekvésedhez és az edzéseidhez igazítva.", .kaja, "Tovább")
        case .celok: ("Étel", "Célok és korlátok", "Csak amit az orvosi ajánlások alátámasztanak. Bármit átírhatsz.", .kaja, "Tovább")
        case .kiegeszitok: ("Étel", "Kiegészítők", "Kevés, de mindegyik mögött kutatás áll.", .kaja, "Tovább")
        case .receptek: ("Étel", "Mit szeretsz enni?", "Válogass a receptjeidből, vagy kérj újakat.", .kaja, "Tovább")
        case .kamra: ("Étel", "Főzzünk a kamrádból", "Jelöld be, miből főznél, és írok belőle recepteket.", .kaja, "Tovább")
        case .menu: ("Étel", "Az első heted menüje", "A kiválasztott receptekből beosztottam minden étkezést.", .kaja, "Tovább")
        case .alvas: ("Alvás", "Mennyit aludj?", "A heti terhelésedből számoltam, de te döntesz.", .alvas, "Tovább")
        case .lancaid: ("Szokások", "A láncaid", "Reggel és este pár pici szokás, ami a célodat viszi.", .alvas, "Tovább")
        default: ("Jóváhagyás", "Így néz ki a Rutinod", "Koppints bármelyik sorra, ha változtatnál.", .regeneracio,
                  d.draft.seasonId != nil ? "Jóváhagyom a változást" : d.draft.startToday ? "Jóváhagyom — ma indul" : "Jóváhagyom — hétfőn indul")
        }
    }

    var body: some View {
        let m = meta, step = page.step ?? 0
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 0) {
                    HStack {
                        VKCloseButton(symbol: "chevron.left", label: "Vissza", action: back)
                        Spacer()
                        Text("Rutin · \(step) / \(RutinStep.count)").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
                        Spacer()
                        VKCloseButton(label: "Félbehagyom", action: leave)
                    }
                    .padding(.horizontal, 16).padding(.top, 8)
                    RTProgress(step: step).padding(.horizontal, 24).padding(.top, 10)
                    VStack(spacing: 8) {
                        Text(m.0).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).rtIn(0)
                        Text(m.1).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center).rtIn(1)
                        Text(m.2).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center).rtIn(2)
                    }
                    .padding(.horizontal, 24).padding(.top, 22)
                    hero.padding(.top, 18).rtIn(3)
                }
                .padding(.bottom, 26)
                .frame(maxWidth: .infinity)
                .background { RTLivingHero(tone: m.3) }
                VStack(spacing: 26) { content }.padding(.horizontal, 20)
                Color.clear.frame(height: 20)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if let line = problem ?? blocked ?? status {
                    HStack(spacing: 8) {
                        Text(line).font(.footnote.weight(.medium)).foregroundStyle(problem != nil || blocked != nil ? VK.worse : VK.ink2)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        if blocked == nil, d.net == .failed || d.net == .offline {
                            Button("Újra") { Task { await d.refresh() } }.font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                VKButton(m.4, action: next).disabled(blocked != nil).opacity(blocked != nil ? 0.5 : 1)
            }
            .padding(.horizontal, 16).padding(.top, 34).padding(.bottom, 8)
            .background { LinearGradient(colors: [VK.ground.opacity(0), VK.ground, VK.ground], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
        }
    }
}

// MARK: - Bare building blocks (no card)

/// A titled section lying on the ground.
struct RTSection<C: View>: View {
    let title: String
    var trailing: String?
    @ViewBuilder var content: C
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                Spacer()
                if let trailing { Text(trailing).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).contentTransition(.numericText()) }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One glass surface holding several rows, hairlines between them — instead of a card per row.
struct RTGroup<C: View>: View {
    @ViewBuilder var content: C
    var body: some View {
        VStack(spacing: 0) { content }.background { VKGlass(radius: 24) }
    }
}

struct RTLine: View { var body: some View { Rectangle().fill(VK.hairline).frame(height: 1).padding(.leading, 16) } }

/// A choice row inside an `RTGroup`: the picked one glows in its hue.
struct RTChoice: View {
    let title: String, line: String, art: String, hue: Color, on: Bool
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 12) {
                VKGlossIcon(symbol: "circle", hue: hue, size: 16, art: art).frame(width: 38, height: 38)
                    .scaleEffect(on ? 1.12 : 1).rotationEffect(.degrees(on ? -6 : 0))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(VK.ink)
                    Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                }
                Spacer()
                ZStack {
                    Circle().strokeBorder(on ? hue : VK.ink3, lineWidth: 2)
                    Circle().fill(hue).padding(5).scaleEffect(on ? 1 : 0.01)
                }.frame(width: 22, height: 22)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background { RoundedRectangle(cornerRadius: 24).fill(hue.opacity(on ? 0.18 : 0)) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.4, bounce: 0.4), value: on)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A bare note: icon, bold line, quiet line. No surface.
struct RTInfo: View {
    let title: String, line: String
    var art = "ikon-question"
    var hue: Color = VK.alvas
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VKGlossIcon(symbol: "circle", hue: hue, size: 14, art: art).frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Minus · value · plus on one line.
struct RTStep: View {
    let value: String
    var width: CGFloat = 86
    let down: () -> Void, up: () -> Void
    var body: some View {
        HStack(spacing: 6) {
            knob("−", "Kevesebb", down)
            Text(value).font(.headline.monospacedDigit()).foregroundStyle(VK.ink).frame(width: width).contentTransition(.numericText())
            knob("+", "Több", up)
        }
        .sensoryFeedback(.selection, trigger: value)
    }
    func knob(_ t: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Text(t).font(.title3.weight(.semibold)).foregroundStyle(VK.ink).frame(width: 40, height: 40).background(Circle().fill(VK.track))
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}

struct RTWarn: View {
    let warn: WeekWarning
    @State private var pulse = false
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle().fill(warn.mild ? VK.terheles2 : VK.worse).frame(width: 10, height: 10).padding(.top, 5).scaleEffect(pulse ? 1.3 : 0.9)
            VStack(alignment: .leading, spacing: 2) {
                Text(warn.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(warn.line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .onAppear { withAnimation(.easeInOut(duration: 0.7).repeatForever()) { pulse = true } }
    }
}

// MARK: - 1 Rólad

struct RTRolad: View {
    @Environment(RTModel.self) private var d
    @State private var synced = 0
    @State private var editor: TDEditor?

    /// (label, value or nil when missing, the editor that changes it — nil = read from the Súly page's trend).
    var rows: [(String, String?, TDEditor?)] {
        let p = d.profile
        let birth = p?.birthDate.map { $0.replacingOccurrences(of: "-", with: ". ") + "." }
        return [("Nem", p?.sex.map { $0 == "F" ? "Nő" : "Férfi" }, .sex),
                ("Születési dátum", birth, .birth),
                ("Magasság", p?.heightCm.map { "\(rtNum($0)) cm" }, .height),
                ("Súly (trend)", d.weightKg.map { "\(rtDec($0)) kg" }, nil),
                ("Testzsír", p?.bodyFatPct.map { "\(rtNum($0)) %" } ?? "nincs megadva", .bodyFat)]
    }
    var filled: Int { rows.filter { $0.1 != nil }.count }

    var body: some View {
        let rows = rows
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(VK.track, lineWidth: 6)
                Circle().trim(from: 0, to: Double(min(synced, filled)) / Double(rows.count)).stroke(VK.regen, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                if synced == rows.count, filled == rows.count { RTTick(size: 26).transition(.scale) }
                else { VKGlossIcon(symbol: "circle", hue: VK.worse, size: 14, art: "ikon-heart-rate").frame(width: 28, height: 28) }
            }.frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(synced < rows.count ? "Olvasom az adataidat…" : d.profileComplete ? "Ezt tudom rólad" : "Pár adat még hiányzik")
                    .font(.headline).foregroundStyle(VK.ink).contentTransition(.opacity)
                Text("\(min(synced, filled)) / \(rows.count) adat · bármelyiket átírhatod").font(.footnote).foregroundStyle(VK.ink2).contentTransition(.numericText())
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                Button { editor = r.2 } label: {
                    HStack {
                        Text(r.0).font(.body).foregroundStyle(VK.ink2)
                        Spacer()
                        if i < synced {
                            Text(r.1 ?? "Add meg").font(.title3.weight(.semibold)).foregroundStyle(r.1 == nil ? VK.worse : VK.ink)
                                .transition(.asymmetric(insertion: .push(from: .trailing).combined(with: .opacity), removal: .opacity))
                        } else {
                            RoundedRectangle(cornerRadius: 5).fill(VK.track).frame(width: 80, height: 16)
                        }
                        if r.2 != nil { Image(systemName: "chevron.right").font(.caption).foregroundStyle(VK.ink3) }
                    }
                    .padding(.vertical, 16).contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(r.2 == nil)
                .accessibilityLabel("\(r.0): \(r.1 ?? "nincs megadva")")
                if i < rows.count - 1 { Rectangle().fill(VK.hairline).frame(height: 1) }
            }
        }
        if d.weightKg == nil {
            RTInfo(title: "Nincs még súlyod", line: "Mérj egyet a Súly oldalon; addig egy átlagos értékkel számolok, és az első mérés után pontosítok.")
        }
        RTInfo(title: "Miért kell?", line: "Ebből számolom, mennyit éget a tested nyugalomban. A testzsírral pontosabb, de nélküle is megy.")
        Color.clear.frame(height: 1).task {
            try? await Task.sleep(for: .milliseconds(500))
            for i in 1...rows.count { try? await Task.sleep(for: .milliseconds(200)); withAnimation(.spring(duration: 0.45)) { synced = i } }
        }
        .sheet(item: $editor) { e in
            if let store = d.body {
                TDEditSheet(editor: e, store: store, healthFat: nil, onSaved: { _ in Task { await d.refresh() } }).vkSheetStyle([.large])
            }
        }
    }
}

// MARK: - 2 Cél

let rtGoals: [(String, String, String, Color)] = [("Fogyás", "Zsírvesztés, az izom megtartásával", "ikon-trend", VK.terheles),
                                                 ("Tartás", "Súly marad, kevesebb zsír, több izom", "ikon-weight", VK.alvas),
                                                 ("Lean bulk", "Lassú, tiszta izomépítés", "ikon-load", VK.regen),
                                                 ("Izomépítés", "Gyorsabb tömegnövelés", "ikon-target", VK.terheles2)]

struct RTCelHero: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("ma").font(.caption).foregroundStyle(VK.ink2)
                    Text(d.weightKg.map { rtDec($0) + " kg" } ?? "nincs mérés").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(Int(d.weeks)) hét múlva").font(.caption).foregroundStyle(VK.ink2).contentTransition(.numericText())
                    RTCount(value: d.weight + d.weekKg * d.weeks, format: { rtDec($0) + " kg" }, font: .system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(VK.ink)
                }
            }.padding(.horizontal, 24)
            RTCurveChart(weekKg: d.weekKg, weeks: Int(d.weeks), hue: .white).frame(height: 130)
        }
    }
}

struct RTCel: View {
    @Environment(RTModel.self) private var draft
    var body: some View {
        @Bindable var d = draft
        RTGroup {
            ForEach(0..<4, id: \.self) { i in
                RTChoice(title: rtGoals[i].0, line: rtGoals[i].1, art: rtGoals[i].2, hue: rtGoals[i].3, on: d.goal == i) {
                    withAnimation(.spring(duration: 0.5)) { d.goal = i }
                }
                if i < 3 { RTLine() }
            }
        }
        if d.goal != 1 {
            RTSection(title: "Tempó", trailing: "heti \(String(format: "%+.2f", d.weekKg).replacingOccurrences(of: ".", with: ",")) kg") {
                RTPills(items: d.paceSet.map { String(format: "%.2g %%", $0).replacingOccurrences(of: ".", with: ",") }, on: $d.pace, hue: rtGoals[d.goal].3)
                Text("A testsúlyod százalékában, hetente. A középső a legtöbbeknek tartható.").font(.footnote).foregroundStyle(VK.ink2)
            }.transition(.opacity)
        }
        RTSection(title: "Időtartam", trailing: "\(Int(d.weeks)) hét") {
            Slider(value: $d.weeks.animation(.spring), in: 4...8, step: 1).tint(VK.regen)
            Text("Indul: \(RTJovahagy.date(d.draft.startDate(today: d.clock(), calendar: .current))). A blokkod is \(Int(d.weeks)) hetes lesz.").font(.footnote).foregroundStyle(VK.ink2)
        }
    }
}

// MARK: - 3 Életmód

struct RTEletmodHero: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                RTCount(value: d.base, font: .system(size: 72, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                Text("kcal").font(.title3).foregroundStyle(VK.ink2)
            }
            Text("a kereted egy pihenőnapon").font(.subheadline).foregroundStyle(VK.ink2)
            RTGrowBar(parts: [("Alap", d.bmr, VK.alvas2), ("Mozgás", d.move, VK.regen2), ("Cél", max(d.balance, 0), VK.terheles2)]).padding(.horizontal, 24)
        }
    }
}

struct RTEletmod: View {
    @Environment(RTModel.self) private var draft
    let openHow: () -> Void
    var body: some View {
        @Bindable var d = draft
        RTSection(title: "A munkád", trailing: "×\(rtDec(d.neat, 2))") {
            RTPills(items: ["Ülő", "Vegyes", "Fizikai"], on: $d.activity, hue: VK.terheles)
            Text(["Irodai munka, a nap nagy részében ülsz.", "Ülsz is, állsz is, jársz is napközben.", "Egész nap talpon vagy, fizikai munkát végzel."][d.activity])
                .font(.footnote).foregroundStyle(VK.ink2).contentTransition(.opacity)
        }
        RTSection(title: "Lépés naponta", trailing: "30 napos átlagod: 8 740") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(rtNum(d.steps)).font(.system(size: 54, weight: .bold, design: .rounded)).monospacedDigit()
                    .contentTransition(.numericText(value: d.steps)).foregroundStyle(VK.ink)
                Text("lépés").foregroundStyle(VK.ink2)
                Spacer()
                RTWalker()
            }
            Slider(value: $d.steps.animation(.snappy), in: 2000...20000, step: 500).tint(VK.regen)
        }
        RTSection(title: "Ebből lesz") {
            HStack(spacing: 8) {
                VKMacroTile(macro: .protein, value: rtNum(d.protein))
                VKMacroTile(macro: .carbs, value: rtNum((d.base * 0.73 - d.protein * 4) / 4))
                VKMacroTile(macro: .fat, value: rtNum(d.base * 0.27 / 9))
            }
            Text("Kiinduló becslés: hetente pontosítom a naplózásodból és a súlyodból.").font(.footnote).foregroundStyle(VK.ink2)
        }
        Button(action: openHow) {
            HStack(spacing: 12) {
                RTOrb(size: 22, sparks: true).frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hogyan számoltam?").font(.headline).foregroundStyle(VK.ink)
                    Text("Lépésről lépésre megmutatom").font(.footnote).foregroundStyle(VK.ink2)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.subheadline).foregroundStyle(VK.ink3)
            }
            .padding(16).background { VKGlass(radius: 24) }
        }.buttonStyle(.plain)
    }
}

/// „Hogyan számoltam?" — the number built up in front of him, as a waterfall.
struct RTHowSheet: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dismiss) private var dismiss
    @State private var shown = 0
    var fat: Double? { d.profile?.bodyFatPct }
    var restLine: String {
        if let w = d.weightKg, let f = fat { return "Ennyit éget a \(rtDec(w * (1 - f / 100))) kg sovány tömeged, ha egész nap fekszel." }
        return "Ennyit éget a tested, ha egész nap fekszel: a súlyodból, a magasságodból és a korodból számolva."
    }
    var chips: [String] {
        var c: [String] = []
        if let w = d.weightKg { c.append("\(rtDec(w)) kg") }
        if let f = fat { c.append("\(rtNum(f)) % testzsír") }
        if !d.whoLine.isEmpty { c.append(d.whoLine) }
        c.append("\(rtNum(d.steps)) lépés")
        return c
    }
    var formulaLine: String {
        fat != nil
            ? "Az alapégetést a Katch–McArdle-képlettel számolom, mert ismerem a testzsírodat; ez pontosabb, mint a csak súlyból számoló képletek."
            : "Az alapégetést a Mifflin–St Jeor-képlettel számolom a súlyodból, a magasságodból és a korodból. Ha megadod a testzsírodat, pontosabb lesz."
    }
    var body: some View {
        let top = max(d.base + max(d.gymKcal, d.sportKcal), 1)
        let rows: [(String, String, Double, Double, Color, String)] = [
            ("A tested nyugalomban", restLine, 0, d.bmr, VK.alvas2, "ikon-body-fat"),
            ("A napod", "\(["Ülő", "Vegyes", "Fizikai"][d.activity]) munka és napi \(rtNum(d.steps)) lépés.", d.bmr, d.move, VK.regen2, "ikon-steps"),
            ("A célod", d.goal == 1 ? "Tartás: nincs többlet és nincs hiány." : "\(rtGoals[d.goal].0): heti \(String(format: "%+.2f", d.weekKg).replacingOccurrences(of: ".", with: ",")) kg.", d.bmr + d.move, d.balance, VK.terheles2, "ikon-target"),
        ]
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(spacing: 6) {
                    Text("Hogyan számoltam?").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        RTCount(value: shown >= 3 ? d.base : rows[max(0, min(shown, 3) - 1)].2 + (shown == 0 ? 0 : rows[max(0, min(shown, 3) - 1)].3),
                                font: .system(size: 64, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                        Text("kcal").font(.title3).foregroundStyle(VK.ink2)
                    }
                    Text(shown >= 3 ? "a pihenőnapi kereted" : "épül…").font(.subheadline).foregroundStyle(VK.ink2).contentTransition(.opacity)
                }
                .frame(maxWidth: .infinity).padding(.top, 34).padding(.bottom, 26)
                .background { RTLivingHero(tone: .terheles) }

                VStack(alignment: .leading, spacing: 22) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                        fall(i == 0 ? "" : (r.3 < 0 ? "−" : "+"), r.0, r.1, start: r.2, amount: r.3, top: top, color: r.4, art: r.5, on: shown > i)
                    }
                    HStack {
                        Text("=").font(.title.weight(.bold)).foregroundStyle(VK.ink2).frame(width: 30)
                        Text("Pihenőnapi keret").font(.headline).foregroundStyle(VK.ink)
                        Spacer()
                        Text("\(rtNum(d.base)) kcal").font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(VK.ink)
                    }
                    .padding(.vertical, 14).padding(.horizontal, 16).background { VKGlass(radius: 20) }
                    .opacity(shown >= 3 ? 1 : 0).scaleEffect(shown >= 3 ? 1 : 0.94)
                    fall("+", "Edzésnapon", "Egy \([45, 60, 75, 90][d.minutes]) perces edzés, szénhidrátként visszaadva.", start: d.base, amount: d.gymKcal, top: top, color: VK.terheles, art: "ikon-load", on: shown > 3)
                    fall("+", "Sportnapon", "A sportod, a nehézsége szerint.", start: d.base, amount: d.sportKcal, top: top, color: VK.regen, art: "ikon-ball", on: shown > 4)
                }
                .padding(.horizontal, 20)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Miből dolgoztam").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    HStack(spacing: 8) {
                        ForEach(chips, id: \.self) { t in
                            Text(t).font(.caption.weight(.semibold)).foregroundStyle(VK.ink).padding(.horizontal, 10).padding(.vertical, 7).background(Capsule().fill(VK.track))
                        }
                    }
                    Text(formulaLine + " A fehérjéd \(d.goal == 0 ? "2,2" : "2,0") g testsúlykilónként: \(rtNum(d.protein)) g.")
                        .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    RTInfo(title: "Mennyire pontos?", line: "Kiinduló becslés, ±150 kcal. Két hét naplózás után a valódi súlyváltozásodból számolom újra.", art: "ikon-trend", hue: VK.terheles)
                }
                .padding(.horizontal, 20).opacity(shown > 4 ? 1 : 0)
                VKButton("Értem") { dismiss() }.padding(.horizontal, 16).padding(.bottom, 20)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkSheetStyle([.large])
        .task { for i in 1...5 { try? await Task.sleep(for: .milliseconds(i == 1 ? 500 : 650)); withAnimation(.spring(duration: 0.7, bounce: 0.25)) { shown = i } } }
    }

    func fall(_ sign: String, _ title: String, _ line: String, start: Double, amount: Double, top: Double, color: Color, art: String, on: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                VKGlossIcon(symbol: "circle", hue: color, size: 14, art: art).frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(VK.ink)
                    Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Text("\(sign)\(rtNum(abs(amount)))").font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(color)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(VK.ink3.opacity(0.5)).frame(width: g.size.width * min(start, start + amount) / top)
                    Capsule().fill(LinearGradient(colors: [color.opacity(0.7), color], startPoint: .leading, endPoint: .trailing))
                        .frame(width: on ? max(6, g.size.width * abs(amount) / top) : 0)
                        .offset(x: g.size.width * min(start, start + amount) / top)
                        .shadow(color: color.opacity(0.6), radius: 6)
                }
            }.frame(height: 12)
        }
        .opacity(on ? 1 : 0.25)
    }
}

// MARK: - 4 Edzés

struct RTEdzesHero: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(d.gym)").font(.system(size: 84, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText(value: Double(d.gym)))
                Text("× hetente").font(.title3).foregroundStyle(VK.ink2)
            }
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(2...6, id: \.self) { n in
                    Button { withAnimation(.spring(duration: 0.4, bounce: 0.4)) { d.gym = n } } label: {
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 10).fill(n <= d.gym ? Color.white : Color.white.opacity(0.18))
                                .frame(width: 46, height: CGFloat(16 + n * 9))
                            Text("\(n)").font(.subheadline.weight(.bold)).foregroundStyle(n == d.gym ? VK.ink : VK.ink2)
                        }
                    }.buttonStyle(.plain).accessibilityLabel("Heti \(n) edzés")
                }
            }
            .sensoryFeedback(.increase, trigger: d.gym)
        }
    }
}

struct RTEdzes: View {
    @Environment(RTModel.self) private var draft
    var body: some View {
        @Bindable var d = draft
        RTSection(title: "Egy edzés hossza", trailing: "heti \(d.gym * [45, 60, 75, 90][d.minutes]) perc") {
            RTPills(items: ["45 perc", "60 perc", "75 perc", "90 perc"], on: $d.minutes, hue: VK.terheles)
        }
        RTInfo(title: "Az edzésmódot a mezociklusnál választod", line: "Két lépéssel később, a napok kijelölése után.", art: "ikon-load", hue: VK.terheles)
    }
}

// MARK: - 5 Sport

struct RTSportHero: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(d.sportOn ? "+\(rtNum(d.sportKcal))" : "0").font(.system(size: 64, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText())
                Text("kcal / alkalom").font(.title3).foregroundStyle(VK.ink2)
            }
            RTIntensity(level: d.sportOn ? d.sportLevel : -1).frame(height: 34).padding(.horizontal, 24)
        }
    }
}

struct RTSport: View {
    @Environment(RTModel.self) private var draft
    @State private var second = false
    var body: some View {
        @Bindable var d = draft
        HStack(spacing: 12) {
            VKGlossIcon(symbol: "circle", hue: VK.regen, size: 18, art: "ikon-ball").frame(width: 44, height: 44)
                .rotationEffect(.degrees(Double(d.sportSessions) * 90)).animation(.spring(duration: 0.6, bounce: 0.5), value: d.sportSessions)
            VStack(alignment: .leading, spacing: 2) {
                Text("Röplabda").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                Text(d.sportOn ? "heti \(d.sportSessions) alkalom" : "most nem").font(.footnote).foregroundStyle(VK.ink2).contentTransition(.numericText())
            }
            Spacer()
            RTSwitch(label: "Röplabda", on: d.sportOn) { withAnimation(.spring) { d.sportOn.toggle() } }
        }
        if d.sportOn {
            RTSection(title: "Hányszor egy héten?") {
                RTStep(value: "\(d.sportSessions)×", down: { d.sportSessions = max(1, d.sportSessions - 1) }, up: { d.sportSessions = min(5, d.sportSessions + 1) })
            }
            RTSection(title: "Mennyi ideig?") {
                RTPills(items: ["1 óra", "1,5 óra", "2 óra"], on: $d.sportLength, hue: VK.regen)
            }
            RTSection(title: "Milyen kemény szokott lenni?") {
                RTPills(items: ["Könnyű", "Közepes", "Kemény", "Változó"], on: $d.sportLevel, hue: VK.regen)
                Text(["Laza játék, alig izzadsz meg.", "Rendes edzés, de bírod szusszal.", "Meccs vagy kemény edzés — utána elfáradsz.", "Hol edzés, hol meccs: az átlagával számolok."][d.sportLevel])
                    .font(.footnote).foregroundStyle(VK.ink2).contentTransition(.opacity)
            }
        }
        Button { withAnimation(.spring) { second.toggle() } } label: {
            Text(second ? "Futás hozzáadva — ugyanígy állíthatod" : "+ Másik sport").font(.headline).foregroundStyle(VK.regen2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(.plain)
        RTInfo(title: "A napokat a következő oldalon te adod meg", line: "Ott jelölöd ki, melyik nap edzel és melyik nap sportolsz.", art: "ikon-steps", hue: VK.regen)
    }
}

// MARK: - 6 A heted — he sets the days

struct RTHetHero: View {
    @Environment(RTModel.self) private var d
    let slots = [7.0, 17.5, 19.5]
    var body: some View {
        HStack(alignment: .top, spacing: 5) {
            VStack(alignment: .trailing, spacing: 0) {
                Text(" ").font(.caption).frame(height: 20)
                ForEach([6, 10, 14, 18, 22], id: \.self) { h in Text("\(h)").font(.caption2).foregroundStyle(VK.ink2).frame(height: 36, alignment: .top) }
            }.frame(width: 18)
            ForEach(0..<7, id: \.self) { day in
                VStack(spacing: 4) {
                    Text(rtDays[day]).font(.caption.weight(.semibold)).foregroundStyle(VK.ink)
                    ZStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.10)).frame(height: 180)
                        if let s = d.gymDays[day] {
                            block("Edzés", VK.terheles, from: slots[s], hours: [0.75, 1, 1.25, 1.5][d.minutes])
                        }
                        if d.sportDays.contains(day) {
                            block("Röpi", VK.regen, from: Double(d.sportStart), hours: [1, 1.5, 2][d.sportLength])
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .animation(.spring(duration: 0.5, bounce: 0.4), value: d.gymDays)
        .animation(.spring(duration: 0.5, bounce: 0.4), value: d.sportDays)
        .animation(.spring(duration: 0.5), value: d.sportStart)
    }
    func block(_ t: String, _ c: Color, from: Double, hours: Double) -> some View {
        RoundedRectangle(cornerRadius: 7).fill(c).frame(height: max(16, hours * 10))
            .overlay(Text(t).font(.system(size: 9, weight: .bold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6))
            .shadow(color: c.opacity(0.7), radius: 6)
            .offset(y: (from - 6) * 10)
            .transition(.scale(scale: 0.3).combined(with: .opacity))
    }
}

struct RTHet: View {
    @Environment(RTModel.self) private var draft
    var body: some View {
        @Bindable var d = draft
        RTSection(title: "Edzőterem", trailing: "\(d.gymDays.count) / \(d.gym) nap") {
            dayRow(VK.terheles, isOn: { d.gymDays[$0] != nil }) { day in
                if d.gymDays[day] != nil { d.gymDays[day] = nil } else { d.gymDays[day] = 1 }
            }
            if !d.gymDays.isEmpty {
                VStack(spacing: 10) {
                    ForEach(d.gymDays.keys.sorted(), id: \.self) { day in
                        HStack {
                            Text(rtDayNames[day]).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                            Spacer()
                            RTPills(items: ["Reggel", "Délután", "Este"], on: Binding(get: { d.gymDays[day] ?? 1 }, set: { d.gymDays[day] = $0 }), hue: VK.terheles)
                        }
                        .transition(.asymmetric(insertion: .push(from: .top).combined(with: .opacity), removal: .opacity))
                    }
                }
            }
        }
        if d.sportOn {
            RTSection(title: "Röplabda", trailing: "\(d.sportDays.count) / \(d.sportSessions) nap") {
                dayRow(VK.regen, isOn: { d.sportDays.contains($0) }) { day in
                    if d.sportDays.contains(day) { d.sportDays.remove(day) } else { d.sportDays.insert(day) }
                }
                HStack {
                    Text("Kezdés").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Spacer()
                    RTStep(value: "\(d.sportStart):00", down: { d.sportStart = max(6, d.sportStart - 1) }, up: { d.sportStart = min(21, d.sportStart + 1) })
                }
            }
        }
        Button { withAnimation(.spring(duration: 0.6, bounce: 0.3)) { d.suggestWeek() } } label: {
            HStack(spacing: 10) {
                RTOrb(size: 16, sparks: false).frame(width: 28, height: 28)
                Text("Nem tudom még — Boop, javasolj").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Spacer()
            }
        }.buttonStyle(.plain)
        if !d.warnings.isEmpty {
            RTSection(title: "Amit észrevettem") {
                ForEach(d.warnings) { w in RTWarn(warn: w).transition(.opacity.combined(with: .move(edge: .top))) }
            }
            .animation(.spring(duration: 0.4), value: d.warnings.map(\.id))
        } else {
            RTInfo(title: "Rendben a hét", line: "Minden edzés között van elég pihenő.", art: "ikon-react-good", hue: VK.better)
        }
    }
    func dayRow(_ hue: Color, isOn: @escaping (Int) -> Bool, tap: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { day in
                let on = isOn(day)
                Button { withAnimation(.spring(duration: 0.4, bounce: 0.45)) { tap(day) } } label: {
                    Text(rtDays[day]).font(.subheadline.weight(.bold)).foregroundStyle(on ? VK.onHue : VK.ink)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background { Circle().fill(on ? hue : VK.track).shadow(color: hue.opacity(on ? 0.6 : 0), radius: 8) }
                        .scaleEffect(on ? 1.06 : 1)
                }
                .buttonStyle(.plain).accessibilityLabel(rtDayNames[day]).accessibilityAddTraits(on ? .isSelected : [])
                .sensoryFeedback(.selection, trigger: on)
            }
        }
    }
}

// MARK: - 7 Blokk — the real builder

// MARK: - 8 Hatás — calories by his days

// MARK: - 9 Étkezések

struct RTMeal: Identifiable { let time: String, name: String, line: String, art: String, training: Bool; var id: String { name } }

extension RTModel {
    /// The day's meals from the chosen times: named by the clock, marked when they sit around the training.
    var mealPlan: [RTMeal] {
        let per = Int((protein / Double(max(meals, 1))).rounded())
        var seen: [String: Int] = [:]
        return mealTimes.sorted().map { t in
            let pre = session.contains { (start, _) in (start - 180...start - 60).contains(t) }
            let post = session.contains { (_, end) in (end...end + 120).contains(t) }
            var name = t < 570 ? "Reggeli" : t < 690 ? "Tízórai" : t < 870 ? "Ebéd" : t < 1050 ? "Uzsonna" : t < 1260 ? "Vacsora" : "Késő esti"
            if pre { name = "Edzés előtti" }
            seen[name, default: 0] += 1
            if let n = seen[name], n > 1 { name += " \(n)" }
            let art = pre || post ? "ikon-load" : t < 690 ? "ikon-morning" : t < 1050 ? "ikon-facts" : t < 1260 ? "ikon-evening" : "ikon-sleep"
            return RTMeal(time: rtTime(t), name: name, line: pre ? "edzés előtt" : post ? "edzés után" : "\(per) g fehérje",
                          art: art, training: pre || post)
        }
    }
    var mealVerdict: (String, Color, String) {
        let v = verdict
        return (v.label, v.level == .optimal ? VK.better : v.level == .acceptable ? VK.terheles2 : VK.worse, v.reason)
    }
}

struct RTEtkezesHero: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(d.meals)").font(.system(size: 84, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText(value: Double(d.meals)))
                VStack(alignment: .leading, spacing: 4) {
                    Text("étkezés").font(.title3).foregroundStyle(VK.ink2)
                    Text(d.mealVerdict.0).font(.subheadline.weight(.bold)).foregroundStyle(VK.onHue)
                        .padding(.horizontal, 12).padding(.vertical, 5).background(Capsule().fill(d.mealVerdict.1))
                        .id(d.mealVerdict.0).transition(.scale.combined(with: .opacity))
                }
            }
            GeometryReader { g in
                let w = g.size.width
                ZStack {
                    Capsule().fill(Color.white.opacity(0.25)).frame(height: 8).position(x: w / 2, y: 14)
                    ForEach(d.mealPlan) { m in
                        let p = m.time.split(separator: ":").compactMap { Double($0) }
                        Circle().fill(m.training ? VK.terheles : Color.white).frame(width: 22)
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                            .shadow(color: .white.opacity(0.5), radius: 6)
                            .position(x: w * ((p[0] + p[1] / 60) - 6) / 18, y: 14)
                            .transition(.scale)
                    }
                    Text("6:00").font(.caption2).foregroundStyle(VK.ink2).position(x: 14, y: 40)
                    Text("24:00").font(.caption2).foregroundStyle(VK.ink2).position(x: w - 16, y: 40)
                }
            }
            .frame(height: 50).padding(.horizontal, 24)
        }
    }
}

struct RTEtkezes: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        HStack {
            Text("Hány étkezés?").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
            Spacer()
            RTStep(value: "\(d.meals)", width: 44, down: { d.meals = max(3, d.meals - 1) }, up: { d.meals = min(6, d.meals + 1) })
        }
        RTInfo(title: d.meals == 4 ? "Miért optimális?" : "Miért ez az értékelés?", line: d.mealVerdict.2)
        if d.meals != 4 {
            Button { withAnimation(.spring(duration: 0.5, bounce: 0.3)) { d.meals = 4 } } label: {
                Text("A legjobbat kérem: 4 étkezés").font(.subheadline.weight(.semibold)).foregroundStyle(VK.onHue)
                    .frame(maxWidth: .infinity).padding(.vertical, 12).background(Capsule().fill(VK.better))
            }.buttonStyle(.plain).transition(.scale.combined(with: .opacity))
        }
        RTSection(title: "Egy edzésnapod", trailing: "koppints, ha átírnád") {
            VStack(spacing: 0) {
                ForEach(d.mealPlan) { m in
                    HStack(spacing: 14) {
                        Text(m.time).font(.title3.monospacedDigit().weight(.semibold)).foregroundStyle(VK.ink).frame(width: 64, alignment: .leading)
                        VKGlossIcon(symbol: "circle", hue: m.training ? VK.terheles : VKHue.kaja.strong, size: 14, art: m.art).frame(width: 30, height: 30)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(m.name).font(.headline).foregroundStyle(VK.ink)
                            Text(m.line).font(.footnote).foregroundStyle(VK.ink2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(VK.ink3)
                    }
                    .padding(.vertical, 12)
                    .transition(.asymmetric(insertion: .push(from: .trailing).combined(with: .opacity), removal: .opacity))
                    Rectangle().fill(VK.hairline).frame(height: 1)
                }
            }
        }
        .animation(.spring(duration: 0.45), value: d.meals)
    }
}

// MARK: - 10 Dinamikus étrend

// MARK: - 11 Célok és korlátok

/// Chips that wrap onto as many lines as they need.
struct RTFlow<V: View>: View {
    let items: [String]
    @ViewBuilder let chip: (Int) -> V
    var body: some View {
        RTWrap(spacing: 8) { ForEach(items.indices, id: \.self) { chip($0) } }
    }
}

struct RTWrap: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x + z.width > w, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += z.width + spacing; row = max(row, z.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x + z.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(z))
            x += z.width + spacing; row = max(row, z.height)
        }
    }
}

// MARK: - 12 Kiegészítők

// MARK: - 13 Receptek

/// The tint and art a recipe card wears, by the meal it is for.
@MainActor func rtRecipeLook(_ r: Recipe) -> (Color, String) {
    switch RTModel.mealKind(r) {
    case 1: (VK.carbs, "ikon-morning")
    case 2: (VK.terheles2, "ikon-facts")
    case 3: (VK.protein, "ikon-evening")
    case 4: (VK.alvas, "ikon-react-good")
    default: (VK.regen, "ikon-facts")
    }
}

struct RTRecipeCard: View {
    let r: Recipe, on: Bool
    let tap: () -> Void
    var body: some View {
        let look = rtRecipeLook(r), m = r.perServing
        Button(action: tap) {
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 20)
                    .fill(LinearGradient(colors: [look.0.opacity(0.85), look.0.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(height: 112)
                    .overlay { VKGlossIcon(symbol: "circle", hue: .white, size: 26, art: look.1).frame(width: 60, height: 60) }
                    .overlay(alignment: .topTrailing) { RTTick(color: on ? VK.regen : .white, size: 26, filled: on).padding(10).scaleEffect(on ? 1.15 : 1) }
                    .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(VK.regen, lineWidth: on ? 3 : 0) }
                Text(r.name).font(.headline).foregroundStyle(VK.ink).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
                Text(m.kcal > 0 ? "\(rtNum(m.kcal)) kcal · \(rtNum(m.p)) g fehérje" : "még nincs kalóriája").font(.caption).foregroundStyle(VK.ink2)
            }
            .opacity(on ? 1 : 0.75)
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityLabel("\(r.name), \(rtNum(m.kcal)) kalória")
        .animation(.spring(duration: 0.35, bounce: 0.5), value: on)
        .sensoryFeedback(.selection, trigger: on)
    }
}

/// Opens Boop's recipe workshop; a saved recipe lands in his library and is picked for the menu at once.
struct RTWorkshopButton: View {
    @Environment(RTModel.self) private var d
    let title: String, line: String, ask: String
    var filled = false
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 12) {
                RTOrb(size: 22, hue: filled ? .white : VK.terheles2).frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(filled ? VK.onHue : VK.ink)
                    if !line.isEmpty { Text(line).font(.footnote).foregroundStyle(filled ? VK.onHue.opacity(0.85) : VK.ink2) }
                }
                Spacer()
            }
            .padding(16)
            .background { if filled { RoundedRectangle(cornerRadius: 24).fill(VKHue.kaja.strong) } else { VKGlass(radius: 24) } }
            .vkTint(VK.alvas, strength: filled ? 0 : 0.2)
        }
        .buttonStyle(.plain).disabled(d.food == nil)
        .sheet(isPresented: $open) {
            RecipeWorkshopSheet(food: d.food, profile: d.sensitivity, ask: ask) { saved in
                Task {
                    await d.reloadRecipes()
                    if !d.isPicked(saved) { d.togglePick(saved) }
                }
                open = false
            }
        }
    }
}

/// Boop fills the meals the chosen style is short of (mezo-r36n9.339): ask once, then keep (after review) or drop.
struct RTFill: View {
    @Environment(RTModel.self) private var d
    @State private var reviewing: RTFillDraft?
    var body: some View {
        let short = d.shortMeals
        Group {
            switch d.fillState {
            case .idle where !short.isEmpty:
                VStack(alignment: .leading, spacing: 10) {
                    Text("A „\(rtStyleName(d.macroStyle))” arányhoz kevés a recepted").font(.headline).foregroundStyle(VK.ink)
                    Text(d.coverage.map { "\(RTModel.mealNames[$0.kind] ?? "") \($0.fitting)" }.joined(separator: " · "))
                        .font(.footnote.monospacedDigit()).foregroundStyle(VK.ink2)
                    Text("Boop írjon hozzá? Legfeljebb \(min(RTModel.fillCap, short.reduce(0) { $0 + RTModel.enoughPerMeal - $1.fitting })) receptet, te döntöd el, melyik marad.")
                        .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    Button { Task { await d.fill() } } label: {
                        Text("Boop írjon hozzá").font(.subheadline.weight(.semibold)).foregroundStyle(VK.onHue)
                            .frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(VKHue.kaja.strong))
                    }.buttonStyle(.plain)
                }
                .padding(16).background(VKGlass(radius: 24))
            case .running:
                HStack(spacing: 10) { ProgressView(); Text("Boop recepteket ír…").foregroundStyle(VK.ink2) }
                    .frame(maxWidth: .infinity, minHeight: 60).accessibilityElement(children: .combine)
            case .failed:
                Text("Most nem sikerült recepteket írnom. A menüt a meglévő receptjeidből állítom össze.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            default:
                EmptyView()
            }
            ForEach(d.fillDrafts) { f in card(f) }
        }
        .sheet(item: $reviewing) { f in
            RTFillReview(food: d.food, profile: d.sensitivity, draft: f.draft) { saved in d.keepFilled(f.id, saved: saved); reviewing = nil }
                .vkSheetStyle([.large])
        }
    }

    private func card(_ f: RTFillDraft) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text((RTModel.mealNames[f.kind] ?? "").uppercased()).font(.caption2.weight(.bold)).foregroundStyle(VK.ink2)
            Text(f.draft.name).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            Text(f.draft.lines.prefix(4).map(\.name).joined(separator: ", ")).font(.footnote).foregroundStyle(VK.ink2).lineLimit(2)
            HStack(spacing: 10) {
                Button("Átnézem és megtartom") { reviewing = f }.font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(.white.opacity(0.12)))
                Button("Elvetem") { withAnimation(.snappy) { d.dropFilled(f.id) } }.font(.subheadline).foregroundStyle(VK.ink2)
                    .frame(minWidth: 88, minHeight: 44)
            }.buttonStyle(.plain)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(VKGlass(radius: 20))
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }
}

/// Boop's recipe through the same review and the same one save as every recipe route.
struct RTFillReview: View {
    @State private var model: RecipeImportModel
    let profile: SensitivityProfile?
    let onSaved: (Recipe) -> Void
    init(food: FoodClient?, profile: SensitivityProfile?, draft: WorkshopDraft, onSaved: @escaping (Recipe) -> Void) {
        _model = State(initialValue: RecipeImportModel(mode: .text, food: food, review: RecipeReview(workshop: draft), eyebrow: "BOOP RECEPTJE"))
        self.profile = profile; self.onSaved = onSaved
    }
    var body: some View {
        NKSheetFrame(hue: .fuel, eyebrow: "BOOP RECEPTJE", title: model.review?.name ?? "Recept") {
            ReviewBody(model: model, profile: profile, onSaved: onSaved)
        }
        .reviewFoodForm(model, profile: profile)
    }
}

struct RTReceptek: View {
    @Environment(RTModel.self) private var d
    @State private var filter = 0
    var body: some View {
        let picked = d.pickedRecipes.count
        let shown = d.recipes.filter { filter == 0 || RTModel.mealKind($0) == filter }
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(picked)").font(.system(size: 54, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText(value: Double(picked)))
            Text("recept kiválasztva").foregroundStyle(VK.ink2)
            Spacer()
            Text(picked >= 8 ? "bőven elég" : "legalább 8 kell egy változatos héthez").font(.caption).foregroundStyle(picked >= 8 ? VK.better : VK.terheles2)
                .multilineTextAlignment(.trailing).frame(maxWidth: 130, alignment: .trailing)
        }
        if d.recipes.isEmpty {
            if d.foodNet == .loading {
                HStack(spacing: 10) { ProgressView(); Text("Töltöm a receptjeidet").foregroundStyle(VK.ink2) }.frame(maxWidth: .infinity, minHeight: 100)
            } else if d.foodNet == .live {
                RTInfo(title: "Még nincs recepted", line: "Írjak párat? A célodhoz, a makróidhoz és a korlátozásaidhoz igazítom őket.", art: "ikon-facts", hue: VKHue.kaja.strong)
            } else {
                RTInfo(title: "A receptjeidet most nem érem el", line: "Net nélkül ez a lépés kimarad; a menüt jóváhagyás után akkor is összeállítom.")
                Button("Újra") { Task { await d.loadFood() } }.font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                RTPills(items: ["Mind", "Reggeli", "Ebéd", "Vacsora", "Nasi"], on: $filter, hue: VKHue.kaja.strong)
            }.scrollClipDisabled()
            if shown.isEmpty {
                Text("Ebben a csoportban nincs recepted.").font(.footnote).foregroundStyle(VK.ink2).frame(maxWidth: .infinity, alignment: .leading)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 18) {
                ForEach(shown) { r in
                    RTRecipeCard(r: r, on: d.isPicked(r)) { withAnimation(.snappy) { d.togglePick(r) } }
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
        }
        if d.foodNet == .live && d.food != nil { RTFill() }
        RTWorkshopButton(title: "Írj nekem új recepteket", line: "A célodhoz, a makróidhoz és a korlátozásaidhoz",
                         ask: "Írj egy receptet, ami illik a napi célomhoz: \(rtNum(d.base)) kcal és \(rtNum(d.protein)) g fehérje naponta, \(d.meals) étkezésre elosztva.")
    }
}

// MARK: - 14 Kamra

struct RTKamra: View {
    @Environment(RTModel.self) private var d
    @State private var items: [String] = []
    @State private var picked: Set<Int> = []
    @State private var loaded = false
    var body: some View {
        if !loaded {
            HStack(spacing: 10) { ProgressView(); Text("Benézek a kamrádba").foregroundStyle(VK.ink2) }.frame(maxWidth: .infinity, minHeight: 100)
                .task { await load() }
        } else if items.isEmpty {
            RTInfo(title: "Üres a kamrád", line: "Az Étel › Kamra oldalon felveheted, mi van otthon, és utána abból is írok recepteket.", art: "ikon-gallery", hue: VKHue.kaja.strong)
        } else {
            RTSection(title: "Mi van otthon?", trailing: "\(picked.count) kijelölve") {
                RTFlow(items: items) { i in
                    let on = picked.contains(i)
                    Button { withAnimation(.spring(duration: 0.35, bounce: 0.5)) { if on { picked.remove(i) } else { picked.insert(i) } } } label: {
                        RTHopChipLabel(text: items[i], on: on, hopping: false, delay: Double(i) * 0.07)
                    }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
                Text("A kamrádból töltöttem be. Ami elfogyott, vedd ki.").font(.footnote).foregroundStyle(VK.ink2)
            }
            let chosen = picked.sorted().map { items[$0] }
            RTWorkshopButton(title: "Írj recepteket ezekből", line: chosen.count < 2 ? "Jelölj ki legalább kettőt" : "Amit elmentesz, bekerül a menüdbe",
                             ask: "Írj egy receptet főleg ezekből: \(chosen.joined(separator: ", ")).", filled: true)
                .disabled(chosen.count < 2)
        }
        RTInfo(title: "Ez később is megy", line: "Az Étel oldalon bármikor kérhetsz receptet abból, ami épp otthon van.", art: "ikon-gallery", hue: VKHue.kaja.strong)
    }

    func load() async {
        defer { loaded = true }
        if let food = d.food, let rows = try? await food.pantry() {
            items = Array(rows.filter { $0.onShelf && $0.kind.lowercased() != "supplement" }.map(\.name).prefix(24))
        } else if d.food == nil {
            items = ["Csirkemell", "Bulgur", "Brokkoli", "Joghurt", "Tojás", "Rizs", "Paradicsom", "Zabpehely"]
        }
        picked = Set(items.indices.prefix(4))
    }
}

struct RTHopChipLabel: View {
    let text: String, on: Bool, hopping: Bool, delay: Double
    @State private var up = false
    var body: some View {
        Text(text).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 9)
            .foregroundStyle(on ? VK.onHue : VK.ink).background(Capsule().fill(on ? VKHue.kaja.strong : VK.track))
            .offset(y: up ? -7 : 0)
            .onChange(of: hopping) { _, h in
                if h { withAnimation(.easeInOut(duration: 0.32).repeatForever().delay(delay)) { up = true } } else { withAnimation(.spring) { up = false } }
            }
    }
}

// MARK: - 15 Heti menü

// MARK: - 16 Alvás

struct RTAlvasHero: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        HStack(spacing: 22) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.15), lineWidth: 16)
                Circle().trim(from: 0, to: Double(d.sleep) / 600).stroke(Color.white, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90)).shadow(color: .white.opacity(0.5), radius: 8)
                    .animation(.spring(duration: 0.6), value: d.sleep)
                VStack(spacing: 0) {
                    Text(d.sleepText).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText(value: Double(d.sleep)))
                    Text("alvás").font(.caption).foregroundStyle(VK.ink2)
                }
            }.frame(width: 150, height: 150)
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Lefekvés").font(.caption).foregroundStyle(VK.ink2)
                    Text(d.bedtime).font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText())
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Ébredés").font(.caption).foregroundStyle(VK.ink2)
                    Text(rtTime(d.wake)).font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText())
                }
            }
        }
    }
}

struct RTAlvas: View {
    @Environment(RTModel.self) private var draft
    @State private var dayType = 0
    var body: some View {
        @Bindable var d = draft
        let diff = d.sleep - d.sleepMin
        RTSection(title: "Mennyit aludnál?", trailing: "ajánlott: \(d.sleepMin / 60) ó \(String(format: "%02d", d.sleepMin % 60))") {
            HStack {
                RTStep(value: d.sleepText, width: 110, down: { d.sleepSet = max(360, d.sleep - 15) }, up: { d.sleepSet = min(570, d.sleep + 15) })
                Spacer()
                if diff != 0 {
                    Button { withAnimation(.spring) { d.sleepSet = nil } } label: {
                        Text("Vissza az ajánlottra").font(.subheadline.weight(.semibold)).foregroundStyle(VK.alvas2)
                    }.buttonStyle(.plain).transition(.opacity)
                }
            }
            Text(diff == 0 ? "7 ó 30 alap + heti \(d.gym + d.volley) terhelés × 6 perc. Ennyi kell, hogy az edzéseidből regenerálódj."
                 : diff < 0 ? "\(-diff) perccel kevesebb az ajánlottnál. Menni fog, de lassabban regenerálódsz — a Forma pontszámod ezt mutatni fogja."
                 : "\(diff) perccel több az ajánlottnál — ha belefér, csak jobb.")
                .font(.footnote).foregroundStyle(diff < 0 ? VK.terheles2 : VK.ink2).fixedSize(horizontal: false, vertical: true).contentTransition(.opacity)
        }
        RTSection(title: "Melyiket rögzíted?") {
            RTPills(items: ["Az ébredést", "A lefekvést"], on: $d.anchor, hue: VK.alvas)
            HStack {
                Text(d.anchor == 0 ? "Ébredés" : "Lefekvés").font(.headline).foregroundStyle(VK.ink).contentTransition(.opacity)
                Spacer()
                RTStep(value: d.anchor == 0 ? rtTime(d.wake) : d.bedtime, width: 80, down: { d.wake -= 15 }, up: { d.wake += 15 })
            }
            Text(d.anchor == 0 ? "Ebből számolom a lefekvést: \(d.bedtime) (15 perc elalvással)." : "Ebből számolom az ébredést: \(rtTime(d.wake)).")
                .font(.footnote).foregroundStyle(VK.ink2).contentTransition(.numericText())
        }
        RTSection(title: "Így néz ki egy napod") {
            RTPills(items: ["Edzésnap", "Sportnap", "Pihenő"], on: $dayType, hue: VK.alvas)
            RTDayStrip(kind: dayType, bed: Double(((d.bed % 1440) + 1440) % 1440) / 60, wake: Double(d.wake) / 60, sportStart: Double(d.sportStart), sportHours: [1, 1.5, 2][d.sportLength])
        }
    }
}

struct RTDayItem: Identifiable { let from: Double, to: Double, color: Color, name: String; var id: String { "\(name)-\(from)" } }

struct RTDayStrip: View {
    let kind: Int, bed: Double, wake: Double, sportStart: Double, sportHours: Double
    var items: [RTDayItem] {
        var a = [RTDayItem(from: 0, to: wake, color: VK.alvas, name: "Alvás"), RTDayItem(from: wake + 0.5, to: wake + 1, color: VKHue.kaja.strong, name: "Reggeli"),
                 RTDayItem(from: 12, to: 12.5, color: VKHue.kaja.strong, name: "Ebéd"), RTDayItem(from: 16, to: 16.4, color: VKHue.kaja.strong, name: "Edzés előtti"),
                 RTDayItem(from: 19.5, to: 20, color: VKHue.kaja.strong, name: "Vacsora"), RTDayItem(from: bed + 0.25, to: 24, color: VK.alvas, name: "Alvás")]
        if kind == 0 { a.append(RTDayItem(from: 17.5, to: 18.5, color: VK.terheles, name: "Edzés")) }
        if kind == 1 { a.append(RTDayItem(from: sportStart, to: sportStart + sportHours, color: VK.regen, name: "Röplabda")); a[4] = RTDayItem(from: sportStart - 1.5, to: sportStart - 1, color: VKHue.kaja.strong, name: "Vacsora") }
        if kind == 2 { a[3] = RTDayItem(from: 16, to: 16.4, color: VKHue.kaja.strong, name: "Uzsonna"); a.append(RTDayItem(from: 10, to: 10.75, color: VK.regen2, name: "Séta")) }
        return a
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track).frame(height: 40)
                    ForEach(items) { it in
                        RoundedRectangle(cornerRadius: 7).fill(it.color)
                            .frame(width: max(5, g.size.width * (it.to - it.from) / 24), height: 40)
                            .offset(x: g.size.width * it.from / 24)
                    }
                }
                .clipShape(Capsule())
            }.frame(height: 40)
            HStack { ForEach([0, 6, 12, 18, 24], id: \.self) { h in Text("\(h)").font(.caption2).foregroundStyle(VK.ink3); if h < 24 { Spacer() } } }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(items.filter { $0.name != "Alvás" }.sorted { $0.from < $1.from }) { it in
                    HStack(spacing: 10) {
                        Circle().fill(it.color).frame(width: 9, height: 9)
                        Text(rtTime(Int(it.from * 60))).font(.subheadline.monospacedDigit()).foregroundStyle(VK.ink2).frame(width: 48, alignment: .leading)
                        Text(it.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    }
                }
                HStack(spacing: 10) {
                    Circle().fill(VK.alvas).frame(width: 9, height: 9)
                    Text(rtTime(Int(bed * 60))).font(.subheadline.monospacedDigit()).foregroundStyle(VK.ink2).frame(width: 48, alignment: .leading)
                    Text("Lefekvés").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                }
            }
        }
        .animation(.spring(duration: 0.5), value: kind)
        .animation(.spring(duration: 0.5), value: bed)
        .animation(.spring(duration: 0.5), value: wake)
    }
}

// MARK: - 17 Jóváhagyás

struct RTJovahagy: View {
    @Environment(RTModel.self) private var d
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    var go: (RutinStep) -> Void = { _ in }
    static func date(_ day: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMM d., EEEE"
        return f.string(from: day)
    }
    var body: some View {
        let start = d.draft.startDate(today: d.clock(), calendar: .current)
        let end = Calendar.current.date(byAdding: .day, value: d.draft.weeks * 7 - 1, to: start) ?? start
        let kcals = (0..<7).map { d.dayKcal($0) }
        let short = ["creatine": "kreatin", "vitd": "D-vitamin", "omega3": "omega-3", "caffeine": "koffein"]
        let supps = d.activeSupplements.compactMap { short[$0.key] } + d.ownSupplements.filter(\.on).map { String($0.key.dropFirst(4)) }
        let avoid = d.excluded.sorted().compactMap { RTModel.sensitivityNames[$0]?.lowercased() }
        HStack(spacing: 16) {
            RTOrb(size: 40, sparks: true).frame(width: 74, height: 74)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(d.draft.goal.title) · \(d.draft.weeks) hét").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                Text("\(Self.date(start)) → \(Self.date(end))").font(.subheadline).foregroundStyle(VK.ink2)
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let kind = d.dayKind(i)
                VStack(spacing: 5) {
                    Text(rtDays[i]).font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                    Circle().fill(kind == "Edzés" ? VK.terheles : kind == "Sport" ? VK.regen : kind == "Dupla" ? VK.terheles2 : VK.track).frame(width: 30, height: 30)
                    Text(rtNum(kcals[i])).font(.system(size: 9, weight: .semibold).monospacedDigit()).foregroundStyle(VK.ink2)
                }.frame(maxWidth: .infinity).rtIn(i)
                .accessibilityElement(children: .combine)
            }
        }
        RTGroup {
            sum("ikon-trend", VK.terheles, kcals.min() == kcals.max() ? "\(rtNum(kcals[0])) kcal naponta" : "\(rtNum(kcals.min() ?? 0)) – \(rtNum(kcals.max() ?? 0)) kcal",
                "\(rtNum(d.protein)) g fehérje · \(["minden nap ugyanannyi", "napokhoz igazítva", "erősen napokhoz igazítva"][RTModel.modes.firstIndex(of: d.draft.nutritionMode) ?? 1])", .hatas)
            RTLine()
            sum("ikon-facts", VK.protein, "Arány: \(rtStyleName(d.macroStyle))",
                { let g = d.styleGrams(d.macroStyle); return "F \(rtNum(g.p)) g · Sz \(rtNum(g.c)) g · Zs \(rtNum(g.f)) g" }(), .arany)
            RTLine()
            sum("ikon-load", VK.terheles, d.draft.gymDays.isEmpty ? "Még nincs edzésnap" : d.draft.needsProgramme ? "Válassz edzésprogramot · heti \(d.draft.gymDays.count) nap" : "\(d.draft.blockName ?? "Edzésblokk"), heti \(d.draft.gymDays.count) nap",
                "\(["Kiegyensúlyozott", "Volumen", "Erő"][d.style]) · \(d.draft.sessionMinutes) perc" + (d.volley > 0 ? " · + \(d.volley) sport" : ""), d.draft.needsProgramme ? .hangsuly : .program)
            RTLine()
            sum("ikon-facts", VKHue.kaja.strong, "\(d.meals) étkezés · heti menü",
                ([d.pickedRecipes.isEmpty ? "Boop választ receptet" : "\(d.pickedRecipes.count) recept"] + (avoid.isEmpty ? [] : ["kerülöd: " + avoid.joined(separator: ", ")])).joined(separator: " · "), .receptek)
            RTLine()
            sum("ikon-supplements", VKHue.kaja.strong, supps.isEmpty ? "Nincs kiegészítő" : "\(supps.count) kiegészítő", supps.joined(separator: ", "), .kiegeszitok)
            RTLine()
            sum("ikon-sleep-time", VK.alvas, "\(d.sleepText) alvás", "\(d.bedtime) – \(rtTime(d.wake))", .alvas)
            if SzokasokFeature.enabled {
                RTLine()
                let l = Self.lancaidLine(d.draft, store: szokasok)
                sum("ikon-morning", VK.terheles, l.0, l.1, .lancaid)
            }
        }
        Text(d.draft.seasonId != nil ? "Jóváhagyás után a változás azonnal él." : "Jóváhagyás után minden egyszerre áll be. Addig semmi nem változik az appban.")
            .font(.footnote).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
    }
    func sum(_ art: String, _ hue: Color, _ t: String, _ l: String, _ step: RutinStep) -> some View {
        Button { go(step) } label: {
            HStack(spacing: 12) {
                VKGlossIcon(symbol: "circle", hue: hue, size: 15, art: art).frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.headline).foregroundStyle(VK.ink)
                    if !l.isEmpty { Text(l).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(); Image(systemName: "chevron.right").font(.caption).foregroundStyle(VK.ink3)
            }
            .padding(.horizontal, 16).padding(.vertical, 14).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityHint("Visszavisz ehhez a lépéshez")
    }
}


// MARK: - Hatás: one decision — how closely food follows his days

struct RTHatasHero: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        let total = (0..<7).map { d.dayKcal($0) }.reduce(0, +)
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                RTCount(value: total, font: .system(size: 48, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                Text("kcal / hét — mindig ugyanennyi").font(.subheadline).foregroundStyle(VK.ink2)
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<7, id: \.self) { i in
                    let kcal = d.dayKcal(i), m = d.dayMacros(i)
                    VStack(spacing: 4) {
                        Text(rtNum(kcal)).font(.system(size: 10, weight: .bold).monospacedDigit()).foregroundStyle(VK.ink).contentTransition(.numericText(value: kcal))
                        VStack(spacing: 2) {
                            RoundedRectangle(cornerRadius: 4).fill(VK.carbs).frame(height: max(4, m.1 * 4 / 3600 * 150))
                            RoundedRectangle(cornerRadius: 4).fill(VK.fat).frame(height: max(4, m.2 * 9 / 3600 * 150))
                            RoundedRectangle(cornerRadius: 4).fill(VK.protein).frame(height: max(4, m.0 * 4 / 3600 * 150))
                        }
                        Text(rtDays[i]).font(.caption.weight(.bold)).foregroundStyle(VK.ink)
                        Text(d.dayKind(i)).font(.system(size: 9, weight: .semibold)).foregroundStyle(VK.ink2)
                    }
                    .frame(maxWidth: .infinity)
                    .animation(.spring(duration: 0.6, bounce: 0.3).delay(Double(i) * 0.04), value: d.cycle)
                }
            }
            .padding(.horizontal, 16)
            HStack(spacing: 14) { lg(VK.carbs, "szénhidrát"); lg(VK.fat, "zsír"); lg(VK.protein, "fehérje") }
        }
    }
    func lg(_ c: Color, _ t: String) -> some View { HStack(spacing: 4) { Circle().fill(c).frame(width: 8, height: 8); Text(t).font(.caption).foregroundStyle(VK.ink) } }
}

struct RTHatas: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        RTGroup {
            RTChoice(title: "Minden nap ugyanannyi", line: "A heti átlagot eszed minden nap. A legegyszerűbb, főzni is könnyebb.", art: "ikon-weight", hue: VKHue.kaja.strong, on: d.cycle == 0) { d.cycle = 0 }
            RTLine()
            RTChoice(title: "A napjaidhoz igazítva · ajánlott", line: "Edzés- és sportnapon több szénhidrát, pihenőnapon kevesebb. Akkor eszel többet, amikor a tested kéri.", art: "ikon-trend", hue: VKHue.kaja.strong, on: d.cycle == 1) { d.cycle = 1 }
            RTLine()
            RTChoice(title: "Erős szénhidrát-ciklus", line: "Ugyanez, de pihenőnapon a szénhidrát egy részét zsír váltja. Haladóknak, több figyelmet kér.", art: "ikon-load", hue: VKHue.kaja.strong, on: d.cycle == 2) { d.cycle = 2 }
        }
        RTInfo(title: "A heti összeg mindhárom esetben ugyanaz", line: "Csak az változik, melyik napra mennyi jut. A célodat egyik sem lassítja.", art: "ikon-target", hue: VK.terheles2)
        RTInfo(title: "Fehérje: \(rtNum(d.protein)) g minden nap", line: "Ez nem változik a napokkal — az izomépítéshez minden nap kell.", art: "ikon-facts", hue: VK.protein)
        RTInfo(title: "Ha változik a heted", line: "Egy áttett vagy kihagyott edzésnél aznapra újraszámolom.", art: "ikon-steps", hue: VK.regen)
    }
}

// MARK: - Célok és korlátok — only what the guidelines back

struct RTCelok: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        let keys = RutinFood.offered, chosen = d.excluded
        RTSection(title: "Mit nem ehetsz vagy nem eszel?", trailing: "\(chosen.count) kizárva") {
            RTFlow(items: keys) { i in
                let key = keys[i], on = chosen.contains(key)
                Button {
                    withAnimation(.spring(duration: 0.35, bounce: 0.5)) {
                        var next = d.excluded
                        if on { next.remove(key) } else { next.insert(key) }
                        d.excluded = next
                    }
                } label: {
                    Text(RTModel.sensitivityNames[key] ?? key).font(.subheadline.weight(.semibold)).strikethrough(on, color: VK.onHue)
                        .padding(.horizontal, 14).padding(.vertical, 9).foregroundStyle(on ? VK.onHue : VK.ink)
                        .background(Capsule().fill(on ? VK.worse : VK.track)).scaleEffect(on ? 1.05 : 1)
                }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
            if !d.otherSensitivities.isEmpty {
                Text("Ezeket is kerülöd: \(d.otherSensitivities.joined(separator: ", ")). Az Étel beállításaiban módosíthatod.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Text("A menü, a receptek és Boop javaslatai ezt kerülik.").font(.footnote).foregroundStyle(VK.ink2)
        }
        if !d.goalLines.isEmpty {
            RTSection(title: "Napi célok", trailing: d.whoLine) { rows(false) }
            RTSection(title: "Felső korlátok", trailing: "legfeljebb ennyi") { rows(true) }
            let changed = d.goalsChanged
            Button { withAnimation(.spring) { d.resetGoals() } } label: {
                Text(changed == 0 ? "Minden az ajánlott értéken" : "Vissza az ajánlottra (\(changed) módosítva)").font(.subheadline.weight(.semibold))
                    .foregroundStyle(changed == 0 ? VK.ink2 : VK.regen2).frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain).disabled(changed == 0)
            RTInfo(title: "Honnan vannak a számok?", line: "EFSA: az Európai Élelmiszerbiztonsági Hatóság ajánlása a nemedre és a korodra. WHO: az Egészségügyi Világszervezet felső korlátai. Ami mögött nincs ilyen ajánlás, azt nem állítom be helyetted.", art: "ikon-question")
        } else if d.foodNet == .loading {
            HStack(spacing: 10) { ProgressView(); Text("Töltöm a céljaidat").foregroundStyle(VK.ink2) }.frame(maxWidth: .infinity, minHeight: 80)
        } else {
            RTInfo(title: "A napi célokat most nem érem el", line: "Net nélkül ez a rész kimarad. A céljaid maradnak, ahogy vannak; később az Étel oldalon is átírhatod.")
            Button("Újra") { Task { await d.loadFood() } }.font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
        }
    }
    func fmt(_ v: Double, _ g: RTGoalLine) -> String { (g.step < 1 ? rtDec(v) : rtNum(v)) + " " + g.unit }
    func rows(_ limit: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(d.goalLines.filter { $0.limit == limit }) { g in
                let v = d.goalValue(g.key), rec = d.goalReference(g.key), same = abs(v - rec) < 0.0001
                let top = Swift.max(g.max, rec * 1.2, v)
                VStack(spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(g.name).font(.headline).foregroundStyle(VK.ink)
                                Text(g.source).font(.caption2.weight(.bold)).foregroundStyle(VK.ink).padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(VK.track))
                            }
                            Text(same ? g.why : "ajánlott: \(fmt(rec, g))").font(.caption).foregroundStyle(same ? VK.ink2 : VK.terheles2)
                                .fixedSize(horizontal: false, vertical: true).contentTransition(.opacity)
                        }
                        Spacer()
                        RTStep(value: (limit ? "≤ " : "") + fmt(v, g), width: 92, down: { d.setGoal(g.key, Swift.max(0, v - g.step)) }, up: { d.setGoal(g.key, Swift.min(top, v + g.step)) })
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(VK.track)
                            Capsule().fill(limit ? VK.worse : VK.better).frame(width: Swift.max(6, geo.size.width * v / top))
                            Rectangle().fill(VK.ink).frame(width: 2, height: 12).offset(x: geo.size.width * rec / top)
                        }
                    }.frame(height: 6)
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .contain)
                Rectangle().fill(VK.hairline).frame(height: 1)
            }
        }
    }
}

// MARK: - Kiegészítők — few, each with its evidence; a daily amount is split into doses

struct RTKiegeszitok: View {
    @Environment(RTModel.self) private var d
    @State private var adding = false
    @State private var ownName = ""
    @State private var ownDose = ""
    var body: some View {
        let kinds = RutinSupplementKind.all, count = d.activeSupplements.count + d.ownSupplements.filter(\.on).count
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(count)").font(.system(size: 54, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText(value: Double(count)))
            Text("kiegészítő · az étkezéseidhez osztva").foregroundStyle(VK.ink2)
            Spacer()
        }
        VStack(spacing: 0) {
            ForEach(kinds, id: \.key) { kind in
                let s = d.supplement(kind.key), active = s.on, text = RTSuppText.all[kind.key]!
                let amount = s.gramsPerDay ?? kind.standard
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        VKGlossIcon(symbol: "circle", hue: active ? VKHue.kaja.strong : VK.ink3, size: 15, art: "ikon-supplements").frame(width: 36, height: 36)
                            .scaleEffect(active ? 1.1 : 0.95)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(text.name).font(.headline).foregroundStyle(VK.ink)
                            Text(text.what).font(.footnote).foregroundStyle(VK.ink2)
                        }
                        Spacer()
                        RTSwitch(label: text.name, on: active) {
                            withAnimation(.spring(duration: 0.4, bounce: 0.3)) { var n = s; n.on.toggle(); n.gramsPerDay = amount; d.setSupplement(n) }
                        }
                    }
                    if active {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Naponta").font(.subheadline).foregroundStyle(VK.ink2)
                                Spacer()
                                RTStep(value: rtNum(amount) + " " + kind.unit, width: 88,
                                       down: { var n = s; n.gramsPerDay = Swift.max(kind.min, amount - kind.step); d.setSupplement(n) },
                                       up: { var n = s; n.gramsPerDay = Swift.min(kind.max, amount + kind.step); d.setSupplement(n) })
                            }
                            doses(kind, amount)
                            Text(text.evidence).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                            Text("Forrás: \(text.source)").font(.caption2.weight(.bold)).foregroundStyle(VK.ink).padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(VK.track))
                        }
                        .padding(.leading, 48)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(.vertical, 14)
                Rectangle().fill(VK.hairline).frame(height: 1)
            }
            ForEach(d.ownSupplements, id: \.key) { own in
                HStack(spacing: 12) {
                    VKGlossIcon(symbol: "circle", hue: VK.ink3, size: 15, art: "ikon-supplements").frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(own.key.dropFirst(4))).font(.headline).foregroundStyle(VK.ink)
                        Text("A sajátod\(own.dose.map { " · \($0)" } ?? "")").font(.footnote).foregroundStyle(VK.ink2)
                    }
                    Spacer()
                    Button("Törlöm") { withAnimation { d.draft.supplements.removeAll { $0.key == own.key } } }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).frame(minHeight: 44)
                }
                .padding(.vertical, 12)
                Rectangle().fill(VK.hairline).frame(height: 1)
            }
        }
        if adding {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Név (például magnézium)", text: $ownName).textFieldStyle(.plain).padding(12).background(RoundedRectangle(cornerRadius: 14).fill(VK.track)).foregroundStyle(VK.ink)
                TextField("Adag (például 1 kapszula)", text: $ownDose).textFieldStyle(.plain).padding(12).background(RoundedRectangle(cornerRadius: 14).fill(VK.track)).foregroundStyle(VK.ink)
                HStack {
                    Button("Mégse") { withAnimation { adding = false } }.font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).frame(minHeight: 44)
                    Spacer()
                    Button("Hozzáadom") {
                        let name = ownName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let dose = ownDose.trimmingCharacters(in: .whitespacesAndNewlines)
                        withAnimation {
                            d.setSupplement(RutinSupplement(key: "own:" + name, on: true, dose: dose.isEmpty ? nil : dose))
                            ownName = ""; ownDose = ""; adding = false
                        }
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(VK.regen2).frame(minHeight: 44)
                    .disabled(ownName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        } else {
            Button { withAnimation { adding = true } } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("+ Saját kiegészítő").font(.headline).foregroundStyle(VK.regen2)
                    Text("Amit ezeken felül szedsz. A sajátodként jelölöm, nem Boop ajánlásaként.").font(.footnote).foregroundStyle(VK.ink2)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        RTInfo(title: "Miért csak ennyi?", line: "Csak az került ide, ami mögött erős kutatás vagy hatósági ajánlás áll. A legtöbb más kiegészítőnél egészséges, jól étkező embernél nincs meggyőző bizonyíték.", art: "ikon-question")
    }

    /// The day's amount, split so no dose is over the safe single amount, and pinned to his meals.
    @ViewBuilder func doses(_ kind: RutinSupplementKind, _ amount: Double) -> some View {
        let parts = SupplementDosing.doses(gramsPerDay: amount, cap: kind.cap), n = parts.count
        let meals = kind.key == "caffeine" ? ["edzés előtt"] : Array(d.mealPlan.map { $0.name.lowercased() }.prefix(n))
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<n, id: \.self) { k in
                    VStack(spacing: 2) {
                        Text(RutinSupplementKind.doseText(parts[k], unit: kind.unit)).font(.subheadline.weight(.bold)).foregroundStyle(VK.onHue)
                        Text(k < meals.count ? meals[k] : "\(k + 1). adag").font(.system(size: 9, weight: .semibold)).foregroundStyle(VK.onHue.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(VKHue.kaja.strong))
                    .transition(.scale.combined(with: .opacity))
                }
            }
            if n > 1 {
                Text("\(n) adagra osztottam: egyszerre legfeljebb \(rtNum(kind.cap)) \(kind.unit), így kíméli a gyomrod, és jobban hasznosul.")
                    .font(.footnote.weight(.semibold)).foregroundStyle(VK.terheles2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.3), value: n)
    }
}

// MARK: - Heti menü — with the day's calories and macros

struct RTMenu: View {
    @Environment(RTModel.self) private var d
    @State private var day = 0
    @State private var filled = 0
    @State private var swaps: [Int: Int] = [:]
    func recipe(_ day: Int, _ meal: Int) -> Recipe? { d.menuDraft(day: day, meal: meal, shift: swaps[day * 10 + meal] ?? 0) }
    var body: some View {
        let mealNames = d.mealPlan.map(\.name), n = Swift.max(d.meals, 1)
        let target = d.dayKcal(day), m = d.dayMacros(day)
        let slots = (0..<n).map { recipe(day, $0) }
        let eaten = slots.compactMap { $0?.perServing }
        let kcal = eaten.reduce(0) { $0 + $1.kcal }, p = eaten.reduce(0) { $0 + $1.p }
        let c = eaten.reduce(0) { $0 + $1.c }, f = eaten.reduce(0) { $0 + $1.f }
        let open = slots.filter { $0 == nil }.count
        let total = 7 * n, placed = (0..<7).reduce(0) { acc, i in acc + (0..<n).filter { recipe(i, $0) != nil }.count }
        if d.pickedRecipes.isEmpty {
            RTInfo(title: "Nincs még kiválasztott recept", line: "Lépj vissza, és válassz párat, vagy kérj újakat. Ha kihagyod, jóváhagyás után Boop a receptjeidből állítja össze a hetet.", art: "ikon-facts", hue: VKHue.kaja.strong)
        }
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    Button { withAnimation(.spring(duration: 0.4, bounce: 0.3)) { day = i } } label: {
                        VStack(spacing: 5) {
                            Text(rtDays[i]).font(.caption.weight(.bold)).foregroundStyle(i == day ? VK.ink : VK.ink2)
                            ForEach(0..<n, id: \.self) { mm in
                                let k = i * n + mm, gap = recipe(i, mm) == nil
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(gap ? VK.track : VKHue.kaja.strong.opacity(0.4 + Double(mm) * 0.12))
                                    .overlay { if gap { RoundedRectangle(cornerRadius: 5).strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 2])) } }
                                    .frame(height: 20).scaleEffect(k < filled ? 1 : 0.2).opacity(k < filled ? 1 : 0)
                            }
                            Text(rtNum(d.dayKcal(i))).font(.system(size: 9, weight: .semibold).monospacedDigit()).foregroundStyle(VK.ink2)
                        }
                        .padding(6).frame(maxWidth: .infinity)
                        .background { RoundedRectangle(cornerRadius: 14).fill(i == day ? VK.track : .clear) }
                        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(VKHue.kaja.strong, lineWidth: i == day ? 2 : 0) }
                    }.buttonStyle(.plain).accessibilityLabel(rtDayNames[i])
                }
            }
            Text("\(placed) / \(total) étkezés beosztva · a szaggatott helyre Boop választ").font(.footnote).foregroundStyle(VK.ink2).contentTransition(.numericText())
        }
        .task(id: n) { filled = 0; for i in 1...(7 * n) { try? await Task.sleep(for: .milliseconds(24)); withAnimation(.spring(duration: 0.3, bounce: 0.5)) { filled = i } } }
        RTSection(title: rtDayNames[day], trailing: d.dayKind(day)) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(rtNum(kcal)).font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText(value: kcal))
                Text("/ \(rtNum(target)) kcal").font(.title3).foregroundStyle(VK.ink2).contentTransition(.numericText(value: target))
                Spacer()
                Text(open > 0 ? "\(open) hely még üres" : abs(kcal - target) <= target * 0.1 ? "kijön a nap" : kcal < target ? "kevesebb a célnál" : "több a célnál")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(open == 0 && abs(kcal - target) <= target * 0.1 ? VK.better : VK.terheles2)
            }
            HStack(spacing: 10) {
                macro("Fehérje", p, m.0, VK.protein)
                macro("Szénhidrát", c, m.1, VK.carbs)
                macro("Zsír", f, m.2, VK.fat)
            }
            VStack(spacing: 0) {
                ForEach(0..<n, id: \.self) { mm in
                    let r = slots[mm], look = r.map(rtRecipeLook) ?? (VK.track, "ikon-facts"), s = r?.perServing
                    Button { withAnimation(.spring(duration: 0.4, bounce: 0.3)) { swaps[day * 10 + mm, default: 0] += 1 } } label: {
                        HStack(spacing: 14) {
                            RoundedRectangle(cornerRadius: 14).fill(r == nil ? VK.track : look.0.opacity(0.75)).frame(width: 52, height: 52)
                                .overlay { if r != nil { VKGlossIcon(symbol: "circle", hue: .white, size: 16, art: look.1).frame(width: 34, height: 34) } }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mm < mealNames.count ? mealNames[mm] : "Étkezés").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                                Text(r?.name ?? "Ide nincs még recept").font(.headline).foregroundStyle(r == nil ? VK.terheles2 : VK.ink)
                                    .id((r?.name ?? "") + "\(mm)").transition(.push(from: .bottom).combined(with: .opacity))
                                if let s {
                                    Text("\(rtNum(s.kcal)) kcal · \(rtNum(s.p)) g fehérje · \(rtNum(s.c)) g szénhidrát · \(rtNum(s.f)) g zsír")
                                        .font(.caption).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.7)
                                }
                            }
                            Spacer()
                            if r != nil {
                                Text("Csere").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(VK.track))
                            }
                        }
                        .padding(.vertical, 12).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(r == nil)
                    .accessibilityHint(r == nil ? "" : "Másik receptre cseréli")
                    Rectangle().fill(VK.hairline).frame(height: 1)
                }
            }
        }
        RTInfo(title: "Mire jó a heti menü?", line: "Minden nap tudod, mit eszel, és kijön a napi kalóriád és fehérjéd. Ez még előnézet: jóváhagyás után Boop állítja össze a hetet, és abból készül a bevásárlólistád is az Étel › Hét oldalon.", art: "ikon-facts", hue: VKHue.kaja.strong)
    }
    func macro(_ name: String, _ v: Double, _ target: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(rtNum(v)).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(VK.ink).contentTransition(.numericText(value: v))
                Text("/ \(rtNum(target)) g").font(.caption).foregroundStyle(VK.ink2)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(c).frame(width: Swift.max(4, g.size.width * Swift.min(1, v / Swift.max(target, 1))))
                }
            }.frame(height: 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
// MARK: - Mezociklus: hangsúlyok és program (the real new-block model's content in the wizard's frame)

struct RTHangsuly: View {
    let model: NewBlockModel
    @State private var blocked: UjBlokkBlocked?
    var body: some View {
        let count = { (t: String) in UjBlokkAlapok.muscles.filter { model.tier($0) == t }.count }
        HStack(spacing: 10) {
            ForEach(Array([("Hangsúly", "emphasize"), ("Építés", "grow"), ("Tartás", "maintain")].enumerated()), id: \.offset) { _, t in
                VStack(spacing: 2) {
                    Text("\(count(t.1))").font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(VK.ink).contentTransition(.numericText(value: Double(count(t.1))))
                    Text(t.0).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                }.frame(maxWidth: .infinity)
            }
        }
        budget
        RTSection(title: "Izmok", trailing: "\(model.days.count) nap · \(model.minutes) perc") {
            VStack(spacing: 0) {
                ForEach(Array(UjBlokkAlapok.muscles.enumerated()), id: \.element) { i, m in
                    if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                    VStack(alignment: .leading, spacing: 8) {
                        UjBlokkTierRow(name: SubMuscles.groupName(m), tier: MuscleTier(wire: model.tier(m)),
                                       disabled: { model.check(m, to: $0.rawValue) != .ok }) { tier in
                            let result = model.setTier(m, tier.rawValue)
                            blocked = planRaiseText(result, emphasizeMax: model.intakeBudget?.emphasizeMax ?? 2).map { UjBlokkBlocked(muscle: m, text: $0) }
                        }
                        if let b = blocked, b.muscle == m {
                            Text(b.text).font(.footnote.weight(.semibold)).foregroundStyle(VK.terheles2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 12)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.tiers)
        RTInfo(title: "Mit jelentenek?", line: "Hangsúly: itt építünk a legtöbbet. Építés: rendesen nő. Tartás: megtartja, amit eddig felépítettél. A heti keret szab határt annak, mennyi fér bele.", art: "ikon-question")
            .task { if model.phase == .editing { await model.refresh() } }
    }

    @ViewBuilder private var budget: some View {
        let evaluation: WireEvaluation? = { if case .candidates(let c) = model.phase { c.lead?.evaluation } else { nil } }()
        if let data = PlanBudget(intake: model.intakeBudget, evaluation: evaluation, tier: { MuscleTier(wire: model.tier($0)) },
                                 minutes: model.minutes, days: model.days.count,
                                 emphasized: model.tiers.values.filter { $0 == "emphasize" }.count) {
            PlanBudgetCard(data: data)
        }
    }
}

struct RTProgram: View {
    let model: NewBlockModel
    /// The split he picked; the wizard makes the template from it on „Tovább".
    @Binding var picked: WireCandidate?
    @State private var shown: WireCandidates?
    @State private var chosen = 0
    var body: some View {
        Group {
            if let c = shown {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(c.candidates.count)").font(.system(size: 54, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                    Text("program fér bele · \(model.days.count) nap, legfeljebb \(model.minutes) perc, \(model.weeks) hét").foregroundStyle(VK.ink2)
                    Spacer()
                }
                VStack(spacing: 12) {
                    ForEach(Array(c.candidates.enumerated()), id: \.element.splitKey) { i, candidate in
                        UjBlokkCandidateCard(candidate: candidate, limit: model.minutes, selected: chosen == i) {
                            withAnimation(.snappy) { chosen = i }
                            picked = candidate
                        }
                    }
                }
                Text("A percek pihenővel együtt értendők. Minden izom legalább kétszer kap munkát hetente, és egy izom sem kap két egymást követő napon nehéz adagot.")
                    .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                RTInfo(title: "A gyakorlatokat a következő lépésben látod", line: "A választott programot napokra bontom gyakorlatokkal — ott bármit átírhatsz.", art: "ikon-question")
            } else {
                HStack(spacing: 10) { ProgressView(); Text("Keresem a jó programokat").foregroundStyle(VK.ink2) }.frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .sensoryFeedback(.selection, trigger: chosen)
        .onChange(of: model.phase, initial: true) { _, phase in
            guard case .candidates(let c) = phase else { return }
            if shown?.candidates.map(\.splitKey) != c.candidates.map(\.splitKey) { chosen = c.candidates.firstIndex { $0.recommended } ?? 0 }
            shown = c
            picked = c.candidates.indices.contains(chosen) ? c.candidates[chosen] : nil
        }
        .task { if model.phase == .editing { await model.refresh() } }
    }
}
/// Our own drawn switch: one tap flips it (the system toggle swallowed taps inside the scrolling step).
struct RTSwitch: View {
    let label: String
    let on: Bool
    let flip: () -> Void
    var body: some View {
        Button(action: flip) {
            Capsule().fill(on ? VK.regen : VK.track).frame(width: 54, height: 32)
                .overlay(alignment: on ? .trailing : .leading) { Circle().fill(.white).padding(3).shadow(color: .black.opacity(0.2), radius: 2, y: 1) }
                .frame(minWidth: 60, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityLabel(label).accessibilityValue(on ? "bekapcsolva" : "kikapcsolva").accessibilityAddTraits(.isToggle)
    }
}
