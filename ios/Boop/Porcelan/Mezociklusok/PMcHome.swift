import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — Mezociklusaim, the home of the blocks (`MezoHomePage`'s new face): where the block stands and the one
// next step, the weeks with the picked one in words, the week's proposal when there is one, and the few things he can do.
// Starting, restarting and closing belong to the Rutin; they show here only while the Rutin is off, as in the old look.

/// Where the week's proposal stands on the home: the rows wait for it a moment, a late one goes under them.
enum PMcReviewPlace { case waiting, above, below }

extension MezoHomePage {
    var porcelainFace: some View {
        PMcPage(onBack: onBack) {
            PCRoundButton("square.stack.fill", label: PMcWords.newBlockDoors(canCreate: canCreate, rutin: RutinFeature.enabled) ? "Könyvtár és új mezociklus" : "Sablonok és korábbiak", size: 44) { library = true }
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
                    switch pPlace {
                    case .waiting:
                        PCTile { PCBone(height: 120, radius: 14) }.accessibilityHidden(true)
                    case .above:
                        pReview
                        pActions(c)
                    case .below:
                        pActions(c)
                        pReview
                    }
                } else {
                    pEmpty
                }
            }
        } foot: {
            EmptyView()
        }
        .animation(reduceMotion ? nil : PCMotion.component, value: weekReview?.phase)
        .task(id: PMcWords.reviewKey(state)) { await loadWeekReview() }
        // a slow answer must not push the rows away under his finger: they stop waiting, and the card comes under them
        .task(id: PMcWords.reviewKey(state)) {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled, reviewPlace == .waiting { reviewPlace = .below }
        }
        // answered here or on its page: the plan itself changed, so the home and the Edzés tab read it again
        .onChange(of: weekReview?.review?.isOpen) { old, new in
            if old == true, new == false { Task { await model.load(); onChanged() } }
        }
        // by item, never `isPresented:`: on a page that was itself pushed by item, that form can start an endless layout
        // loop at the first opening when the phone is busy (measured, mezo-r36n9.421.60)
        .navigationDestination(item: $reviewRoute) { _ in
            if let weekReview {
                WeekReviewDeck(model: weekReview) { reviewRoute = nil }
                    .vkPage()
            }
        }
    }

    /// Runs at every arrival on the page. The one on show stays until the fresh one is here, so the card never blinks out.
    private func loadWeekReview() async {
        guard PMcWords.reviewKey(state) != nil else { weekReview = nil; reviewPlace = .waiting; return }
        let shown = weekReview, before = shown?.review
        reviewPlace = shown == nil ? .waiting : .above
        let fresh = WeekReviewModel(client: plan)
        await fresh.load()
        guard !Task.isCancelled else { return }
        if reviewPlace == .waiting { reviewPlace = .above }
        if let shown {
            // answered, being sent or open in front of him since: that is newer than this answer
            if reviewRoute != nil || shown.sending || shown.review != before { return }
            if case .failed = fresh.phase { return }
        }
        weekReview = fresh
    }

    /// Only a running block has a weekly proposal to wait for.
    private var pPlace: PMcReviewPlace { PMcWords.reviewKey(state) == nil ? .above : reviewPlace }

    @ViewBuilder private var pReview: some View {
        if case .running = state, let weekReview {
            WeekReviewEntrance(model: weekReview, hue: hue) { reviewRoute = PMcReviewRoute() }
                .transition(.opacity)
        }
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
                Text(PMcWords.standing(state, today: today)).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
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

    @ViewBuilder private func pMainAction(_ c: MezoCard) -> some View {
        Group {
            switch state {
            case .running:
                // the open weekly proposal is the page's main step, then editing steps back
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
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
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
                        Text(PMcWords.weekTitle(c, picked, now: now)).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(PMcWords.weekLine(c, picked)).font(PCFont.body).foregroundStyle(PC.ink2)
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

/// The weekly review's page over the block's home.
struct PMcReviewRoute: Hashable, Identifiable {
    let id = "week-review"
}
