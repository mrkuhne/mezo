import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — one block looked at before anything happens (`MezoDetailPage`'s new face): what it is, its weeks, its
// days, what the muscles get. A closed one leads with how it went. The decision stays at the foot.

extension MezoDetailPage {
    var porcelainFace: some View {
        PMcPage(title: pKind, onBack: onBack) {
            PCRoundButton("ellipsis", label: "További lépések", size: 44) { menu = true }
        } content: {
            pLead
            if closed { pResult }
            if !card.loads.isEmpty {
                PZarasSection("A hetek", icon: "calendar", line: pWeeksLine) {
                    PMcWeekBars(card: card, now: pNow).padding(.vertical, PC.tilePadding)
                }
            }
            if !shown.days.isEmpty {
                PZarasSection(card.weekDays.isEmpty ? "A hét napjai" : "Napok", icon: "dumbbell.fill") {
                    if let week = pShownWeek {
                        PBlokkWeekSwitch(current: card.currentLetter, week: Binding(get: { week }, set: { pickedWeek = $0 }))
                            .padding(.top, 14).padding(.horizontal, -6)
                    }
                    ForEach(Array(shown.days.enumerated()), id: \.offset) { i, d in
                        if i > 0 { PCRule(inset: 0) }
                        pDay(d)
                    }
                }
            }
            if !shown.heat.isEmpty {
                PZarasSection("Mit kapnak az izmok", icon: "figure.stand", line: "Ennyi sorozatot \(pShownWeek.map { "\($0.the)\u{00A0}héten" } ?? "egy héten"), a legtöbbet dolgozó izmokkal az élen.") {
                    PZarasMuscles(heat: mezoHeat(shown), rows: PMc.weeklySets(shown).map { .init(name: $0.name, value: "\($0.sets)", level: $0.level) })
                }
            }
        } foot: {
            pFoot
        }
    }

    private var pKind: String {
        switch card.kind {
        case .running, .paused: "Mezociklus"
        case .planned: "Tervezett mezociklus"
        case .closed: "Lezárt mezociklus"
        case .template: "Sablon"
        }
    }

    /// The week the days and the muscles show; nil in a one-week block.
    private var pShownWeek: BlockWeek? { card.weekDays.isEmpty ? nil : (pickedWeek ?? card.currentLetter ?? .a) }
    private var shown: MezoCard { card.only(pShownWeek) }

    private var pNow: Int { PMcWords.now(card, report: report) }

    // MARK: lead

    private var pLead: some View {
        PCSceneCard(hue: PMc.hue, scene: closed ? "kesz" : card.kind == .paused ? "szunet" : card.kind == .planned ? "naptar" : "tervez",
                    object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 190) {
            VStack(alignment: .leading, spacing: 10) {
                Text(PMc.title(card.title)).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(pSentence).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if card.kind != .planned || model.groups.running?.kind == .paused, !card.dateText.isEmpty {
                    Text(card.dateText).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var pSentence: String {
        let training = PMc.training(card), days = training.count
        let per = days == 0 ? 0 : Int((Double(training.reduce(0) { $0 + $1.exerciseCount }) / Double(days)).rounded())
        let size = days == 0 ? "\(card.weeks)\u{00A0}hét." : "\(card.weeks)\u{00A0}hét\(card.weekDays.isEmpty ? "" : ", váltott hetekkel"), hetente \(days)\u{00A0}edzés" + (per > 0 ? ", alkalmanként \(per)\u{00A0}gyakorlat." : ".")
        switch card.kind {
        case .running: return "\(PMcWords.theWeek(card.currentWeek).capitalizedFirst) hétben jársz. \(size)"
        case .paused: return "Szünetel \(PMcWords.theWeek(card.pausedWeek ?? card.currentWeek)) hétnél. \(size)"
        case .planned:
            if model.groups.running?.kind == .paused { return "A szünetelő mezociklusra vár. \(size)" }
            return card.startDate == nil ? size : "\(PMc.date(card.startDate).capitalizedFirst) indul. \(size)"
        case .closed, .template: return size
        }
    }

    private var pWeeksLine: String? {
        let grows = "\(card.letter(of: 1) == nil ? "Hétről hétre" : "Kéthetente") nő a terhelés"
        guard let i = card.phases.lastIndex(of: "Pihenőhét") else { return grows + "." }
        return "\(grows), \(PMcWords.theWeek(i + 1))\u{00A0}hét könnyítő."
    }

    // MARK: the closed run's result

    private var pDone: String {
        guard let a = report?.adherence, let done = a.completedSessions, let planned = a.plannedSessions else { return "Nézd meg, hogy ment" }
        return "\(done) edzés kész \(mezoOf(planned))"
    }

    private var pBest: String {
        let medals = report?.records?.medalCount ?? 0
        let top = report?.strength?.compactMap { s in s.deltaKg.map { (s.exerciseName, $0) } }.max { $0.1 < $1.1 }
        return [medals > 0 ? "\(medals) új rekord." : nil, top.flatMap { $0.1 > 0 ? "Legtöbbet javult: \($0.0), \(PMc.delta($0.1))." : nil }]
            .compactMap { $0 }.joined(separator: " ")
    }

    @ViewBuilder private var pResult: some View {
        let tile = PCTile {
            PMcBesideOrBelow {
                PCDial(value: card.adherence.map { $0 * 100 }, hue: PMc.hue, size: 104,
                       valueText: card.adherence.map { "\(Int(($0 * 100).rounded())) %" }, accessibilityName: "Teljesítve")
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(pDone).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    if !pBest.isEmpty {
                        Text(pBest).font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if card.hasReport { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3) }
            }
        }
        if card.hasReport, card.blockId != nil {
            Button { showReport = true } label: { tile }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Zárójelentés: \(pDone). \(pBest)" + (card.adherence.map { ", \(Int(($0 * 100).rounded())) százalék teljesítve" } ?? ""))
                .accessibilityAddTraits(.isButton)
        } else if card.adherence != nil {
            tile.accessibilityElement(children: .combine)
        }
    }

    // MARK: days

    private func pDay(_ d: MezoDayPeek) -> some View {
        PMcNameAndCount {
            VStack(alignment: .leading, spacing: 2) {
                Text(PMc.day(d.name)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(d.focus.isEmpty ? (d.exerciseCount > 0 ? "Edzésnap" : "Pihenőnap") : d.focus).font(PCFont.body).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } count: {
            if d.exerciseCount > 0 {
                Text("\(d.exerciseCount) gyakorlat").font(PCFont.body).monospacedDigit().foregroundStyle(PC.ink2).fixedSize()
            }
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: foot

    private var pFoot: some View {
        PMcFoot {
            if let error = model.lastError { PMcFootNote(text: error, problem: true) }
            else if model.offline { PMcFootNote(text: "Net kell hozzá, most csak nézni tudod.") }
            else if let waitsForMonday { PMcFootNote(text: waitsForMonday) }
            // „Szerkesztés" broke inside the word beside the other button at the largest sizes.
            if typeSize.isAccessibilitySize { VStack(spacing: 10) { pButtons } } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { pButtons }
                    VStack(spacing: 10) { pButtons }
                }
            }
        }
    }

    @ViewBuilder private var pButtons: some View {
        let still = model.busy || model.offline
        if card.kind != .running, card.kind != .paused, waitsForMonday == nil {
            PKozbenButton(title: model.busy ? "Pillanat…" : primaryTitle) { confirmStart = true }
                .disabled(still).opacity(still ? 0.5 : 1)
        }
        // a closed run's report opens from its result card
        if !closed {
            PKozbenButton(title: openingEditor ? "Nyitom…" : "Szerkesztés", primary: false) { openEditor() }
                .disabled(still || openingEditor).opacity(still ? 0.5 : 1)
        }
    }

    // MARK: menu

    var porcelainMenu: some View {
        PCSheetPage(card.title, onClose: { menu = false }) {
            PCTray {
                if closed {
                    PMcRow(symbol: "slider.horizontal.3", title: "Szerkesztés", line: "A sablonját szerkeszted, ez a futam nem változik.") {
                        menu = false
                        Task { try? await Task.sleep(for: .milliseconds(450)); openEditor() }
                    }
                    PCRule()
                }
                PMcRow(symbol: "trash", title: "Törlés", line: deleteSub + ".", destructive: true) {
                    menu = false
                    Task { try? await Task.sleep(for: .milliseconds(450)); deleting = MezoDeleteRequest(card: card) }
                }
            }
            .disabled(model.busy || model.offline)
        } foot: { EmptyView() }
        .environment(\.pcSkin, .edzes)
        .pmcShortSheet(closed ? 290 : 210)
    }
}
