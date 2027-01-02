import SwiftUI
import BoopCore
import BoopDesign

/// **One pattern of „Igaz ez rád?" on a page of its own** — what „Mire alapozom" opens. The lead is how sure Atlas is
/// (the dial of days, the stage word, the three stages drawn, since when); under it the days as a grid, the two kinds of
/// day side by side and days he can remember. The reasoning, the counting rule and the days without data sit behind
/// three rows, and what an „Igaz" changes closes the page. The card's three answers stay pinned at the bottom, one tap
/// away from the first look; at the larger text sizes they close the page instead of covering it. With too few days only the days so
/// far show, unmarked; a pattern read from his entries shows those entries. The card's own sentence is not repeated
/// (owner, 2026-12-31, mezo-r36n9.599).
struct PAHetedObservationPage: View {
    let ask: AHetedAsk
    let store: AHetedStore
    /// Answering is open on the reviewed week only.
    let isReviewed: Bool
    let onAnswer: (AHetedVerdict) -> Void
    let onUndo: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var phase: Phase = .loading
    @State private var door: Door?
    @State private var attempt = 0
    // SPIKE (mezo-r36n9.635.1): the trial built on „Figyeljük"
    @State private var trialOpen = false
    private var spike: HangjaSpikeState { .shared }
    private var trialWeeks: Int? { spike.trials[ask.id] }
    private var trialDone: Bool { HangjaSpike.trial == "result" }

    /// Read live from the store: the week can close and the connection can drop while the page is open.
    private var canAnswer: Bool { isReviewed && !offline && !store.isDone }
    /// The phone has no network, or the last answer or weekly read could not get through.
    private var offline: Bool { store.offline || !(ritmus?.online ?? true) }
    private var pinned: Bool { typeSize <= .xLarge }

    enum Phase: Equatable { case loading, ready(AHetedObservation), failed }
    enum Door: String, Identifiable {
        case thinking, method, missing
        var id: String { rawValue }
    }

    private var hue: PCHue { ask.pcHue }

    var body: some View {
        ZStack {
            page
            if pinned && !closed { dock.frame(maxHeight: .infinity, alignment: .bottom).zIndex(1) }
        }
        .navigationBarBackButtonHidden()
        .environment(\.pcSkin, PAHeted.tab.skin)
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
        .sheet(item: $door) { d in doorSheet(d).pcSheetStyle() }
        .sheet(isPresented: $trialOpen) {
            PAHetedTrialSheet(ask: ask, step: HangjaSpike.step(ask.id), onStart: { w in spike.trials[ask.id] = w; trialOpen = false; onAnswer(.watch) },
                              onClose: { trialOpen = false })
                .pcSheetStyle()
        }
        .task { if HangjaSpike.trial == "sheet" { try? await Task.sleep(for: .milliseconds(600)); trialOpen = true } }
        .task(id: attempt) { await load() }
        // back in the app, or the connection is back: read again behind what is on screen
        .onChange(of: scenePhase) { _, p in if p == .active { attempt += 1 } }
        .onChange(of: offline) { _, off in if !off, phase == .failed { attempt += 1 } }
        .onChange(of: ritmus?.online) { _, on in if on == true { attempt += 1 } }
    }

    private var page: some View {
        PCPage(tab: PAHeted.tab) {
            HStack(spacing: 10) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular) { dismiss() }
                Spacer(minLength: 0)
            }
            .frame(height: 48)
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                if store.verdicts[ask.id] == nil || store.verdicts[ask.id] == .watch {
                    Text("Lehetséges összefüggés").font(PCFont.label).foregroundStyle(hue.text).textCase(.uppercase).tracking(0.6)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(ask.title).font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if trialDone, phase != .loading {
                PCAtlasNote(title: "A próba véget ért", text: HangjaSpike.result(ask.id))
            }
            switch phase {
            case .loading: loading
            case .failed: failed
            case .ready(let obs): evidence(obs)
            }
            // not before the evidence is here: what follows it would slide away under his finger
            if phase != .loading { decision }
        }
    }

    private func load() async {
        #if DEBUG
        if let p = AHetedObservationPreview.phase(ask, monday: store.reviewed) { phase = p; return }
        #endif
        if phase == .loading, let known = await store.cachedObservation(ask.id) { phase = .ready(known) }
        let fresh = await store.observation(ask.id)
        if let fresh { phase = .ready(fresh) } else if phase == .loading, !Task.isCancelled { phase = .failed }
    }

    @ViewBuilder private func evidence(_ obs: AHetedObservation) -> some View {
        let weeks = aHetedObsWeeks(obs.days)
        lead(obs)
        if obs.weighed && !weeks.isEmpty { daysCard(obs, weeks) }
        let compare = obs.compare
        if !compare.isEmpty && !obs.effectWord.isEmpty { compareCard(obs, compare) }
        if !obs.examples.isEmpty { examples(obs) }
        if obs.hasDoors(beyond: ask.detail) { doors(obs) }
    }

    // MARK: Before the days are here

    private var loading: some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            HStack(spacing: 18) {
                Circle().stroke(PC.hairline, lineWidth: 14).frame(width: 96, height: 96).padding(8)
                VStack(alignment: .leading, spacing: 12) { PCBone(width: 110, height: 22); PCBone(width: 150); PCBone(width: 130) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm, mire alapozom")
    }

    private var failed: some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Most nem érem el a mögötte lévő napokat.").font(PCFont.body).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                again
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var again: some View {
        Button { if phase == .failed { phase = .loading }; attempt += 1 } label: {
            Text("Újra").font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
                .padding(.horizontal, 20).padding(.vertical, 8).frame(minHeight: 44).background { PCRaised(radius: 22) }.contentShape(Capsule())
        }
        .buttonStyle(PCPress())
    }

    // MARK: Lead: how sure Atlas is

    private func stageLine(_ obs: AHetedObservation) -> String {
        if obs.basis == .notes { return "A bejegyzéseidből olvastam ki, napról napra még nem mértem." }
        switch obs.stage {
        case .guess where obs.flat: return "Megvan elég nap, de még túl egyformák ahhoz, hogy összevessem őket."
        case .guess: return "\(waitNumberWord(obs.need)) napnyi adat után mondom meg, mennyire biztos ez."
        case .forming: return "Ennyi nap utal erre. Ez még véletlen is lehet, ezért nem építek rá."
        case .reliable: return "Ennyi nap utal erre. Ez már elég ahhoz, hogy építsek rá."
        }
    }

    private func lead(_ obs: AHetedObservation) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
        let have = obs.weighed ? obs.supporting : obs.paired, of = obs.weighed ? obs.counted : max(obs.need, obs.paired)
        let since = aHetedObsSinceLine(obs)
        return PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: hue, lead: true) {
            layout {
                if obs.basis == .days {
                    PCDial(value: Double(have), max: Double(of), hue: hue, size: typeSize.isAccessibilitySize ? 168 : 116, valueText: "\(have)/\(of)", unit: "nap",
                           parts: obs.weighed ? nil : of, accessibilityName: "Napok")
                        .environment(\.pcGroove, PC.grooveInWell)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)   // „31/39" has to fit the ring: the ring grows instead
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(obs.stage.word).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    stages(obs.stage)
                    Text(stageLine(obs)).font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let since {
                        Text(since).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mennyire biztos: \(obs.stage.word), a három fokozatból \(["az első", "a második", "a harmadik"][obs.stage.rawValue]).")
        .accessibilityValue([leadSpoken(obs), since].compactMap { $0 }.joined(separator: " "))
    }

    private func leadSpoken(_ obs: AHetedObservation) -> String {
        if obs.basis == .notes { return stageLine(obs) }
        if obs.flat { return "\(obs.paired) nap van meg. " + stageLine(obs) }
        if obs.collecting { return "\(obs.paired) nap van meg, \(obs.need) kell. " + stageLine(obs) }
        return "\(obs.counted) napból \(obs.supporting) utal erre. "
            + (obs.stage == .reliable ? "Ez már elég ahhoz, hogy építsek rá." : "Ez még véletlen is lehet, ezért nem építek rá.")
    }

    /// Sejtés · Alakul · Megbízható as three short bars, lit up to where it stands.
    private func stages(_ stage: AHetedObsStage) -> some View {
        HStack(spacing: 4) {
            ForEach(AHetedObsStage.allCases, id: \.rawValue) { s in
                Capsule().fill(s.rawValue <= stage.rawValue ? hue.strong : PC.ink3.opacity(0.22)).frame(width: 26, height: 6)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: The days, one by one

    private func daysCard(_ obs: AHetedObservation, _ weeks: [[AHetedObsDay?]]) -> some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 14) {
                PCCardHead(fallback: "calendar", hue: hue, name: "Mikor jött be", end: .none)
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(0..<7, id: \.self) { i in
                            Text(PAHetedMarks.short[i]).font(.caption2.weight(.semibold)).foregroundStyle(PC.ink3)
                                .lineLimit(1).frame(maxWidth: .infinity)
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)   // seven columns: past this the longer names shrank and the letters did not
                    ForEach(weeks.indices, id: \.self) { w in
                        HStack(spacing: 6) {
                            ForEach(0..<7, id: \.self) { i in
                                mark(weeks[w][i]?.supports, size: 26).frame(maxWidth: .infinity, minHeight: 28)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mikor jött be")
        .accessibilityValue("Az utolsó \(weeks.count) hétben \(obs.supporting) nap utal erre, \(obs.counted - obs.supporting) nap ellenpélda.")
    }

    /// A filled square with a tick speaks for it, a framed one with a cross against it, a dot is a day without data:
    /// the marks read by themselves, so the grid needs no legend.
    @ViewBuilder private func mark(_ supports: Bool?, size: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        switch supports {
        case true?:
            shape.fill(hue.strong).frame(width: size, height: size)
                .overlay { Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .heavy)).foregroundStyle(PC.onAction) }
        case false?:
            shape.strokeBorder(hue.strong, lineWidth: 1.5).frame(width: size, height: size)
                .overlay { Image(systemName: "xmark").font(.system(size: size * 0.42, weight: .heavy)).foregroundStyle(hue.text) }
        case nil: Circle().fill(PC.ink3.opacity(0.35)).frame(width: 5, height: 5)
        }
    }

    private func markWord(_ supports: Bool) -> some View {
        HStack(spacing: 6) {
            mark(supports, size: 18).accessibilityHidden(true)
            Text(supports ? "Erre utal" : "Ellenpélda")
        }
        .fixedSize()
    }

    // MARK: The two kinds of day, side by side

    private func compareCard(_ obs: AHetedObservation, _ rows: [AHetedObsCompare]) -> some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 14) {
                PCCardHead(fallback: "chart.bar.fill", hue: hue,
                           name: obs.effectWord.prefix(1).uppercased() + obs.effectWord.dropFirst(), end: .none)
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 6) {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline) { compareWords(row, spread: true) }
                            VStack(alignment: .leading, spacing: 2) { compareWords(row, spread: false) }
                        }
                        PCBar(fraction: row.fraction, hue: hue, height: 10).environment(\.pcGroove, PC.grooveInWell)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.label)
                    .accessibilityValue("\(row.all) napból \(row.hit)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func compareWords(_ row: AHetedObsCompare, spread: Bool) -> some View {
        Text(row.label).font(PCFont.body).foregroundStyle(PC.ink)
        if spread { Spacer(minLength: 8) }
        Text("\(row.all) napból \(row.hit)").font(PCFont.number(16, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
    }

    // MARK: Days he can remember

    private func examplesTitle(_ obs: AHetedObservation) -> String {
        // before the first whole day the entries it came from stand in for the days
        if obs.basis == .notes || obs.paired == 0 { return "Ezekből gondolom" }
        return obs.collecting ? "Az eddigi napok" : "Példanapok"
    }

    private func examples(_ obs: AHetedObservation) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead(examplesTitle(obs))
            PCCarousel(items: obs.examples, pageWidthFraction: 0.72) { e in
                PCWell(padding: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(aHetedObsDayLabel(e.date, weekday: true)).font(PCFont.bodyStrong).foregroundStyle(hue.text)
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(e.lines, id: \.self) { l in
                            HStack(alignment: .center, spacing: 10) {
                                PCSymbol(l.symbol, size: 18).frame(width: 30).accessibilityHidden(true)
                                Text(l.text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                        if let s = obs.mark(e) { markWord(s).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Behind doors

    private func doors(_ obs: AHetedObservation) -> some View {
        PCTray {
            if obs.argument(beyond: ask.detail) != nil || obs.alternative != nil {
                doorRow(.thinking, symbol: "sparkles", title: "Az érveim")
            }
            if !obs.method.isEmpty { doorRow(.method, symbol: "list.clipboard.fill", title: "Hogyan számolok") }
            if obs.missing != nil { doorRow(.missing, symbol: "doc.text", title: "Hiányzó napok") }
        }
    }

    private func doorRow(_ d: Door, symbol: String, title: String) -> some View {
        Button { door = d } label: { PCShelfRow(symbol: symbol, hue: hue, title: title, opens: true) }
            .buttonStyle(PCPress())
    }

    @ViewBuilder private func doorSheet(_ d: Door) -> some View {
        if case .ready(let obs) = phase {
            switch d {
            case .thinking:
                PCSheetPage("Az érveim", onClose: { door = nil }) {
                    if let r = obs.argument(beyond: ask.detail) { doorText(nil, r) }
                    if let a = obs.alternative { doorText("Mi lehet más magyarázat", a) }
                }
            case .method:
                PCSheetPage("Hogyan számolok", onClose: { door = nil }) {
                    PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(obs.method, id: \.self) { m in
                                Text(m).font(PCFont.body).foregroundStyle(PC.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            case .missing:
                PCSheetPage("Hiányzó napok", onClose: { door = nil }) {
                    if let m = obs.missing { doorText(nil, m) }
                }
            }
        }
    }

    private func doorText(_ label: String?, _ text: String) -> some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 10) {
                if let label {
                    Text(label).font(PCFont.bodyStrong).foregroundStyle(hue.text).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                Text(text).font(PCFont.body).foregroundStyle(PC.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: What an „Igaz" changes, and the answer, where the evidence is

    private static let choices: [(String, AHetedVerdict)] = [("Igaz", .yes), ("Figyeljük", .watch), ("Nem rólam szól", .no)]

    /// What the server does with a confirmed pattern, the same for every one: it becomes a fact about him that the chat,
    /// the weekly suggestions and the reviews read. No promise beyond that.
    private static let ifTrue = "Megjegyzem rólad, és számolok vele, amikor beszélgetünk, és amikor heti javaslatot adok."

    /// Why there is nothing to answer, or `nil` while the answers are open.
    private var shut: String? {
        if canAnswer || store.verdicts[ask.id] != nil { return nil }
        if offline { return "Nincs kapcsolat. Ha újra lesz, itt válaszolhatsz." }
        return "Ezt a hetet már lezártad, itt nem tudsz válaszolni."
    }
    private var closed: Bool { shut != nil }

    @ViewBuilder private var decision: some View {
        if let shut {
            VStack(alignment: .leading, spacing: 12) {
                Text(shut).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                // the failed state has its own
                if offline && phase != .failed { again }
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                if store.verdicts[ask.id] == nil, trialWeeks == nil { PCAtlasNote(title: "Ha igaznak jelölöd", text: Self.ifTrue) }
                if !pinned { answers }
            }
        }
    }

    /// The three answers, or the one he gave with its undo.
    @ViewBuilder private var answers: some View {
        if let v = store.verdicts[ask.id] {
            PAHetedStamp(verdict: v, kind: ask.kind, canUndo: store.pending.contains(ask.id),
                         watchText: trialWeeks.map { HangjaSpike.stamp(ask.id, weeks: $0) }) { spike.trials[ask.id] = nil; onUndo() }
        } else if let w = trialWeeks {   // the still of a running trial (`-pTrial running`)
            PAHetedStamp(verdict: .watch, kind: ask.kind, canUndo: true, watchText: HangjaSpike.stamp(ask.id, weeks: w)) { spike.trials[ask.id] = nil }
        } else {
            PAHetedChoices { ForEach(Self.choices, id: \.0) { c in choice(c) } }
        }
    }

    /// The answers on the weekly page's own floating plate.
    private var dock: some View {
        answers
            .padding(10)
            .background { PCRaised(radius: PC.tileRadius, floating: true) }
            .padding(.horizontal, PC.margin - 8).padding(.bottom, 8)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Igaz ez rád?")
    }

    private func choice(_ c: (String, AHetedVerdict)) -> some View {
        PAHetedChoicePill(title: c.0, primary: c.1 == .yes) { if c.1 == .watch { trialOpen = true } else { onAnswer(c.1) } }
    }
}

/// One answer of an „Igaz ez rád?" card: a raised pill, „Igaz" / „Igen" filled. The card and the pattern's own page
/// wear the same one.
struct PAHetedChoicePill: View {
    let title: String
    let primary: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // one line at its own width, so a row knows when to stack; at the accessibility sizes one word may be wider
        // than the phone and would push the whole page out, so there the words wrap
        let large = typeSize.isAccessibilitySize
        Button(action: action) {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold)).multilineTextAlignment(.center)
                .lineLimit(large ? nil : 1).fixedSize(horizontal: !large, vertical: true)
                .foregroundStyle(primary ? PC.onAction : PC.actionText)
                .padding(.horizontal, 12).padding(.vertical, large ? 8 : 0).frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    if primary {
                        Capsule().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                    } else {
                        PCRaised(radius: 22)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress(primary ? .primary : .tap))
    }
}

/// The answers side by side while they fit, else under each other; always under each other at the accessibility sizes.
struct PAHetedChoices<Pills: View>: View {
    @ViewBuilder let pills: Pills
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 8) { pills }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { pills }
                VStack(spacing: 8) { pills }
            }
        }
    }
}
