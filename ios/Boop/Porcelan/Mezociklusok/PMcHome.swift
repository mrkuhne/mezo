import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — Mezociklusaim, the home of the blocks (`MezoHomePage`'s new face): where the block stands and the one
// next step, the weeks with the picked one in words, the week's proposal when there is one, and the few things he can do.
// Starting, restarting and closing belong to the Rutin; they show here only while the Rutin is off, as in the old look.

extension MezoHomePage {
    var porcelainFace: some View {
        PMcPage(onBack: onBack) {
            PCRoundButton("square.stack.fill", label: "Könyvtár és új mezociklus", size: 44) { library = true }
        } content: {
            pNotes
            switch model.phase {
            case .loading where model.groups.isEmpty:
                PMcLoading()
            case .failed(let e):
                PAloldalRetry(text: MezociklusokModel.message(e)) { Task { await model.load() } }
            default:
                if let c = current {
                    pLead(c)
                    pWeeks(c)
                    if case .running = state, let weekReview {
                        WeekReviewEntrance(model: weekReview, hue: hue) { reviewOpen = true }
                    }
                    pActions(c)
                } else {
                    pEmpty
                }
            }
        } foot: {
            EmptyView()
        }
        .task(id: model.groups.running?.id) { await loadWeekReview() }
        .navigationDestination(isPresented: $reviewOpen) {
            if let weekReview {
                WeekReviewDeck(model: weekReview) { reviewOpen = false; Task { await weekReview.load(); await model.load(); onChanged() } }
                    .vkPage()
            }
        }
    }

    private func loadWeekReview() async {
        guard case .running = state else { return }
        if weekReview == nil { weekReview = WeekReviewModel(client: plan) }
        await weekReview?.load()
    }

    @ViewBuilder private var pNotes: some View {
        if let age = model.ageText {
            PMcNote(text: "Most nem érem el a szervert, ez \(age). Net nélkül csak nézni tudod.")
        }
        if let err = model.lastError { PMcNote(text: err, problem: true) }
    }

    // MARK: lead

    private func pLead(_ c: MezoCard) -> some View {
        PCSceneCard(hue: PMc.hue, scene: pScene, object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 178) {
            VStack(alignment: .leading, spacing: 10) {
                Text(PMc.title(c.title)).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(pStanding(c)).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } foot: {
            pMainAction(c)
        }
    }

    private var pScene: String {
        switch state {
        case .running: "tervez"
        case .paused: "szunet"
        case .plannedOnly: "naptar"
        case .empty: "tervez"
        }
    }

    private func pStanding(_ c: MezoCard) -> String {
        let now = max(1, currentWeek(c))
        switch state {
        case .running: return "A \(now). hétben jársz \(mezoOf(max(1, c.weeks)))."
        case .paused(_, let days):
            let since = days == 0 ? "Ma állítottad meg" : "\(mezoPausedAgo(days)) szünetel".capitalizedFirst
            return "\(since), a \(now). hétnél. Ott folytatod, ahol abbahagytad."
        case .plannedOnly:
            let n = mezoDaysUntil(c.startDate, today: today)
            return n == 0 ? "Ma indul." : "\(n) nap múlva indul: \(PMc.date(c.startDate))."
        case .empty: return ""
        }
    }

    @ViewBuilder private func pMainAction(_ c: MezoCard) -> some View {
        Group {
            switch state {
            case .running:
                // the open weekly proposal is the page's main step; then editing steps back
                PKozbenButton(title: openingEditor ? "Nyitom…" : "Szerkesztés", symbol: "slider.horizontal.3",
                              primary: weekReview?.review?.isOpen != true) { openEditor(c) }
                    .disabled(locked || openingEditor)
            case .paused:
                PKozbenButton(title: "Folytatás", symbol: "play.fill") { askResume(c) }.disabled(locked)
            case .plannedOnly:
                PKozbenButton(title: "Megnézem") { open = c }
            case .empty:
                EmptyView()
            }
        }
        .opacity(locked && c.kind != .planned ? 0.5 : 1)
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    // MARK: weeks

    private func pWeeks(_ c: MezoCard) -> some View {
        let now = currentWeek(c)
        let picked = min(max(1, pickedWeek ?? max(1, now)), max(1, c.weeks))
        return VStack(alignment: .leading, spacing: PC.gap) {
            HStack {
                PCGroupHead("A hetek")
                PCRoundButton("info", label: "Mit jelentenek a hetek", size: 36) { stat = pStat }
            }
            .padding(.horizontal, 4)
            PCTile {
                VStack(alignment: .leading, spacing: 16) {
                    PMcWeekBars(card: c, now: now, picked: picked) { w in withAnimation(.snappy) { pickedWeek = w } }
                    PCRule(inset: 0)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(pWeekTitle(c, picked, now: now)).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(pWeekLine(c, picked, now: now)).font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var pStat: MezoStat {
        switch state {
        case .paused: .szunet
        case .plannedOnly: .indul
        default: .eddig
        }
    }

    private func pWeekTitle(_ c: MezoCard, _ w: Int, now: Int) -> String {
        let light = PMc.isLight(c, w)
        if c.kind != .planned, w == now { return c.kind == .paused ? "\(w). hét, itt állt meg" : light ? "\(w). hét, most, könnyítő" : "\(w). hét, most" }
        if c.kind != .planned, w < now { return "\(w). hét, kész" }
        return light ? "\(w). hét, könnyítő" : "\(w). hét"
    }

    /// The picked week in words: how it loads, then its days and exercises.
    private func pWeekLine(_ c: MezoCard, _ w: Int, now: Int) -> String {
        let phase = c.phases.indices.contains(w - 1) ? c.phases[w - 1] : ""
        let load: String = if PMc.isLight(c, w) { "Harminc százalékkal kevesebb terhelés, ugyanazok a gyakorlatok: pihennek az izmaid." }
            else { switch phase {
                case "Alap": "Alapozó hét."
                case "Építés": "Építő hét, nő a terhelés."
                case "Csúcs": "Csúcshét, ez a legnagyobb terhelés."
                default: ""
            } }
        let training = PMc.training(c)
        let exercises = training.reduce(0) { $0 + $1.exerciseCount }
        let days = training.isEmpty ? "" : "\(training.count) edzés, \(exercises) gyakorlat: \(PMc.list(training.map { PMc.day($0.name).lowercased() }))."
        return [load, days].filter { !$0.isEmpty }.joined(separator: " ")
    }

    // MARK: actions

    @ViewBuilder private func pActions(_ c: MezoCard) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCTray {
                switch state {
                case .running:
                    PMcRow(symbol: "pause.fill", title: "Szünet", line: "A heted megáll, és ott folytatod, ahol abbahagytad.") { pause(c) }
                    PCRule()
                    PMcRow(symbol: "square.and.arrow.down", title: "Mentés sablonba", line: "A mostani állapot kerül a sablonba.") { saveRunning = c }
                    if !RutinFeature.enabled { pRestartClose(c) }
                case .paused:
                    PMcRow(symbol: "slider.horizontal.3", title: "Szerkesztés", line: "Szünet alatt is átírhatod.") { openEditor(c) }
                    if !RutinFeature.enabled { pRestartClose(c) }
                case .plannedOnly:
                    if !RutinFeature.enabled {
                        PMcRow(symbol: "play.fill", title: "Indítás ma", line: "Nem várja meg a kezdőnapot.") { askStart(c) }
                        PCRule()
                    }
                    PMcRow(symbol: "slider.horizontal.3", title: "Szerkesztés", line: "Indulás előtt még átírhatod.") { openEditor(c) }
                case .empty:
                    EmptyView()
                }
                if !RutinFeature.enabled {
                    PCRule()
                    PMcRow(symbol: "trash", title: "Törlés", line: c.kind == .planned ? "A tervezett mezociklus eltűnik."
                           : "A terv eltűnik, az edzéseid megmaradnak.", destructive: true) { deleting = MezoDeleteRequest(card: c) }
                }
            }
            .disabled(locked)
            if RutinFeature.enabled {
                PMcNote(text: "A blokk a Rutinnal indul és ér véget: indítani, lezárni vagy újat kezdeni a Ma oldal Rutin-kártyáján tudsz.")
            }
        }
    }

    @ViewBuilder private func pRestartClose(_ c: MezoCard) -> some View {
        PCRule()
        PMcRow(symbol: "arrow.counterclockwise", title: "Újraindítás", line: "Ma, az 1. héttől.") { sheet = .restart(c) }
        PCRule()
        PMcRow(symbol: "flag.checkered", title: "Lezárás", line: "Zárójelentéssel.") { sheet = .close(c) }
    }

    // MARK: no block

    @ViewBuilder private var pEmpty: some View {
        let viaRutin = RutinFeature.enabled && rutin != nil
        PCSceneCard(hue: PMc.hue, scene: "tervez", object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 178) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Nincs futó mezociklusod").font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(viaRutin ? "Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben." : "Semmi nem indul el, amíg meg nem nézted.")
                    .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } foot: {
            if viaRutin, let rutin {
                PKozbenButton(title: "Rutin építése", symbol: "plus") { rutinLaunch = rutin.startLaunch() }
            } else if canCreate {
                PKozbenButton(title: "Atlas javasol egyet", symbol: "sparkles") { onNewBlock() }
            }
        }
        if !viaRutin {
            PCTray {
                PMcRow(symbol: "square.stack.fill", title: "Sablonból", line: "\(model.groups.templates.count) sablon", opens: true) { picker = .templates }
                PCRule()
                PMcRow(symbol: "clock.arrow.circlepath", title: "Korábbiból", line: "\(model.groups.closed.count) lezárt", opens: true) { picker = .closed }
                if canCreate {
                    PCRule()
                    PMcRow(symbol: "calendar", title: "Éves terv", line: "A mezociklusok sorrendje az évben.", opens: true) { onYear() }
                }
            }
        }
    }
}
