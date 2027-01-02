import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the pages behind the Edzés tab's cards (spec §5.4–5.6): Terhelés, Izmok és pihenés, Előzmények.

// MARK: - Terhelés

struct PTerhelesPage: View {
    /// nil = not read yet.
    let load: SportLoad?
    /// This week's hours, gym and sport.
    let totals: SportWeekTotals?
    /// Atlas's sentence on the week.
    let sentence: String?
    var why: (() -> Void)?
    var offline = false
    var failed = false
    /// The list of earlier sessions; its only door (owner, OK 2: no button for it on the Edzés tab).
    let history: () -> Void
    let back: () -> Void
    var retry: () -> Void = {}

    var body: some View {
        PMcPage(title: "Terhelés", onBack: back) { EmptyView() } content: {
            if offline, load != nil { PSportOffline(text: "Nincs net, a legutóbb látott számokat mutatom.") }
            if let load {
                if load.weeks.isEmpty {
                    PCTile(padding: PCCalm.padding) {
                        Text("Az első rögzített edzésed vagy sportod után itt látod, hogyan alakul a terhelésed hétről hétre.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    chart(load)
                    week(load)
                    if let sentence { HetUzenet(text: sentence, why: why) }
                    earlier
                }
            } else if failed || offline {
                PSportProblem(title: "A terhelésedet most nem érem el", text: hetNoData(offline), retry: retry)
                earlier
            } else {
                PCBone(height: 300, radius: PC.tileRadius).pcWide()
                PCBone(height: 170, radius: PC.tileRadius).pcWide()
            }
        } foot: { EmptyView() }
    }

    private var earlier: some View {
        PCQuietButton(title: "Korábbi alkalmak", symbol: "clock.arrow.circlepath", chevron: true, action: history)
            .accessibilityHint("Minden edzésed és sportod, hetenként")
    }

    private func chart(_ load: SportLoad) -> some View {
        PCTile(padding: PCCalm.padding) {
            VStack(alignment: .leading, spacing: 18) {
                PCCardHead(fallback: "bolt.fill", hue: PEdzes.gym, name: "Az elmúlt hat hét",
                           about: "Minél magasabb az oszlop, annál többet kapott a tested azon a héten.", end: .none)
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(sportLoadBars(load)) { w in
                        VStack(spacing: 8) {
                            VStack(spacing: 3) {
                                if w.sport + w.gym > 0 {
                                    Text("\(w.sport + w.gym)").font(.system(.footnote, design: .rounded).weight(w.current ? .bold : .medium)).monospacedDigit()
                                        .foregroundStyle(w.current ? PC.ink : PC.ink2).lineLimit(1).minimumScaleFactor(0.5).padding(.bottom, 3)
                                }
                                if w.sport > 0 { RoundedRectangle(cornerRadius: 7).fill(PEdzes.sport.strong).frame(height: max(4, CGFloat(w.sportShare) * 150)) }
                                if w.gym > 0 { RoundedRectangle(cornerRadius: 7).fill(PEdzes.gym.strong).frame(height: max(4, CGFloat(w.gymShare) * 150)) }
                            }
                            .frame(height: 184, alignment: .bottom)
                            Text(w.current ? "most" : w.label).font(.system(.footnote, design: .rounded).weight(w.current ? .bold : .regular))
                                .foregroundStyle(w.current ? PC.ink : PC.ink2).lineLimit(1).minimumScaleFactor(0.5)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .accessibilityElement(children: .ignore).accessibilityLabel(sportLoadSummary(load))
                HetKulcs()
                if let note = sportLoadUnknownNote(load) {
                    Text(note).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func week(_ load: SportLoad) -> some View {
        let now = load.weeks.last
        return PCCalmCard("Ez a hét", icon: "calendar", hue: PEdzes.gym) {
            line("Kondi", gym: true, minutes: totals?.gymMinutes, load: now?.gymLoad)
            PCRule(inset: PCCalm.rowInset)
            line("Sport", gym: false, minutes: totals?.sportMinutes, load: now?.sportLoad)
            if let all = totals?.movementMinutes {
                PCRule(inset: PCCalm.rowInset)
                HetSor(name: "Összes mozgás", value: hetLength(all))
            }
        }
    }

    private func line(_ name: String, gym: Bool, minutes: Int?, load: Int?) -> some View {
        HetSor(name: name, value: [minutes.map(hetLength), load.flatMap { $0 == 0 && (minutes ?? 0) > 0 ? nil : "\($0) pont" }].compactMap { $0 }.joined(separator: " · "))
    }
}

/// Which colour is which, once per page.
struct HetKulcs: View {
    var body: some View {
        HStack(spacing: 18) {
            one(PEdzes.gym, "kondi"); one(PEdzes.sport, "sport")
        }
        .accessibilityHidden(true)
    }
    private func one(_ h: PCHue, _ t: String) -> some View {
        HStack(spacing: 7) {
            Circle().fill(h.strong).frame(width: 10, height: 10)
            Text(t).font(PCFont.body).foregroundStyle(PC.ink2)
        }
    }
}

// MARK: - Izmok és pihenés

struct PIzmokPage: View {
    let bodyWeek: SportBodyWeek?
    let shoulder: SportShoulder?
    let gaps: SportGaps?
    let week: SportOverview?
    var offline = false
    var failed = false
    let why: (SportWhy) -> Void
    let back: () -> Void
    var retry: () -> Void = {}

    var body: some View {
        PMcPage(title: "Izmok és pihenés", short: "Izmok", onBack: back) { EmptyView() } content: {
            if bodyWeek == nil && shoulder == nil && gaps == nil {
                if failed || offline {
                    PSportProblem(title: "Most nem érem el", text: hetNoData(offline), retry: retry)
                } else {
                    PCBone(height: 380, radius: PC.tileRadius).pcWide()
                    PCBone(height: 200, radius: PC.tileRadius).pcWide()
                }
            } else {
                PSportTest(body: bodyWeek, shoulder: shoulder, gaps: gaps, week: week, offline: offline, head: false, why: why)
            }
        } foot: { EmptyView() }
    }
}

// MARK: - Előzmények

/// A week of the history with what was done in it.
struct HetElozmeny: Equatable, Identifiable {
    var weekStart: String
    var title: String
    var items: [HetAlkalom]
    var id: String { weekStart }
    func shown(_ f: HetSzuro) -> [HetAlkalom] { items.filter { f == .all || $0.gym == (f == .gym) } }
}

enum HetSzuro: String, CaseIterable { case all = "Minden", gym = "Kondi", sport = "Sport" }

struct PElozmenyekPage: View {
    /// nil = not read yet.
    let weeks: [HetElozmeny]?
    /// Written on the phone, not yet sent.
    var waiting: [HetAlkalom] = []
    var hasOlder = false
    var offline = false
    var failed = false
    let today: String
    let open: (HetAlkalom) -> Void
    let back: () -> Void
    var older: () async throws -> Void = {}
    var retry: () -> Void = {}
    @State private var filter: HetSzuro = .all
    @State private var reading = false
    @State private var olderProblem: String?

    var body: some View {
        PMcPage(title: "Korábbi alkalmak", onBack: back) { EmptyView() } content: {
            if offline, weeks != nil { PSportOffline(text: "Nincs net, a legutóbb látott listát mutatom.") }
            if let weeks {
                if weeks.allSatisfy(\.items.isEmpty) && waiting.isEmpty && !hasOlder {
                    PCTile(padding: PCCalm.padding) {
                        Text("Amit edzel vagy sportolsz, ide gyűlik, hetenként.").font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    NKFlowRow {
                        ForEach(HetSzuro.allCases, id: \.self) { f in
                            PCChip(f.rawValue, selected: f == filter) { filter = f }
                        }
                    }
                    if !waiting.isEmpty, filter != .gym { group("Küldésre vár", nil, waiting, opens: false) }
                    ForEach(weeks) { w in
                        let shown = w.shown(filter)
                        if !shown.isEmpty { group(w.title, summary(shown), shown, opens: true) }
                    }
                    if weeks.allSatisfy({ $0.shown(filter).isEmpty }), waiting.isEmpty || filter == .gym {
                        Text(hasOlder ? "Az utóbbi hetekben nem volt ilyen." : "Még nem volt ilyen.").font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                    if hasOlder {
                        PCQuietButton(title: reading ? "Töltöm…" : "Régebbiek", symbol: "chevron.down") { Task { await readOlder() } }
                            .disabled(reading || offline).opacity(reading || offline ? 0.45 : 1)
                        if let olderProblem {
                            Text(olderProblem).font(PCFont.body).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else if failed || offline {
                PSportProblem(title: "Az előzményeidet most nem érem el", text: hetNoData(offline), retry: retry)
            } else {
                PCBone(height: 300, radius: PC.tileRadius).pcWide()
                PCBone(height: 300, radius: PC.tileRadius).pcWide()
            }
        } foot: { EmptyView() }
    }

    private func readOlder() async {
        guard !reading else { return }
        reading = true; olderProblem = nil
        defer { reading = false }
        do { try await older() } catch { olderProblem = "Most nem sikerült betölteni. Próbáld újra." }
    }

    private func summary(_ i: [HetAlkalom]) -> String {
        let known = i.compactMap(\.minutes)
        guard !known.isEmpty else { return "\(i.count) alkalom" }
        return "\(i.count) alkalom · \(known.count < i.count ? "legalább " : "")\(hetLength(known.reduce(0, +)))"
    }

    private func group(_ title: String, _ line: String?, _ items: [HetAlkalom], opens: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PCGroupHead(title, line: line)
            PCTray {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, a in
                    if i > 0 { PCRule(inset: 56) }
                    if opens {
                        Button { open(a) } label: { row(a, opens: true) }.buttonStyle(PCPress())
                            .accessibilityElement(children: .ignore).accessibilityLabel(spoken(a))
                            .accessibilityHint("Megnyitja az alkalmat").accessibilityAddTraits(.isButton)
                    } else {
                        row(a, opens: false).accessibilityElement(children: .ignore).accessibilityLabel(spoken(a) + ", küldésre vár")
                    }
                }
            }
        }
    }

    private func facts(_ a: HetAlkalom) -> String {
        [a.rpe.map { "nehézsége \($0) / 10" }, a.load.map { "terhelése \($0) pont" }].compactMap { $0 }.joined(separator: " · ")
    }
    private func dayName(_ a: HetAlkalom) -> String { "\(sportLegacyWeekday(a.date).map { sportDayNames[$0] } ?? ""), \(hetMonthDay(a.date))" }
    private func dayShort(_ a: HetAlkalom) -> String? { sportLegacyWeekday(a.date).map { sportDayNames[$0] } }
    private func spoken(_ a: HetAlkalom) -> String { [a.name, dayName(a), a.minutes.map(hetSpan), facts(a).isEmpty ? nil : facts(a), a.note].compactMap { $0 }.joined(separator: ", ") }

    private func row(_ a: HetAlkalom, opens: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            PCLeadIcon(fallback: a.symbol, hue: a.hue, size: 24).padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(a.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text([dayShort(a), a.minutes.map(hetSpan)].compactMap { $0 }.joined(separator: " · ")).font(PCFont.body).foregroundStyle(PC.ink2)
                if !facts(a).isEmpty { Text(facts(a)).font(PCFont.body).foregroundStyle(PC.ink2) }
                if let n = a.note { Text(n).font(PCFont.body).italic().foregroundStyle(PC.ink2).lineLimit(1) }
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if opens { PCQuietChevron().padding(.top, 4) }
        }
        .padding(.horizontal, 16).padding(.vertical, 14).contentShape(Rectangle())
    }
}
