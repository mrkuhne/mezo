import SwiftUI
import BoopCore
import BoopDesign

/// Which proposal *Minden hatása* shows.
struct KapDetailPick: Identifiable, Hashable { let id: String }

/// **Átrendezés** (B7 K3, `mezo-r36n9.17`; spike `KapAtrendezes`, screens 02–04): the week's load against what he
/// can carry, Boop's proposals with their cross-effects, and what was moved before. Every word and figure is the
/// server's (`GET /api/capacity/week`); nothing moves until he accepts, and the season plan never does.
///
/// Offline is an answer: the cached week shows with its age, an accept is queued (the same clientRef), and *Minden
/// hatása* opens from the cache. *Ha mindet jóváhagyod* is the server's `allEffects` (every open proposal applied
/// together by its engines — never a sum made here), shown from two open proposals. *Korábban áttettük* shows how each
/// move went (K4 outcome words, the weeks before from the server's history); *Ebből tanulok* only the patterns the
/// server shows (≥ 3 occurrences). *Megbeszélem Boop-pal* closes the page and opens the Boop place (the presenter's `ask`).
struct AtrendezesPage: View {
    let monday: String
    /// The page it came from („Ma", „Évad").
    var crumb = "Ma"
    let close: @MainActor @Sendable () -> Void
    /// *Megbeszélem Boop-pal*: the presenter closes the page and opens Boop (nil = no such action here).
    var ask: (@MainActor @Sendable () -> Void)? = nil

    @Environment(KapacitasStore.self) private var store: KapacitasStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Page-level presentation (boop-ios.md §9).
    @State private var detail: KapDetailPick?

    var body: some View {
        let week = store?.weeks[monday]
        let open = store?.openCount(monday: monday) ?? 0
        let head = week.map { kapacitasHead($0, open: open) } ?? (title: "Átrendezés", sentence: "")
        NKAreaSubPage(hue: kapacitasHue, crumb: crumb, eyebrow: "Átrendezés · \(kapacitasWeekLabel(monday: monday))",
                      title: head.title, sentence: head.sentence, onBack: close) {
            if let store, let week {
                content(week, store: store, open: open)
            } else if let problem = store?.weekProblem[monday] {
                NKBare("A heted", hue: kapacitasHue, glyph: "chart-deep",
                       state: .failed(problem == .offline ? "Most nincs net, és ezt a hetet még nem láttam."
                                      : "Most nem érem el a heted.", { Task { await store?.loadWeek(monday: monday) } })) {
                    EmptyView()
                }
            } else {
                NKBare("A heted", hue: kapacitasHue, glyph: "chart-deep", state: .loading) { EmptyView() }
            }
        }
        .task(id: monday) { await store?.loadWeek(monday: monday) }
        .onDisappear { if detail == nil { store?.notice = nil } }
        .navigationDestination(item: $detail) { pick in
            MindenHatasaPage(proposalId: pick.id, monday: monday, close: { detail = nil })
                .environment(store)
                .vkPage()
        }
        .onAppear {
            #if DEBUG
            // Simulator review: `-kapOpen hatas` opens the first proposal's Minden hatása.
            if UserDefaults.standard.string(forKey: "kapOpen") == "hatas" {
                Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    if let id = store?.weeks[monday]?.proposals.first(where: { $0.status == "open" })?.id { detail = KapDetailPick(id: id) }
                }
            }
            #endif
        }
    }

    @ViewBuilder
    private func content(_ week: KapacitasWeek, store: KapacitasStore, open: Int) -> some View {
        let cards = kapProposalCards(week, store: store)
        NKBare("A heted", hue: kapacitasHue, glyph: "chart-deep", trailing: "teher és bírás") {
            KapWeekStrip(week: week)
            if let note = dayNote(week) {
                Text(note).nkFont(13).foregroundStyle(VK.fg.opacity(0.6)).fixedSize(horizontal: false, vertical: true)
            }
            if week.days.contains(where: { !$0.calendarKnown }) {
                Text("A naptáradat nem látom, ezért most csak a tested jelei számítanak.")
                    .nkFont(12.5).foregroundStyle(VK.fg.opacity(0.5)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .nkStale(store.weekAgeText(monday).map { NKStale(age: $0) })
        if let notice = store.notice {
            Text(notice).nkFont(13).foregroundStyle(VK.fg.opacity(0.7))
                .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
        }
        KapProposalList(week: week, monday: monday, store: store, more: { detail = KapDetailPick(id: $0) })
        if let all = week.allEffects, !all.isEmpty {
            NKBare("Ha mindet jóváhagyod", hue: kapacitasHue, glyph: "link-deep") {
                NKCompareColumns(leftTitle: "Most", rightTitle: "Utána", lines: all.map {
                    NKCompareLine(label: $0.label, left: $0.before, right: $0.after, favours: $0.favours)
                }, hue: kapacitasHue)
            }
        }
        let history = kapacitasHistory(week, shown: Set(cards.map(\.id)))
        if !history.isEmpty {
            NKBare("Korábban áttettük", hue: kapacitasHue, glyph: "repeat-deep", trailing: "és hogyan sült el") {
                NKRowList(history.map { h in
                    NKAreaRow(id: h.id, glyph: h.glyph, title: h.title, sub: h.sub, value: h.value,
                              valueSub: h.valueSub ?? "",
                              state: h.state == "done" ? .done : h.state == "gone" ? .skipped : .normal)
                }, hue: kapacitasHue)
            }
        }
        if !week.patterns.isEmpty {
            NKBare("Ebből tanulok", hue: kapacitasHue, glyph: "spark-deep") {
                NKList(kapacitasPatternRows(week.patterns), hue: kapacitasHue)
            }
        } else if let line = kapacitasPatternsWaitLine(week) {
            // the block keeps its place while there is nothing to show: what it has of what it needs (mezo-r36n9.526)
            NKBare("Ebből tanulok", hue: kapacitasHue, glyph: "spark-deep") { NKNote(line, hue: kapacitasHue) }
        }
        NKActions([NKAction(glyph: "repeat-deep", title: "Kérek más javaslatot", primary: true,
                            action: { Task { await store.regenerate(monday: monday) } })]
                  + (ask.map { [NKAction(glyph: "chat-ink", title: "Megbeszélem Boop-pal", action: $0)] } ?? []),
                  hue: kapacitasHue)
    }

    /// Under the strip: the hardest day's first „why" line, when one of its proposals carries it.
    private func dayNote(_ week: KapacitasWeek) -> String? {
        guard let i = kapacitasHardestDay(week), ["szoros", "tulSok"].contains(week.days[i].verdict) else { return nil }
        let day = week.days[i].date
        return week.proposals.first { $0.status == "open" && $0.day == day }?.why.first
    }
}
