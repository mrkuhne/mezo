import SwiftUI
import BoopCore
import BoopDesign

// The three own pages of the Szakértők area (owner round 2026-12-21: „mindegyiknek saját oldalán legyen kidolgozva a
// sok részletes információ"). Each: the canon's back page with its scene, one coloured lead, then its groups; every
// line in the same structure as the hero's cards — face and eyebrow, one sentence, one status line.

// MARK: - Kísérletek

/// The running experiment (what, why, the fourteen days, what it measures), else the waiting card with the data per
/// measure; then the closed ones with what they showed and what he decided.
struct PSzkExperimentsPage: View {
    let store: SzakertokStore
    let onClose: () -> Void
    @Environment(RitmusRouter.self) private var router: RitmusRouter?

    var body: some View {
        PSzBackPage(title: "Kísérletek", scene: "kiserlet", onClose: onClose) {
            if let page = store.page {
                let m = PSzkPageModel(page: page, todayCards: store.today?.cards ?? [])
                if let r = page.running {
                    running(r)
                } else if let c = m.statusCard {
                    PSzkCard(card: c, tint: .recovery, onCheckin: router.map { r in { r.open(.checkin) } })
                    if let s = c.dataStatus, !c.ready {
                        VStack(alignment: .leading, spacing: PC.gap) {
                            PCCalmCard("Mihez kell még adat", icon: "chart.bar.fill", hue: .recovery, pressed: true, inset: true) { PSzkDataBars(status: s) }
                        }
                    }
                } else {
                    PSzkCalm(headline: "Most nem fut kísérlet",
                             text: "Ha egy szakértő javasol egy kéthetes próbát, a Szakértők oldal tetején kérdezlek, és itt követed.")
                }
                VStack(alignment: .leading, spacing: PC.gap) {
                    if page.closed.isEmpty {
                        PSzkEmptyCard(name: "Korábbi kísérletek", icon: "clock.fill",
                                      headline: "Még nem zárult le kísérlet", text: "Ha egy próba véget ér, itt látod, mit mutatott.")
                    } else {
                        PCCalmCard("Korábbi kísérletek", icon: "clock.fill", hue: .recovery, pressed: true) {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(page.closed.enumerated()), id: \.element.id) { i, e in
                                    if i > 0 { PCRule() }
                                    closed(e).padding(16)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// The lead: whose, what, why, how far (the fourteen days), what it measures, where the day's question comes.
    private func running(_ e: SzExperimentData) -> some View {
        return PCTile(tint: .recovery, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                PSzkEyebrow(expert: e.expert, text: "Futó kísérlet · \(PSzk.name(e.expert))")
                Text(e.title).font(szPQuoteFont(e.title)).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let why = e.hypothesis {
                    Text(PSzk.voice(why)).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(PSzk.dayLine(e.dayIndex, of: e.totalDays)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    PSzkDayBeads(days: e.days, hue: .recovery)
                }
                if let metric = e.metricLabel { PSzkNote(symbol: "chart.line.uptrend.xyaxis", text: "Mérjük: \(metric)") }
                PSzkNote(symbol: "sun.horizon.fill", text: "A napi kérdést a Szakértők oldal tetején kapod.")
            }
        }
    }

    /// A closed experiment: whose, the title, what it showed in words, and what he decided.
    private func closed(_ e: SzExperimentData) -> some View {
        let kept = e.decision == "kept"
        return VStack(alignment: .leading, spacing: 8) {
            PSzkEyebrow(expert: e.expert, text: "\(PSzk.name(e.expert)) · \(e.totalDays) nap")
            Text(e.title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if let outcome = e.outcome {
                Text(PSzk.voice(outcome)).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
            Text(PSzk.compare(e.yesMean.map(szHours).flatMap { y in e.noMean.map { "\(y) vs \(szHours($0))" } },
                              metric: e.metricLabel))
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if e.decision != nil {
                HStack(spacing: 6) {
                    Image(systemName: kept ? "checkmark" : "xmark").font(.caption.weight(.bold)).accessibilityHidden(true)
                    Text(kept ? "Megtartottad" : "Elengedted").font(PCFont.bodyStrong)
                }
                .foregroundStyle(kept ? PC.better : PC.ink2)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(kept ? PC.better.opacity(0.14) : PCGlass.chip))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Jóslatok

/// The whole record in the lead („9 a 12-ből bejött"), the running predictions with when they turn out, the ones
/// that turned out, and who hit how often.
struct PSzkPredictionsPage: View {
    let store: SzakertokStore
    let onClose: () -> Void

    var body: some View {
        PSzBackPage(title: "Jóslatok", scene: "joslat", onClose: onClose) {
            if let page = store.page {
                let pending = page.predictions.filter { $0.status == .pending }
                let done = page.predictions.filter { $0.status != .pending }
                lead(page)
                group("Most futnak", icon: "hourglass", pending, empty: ("Most nem fut jóslat", "Ha egy szakértő megjósol valamit a napjaidról, itt látod, és azt is, mikor derül ki."))
                if !done.isEmpty { group("Kiderültek", icon: "star.fill", done, empty: nil) }
                if !page.records.isEmpty {
                    VStack(alignment: .leading, spacing: PC.gap) {
                        PCCalmCard("Ki hányszor talált", icon: "target", hue: .recovery, pressed: true) {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(page.records.enumerated()), id: \.element.id) { i, r in
                                    if i > 0 { PCRule() }
                                    record(r).padding(16)
                                }
                            }
                        }
                        // always there, as before: it also explains a percentage that is already shown
                        Text(Self.hitRateSentence)
                            .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }
                }
            }
        }
    }

    /// The page's one coloured card: how many came true so far, in one number and one sentence.
    private func lead(_ page: SzakertokPageData) -> some View {
        let total = page.records.reduce(0) { $0 + $1.total }, hits = page.records.reduce(0) { $0 + $1.hits }
        return PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .recovery, lead: true) {
            VStack(alignment: .leading, spacing: 8) {
                if total > 0 {
                    PSzkBig(value: "\(hits)/\(total)", unit: "bejött eddig", hue: .recovery,
                            spoken: "Eddig \(total) jóslatból \(hits) jött be")
                    Text("Amit a szakértők megjósolnak, azt utána megmérjük. Így látod, kire érdemes hallgatni.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Még nincs kiértékelt jóslat").font(PCFont.group).foregroundStyle(PC.ink)
                    Text("Amit a szakértők megjósolnak, azt utána megmérjük. Így látod, kire érdemes hallgatni.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func group(_ title: String, icon: String, _ list: [SzPredictionData], empty: (String, String)?) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            if list.isEmpty, let empty {
                PSzkEmptyCard(name: title, icon: icon, headline: empty.0, text: empty.1)
            } else {
                PCCalmCard(title, icon: icon, hue: .recovery, pressed: true) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, p in
                            if i > 0 { PCRule() }
                            prediction(p).padding(16)
                        }
                    }
                }
            }
        }
    }

    /// One prediction: whose (and the verdict once it turned out), the sentence, when it turns out or what was measured.
    @ViewBuilder private func prediction(_ p: SzPredictionData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                PSzkEyebrow(expert: p.expert, text: p.weekly ? "Heti jóslat · Atlas" : PSzk.name(p.expert))
                if p.status != .pending { PSzkVerdict(hit: p.status == .hit) }
            }
            Text(PSzk.voice(p.sentence ?? szSpokenThreshold(p.value, p.metricLabel)))
                .font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if let note = p.note {
                PSzkNote(symbol: p.status == .pending ? "clock" : "target", text: PSzk.voice(note))
            }
            if p.weekly && p.status != .pending {
                PSzFeedbackRow(answer: store.feedbacks[p.id] ?? p.feedback) { answer in
                    Task { await store.rate(predictionID: p.id, answer) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One expert's record: the face and name, the last ones as beads, „9/12" and the percentage from ten.
    private func record(_ r: SzRecordData) -> some View {
        let h = PSzk.hue(r.expert)
        return HStack(alignment: .center, spacing: 12) {
            PSzkFace(expert: r.expert, size: 40)
            VStack(alignment: .leading, spacing: 6) {
                Text(PSzk.name(r.expert)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                PSzkHitBeads(recent: r.recent, hue: h)
                if r.percent == nil {
                    // the hit rate's place: the closed predictions there are of the ten it needs (mezo-r36n9.526)
                    PCWaitLine(WaitProgress.collecting(have: r.total, need: Self.hitRateNeeds, .prediction), hue: h, stacked: true)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(r.hits)/\(r.total)").font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(h.text)
                Text(r.percent.map { "\($0) % találat" } ?? "bejött").font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(PSzk.name(r.expert)): \(r.total) jóslatból \(r.hits) jött be\(r.percent.map { ", \($0) százalék" } ?? ""). \(szSentence(szRecordLabel(r.recent)))."
                            + (r.percent == nil ? " \(min(r.total, Self.hitRateNeeds)) megvan a \(Self.hitRateNeeds) jóslat közül. \(Self.hitRateSentence)" : ""))
    }

    /// The server gives a percentage from ten closed predictions (`SzRecordData.percent`).
    private static let hitRateNeeds = 10
    private static let hitRateSentence = "Tíz lezárt jóslat után mutatom, hányszor találtam el."
}

// MARK: - Vélemények rólad

/// What the experts think of him, one card at a time: „Így van", „Már nem igaz", „Nem tudom".
struct PSzkOpinionsPage: View {
    let store: SzakertokStore
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var current: String?

    var body: some View {
        PSzBackPage(title: "Vélemények rólad", scene: "velemeny", onClose: onClose) {
            if let page = store.page {
                let list = PSzkPageModel(page: page, todayCards: []).opinions
                if list.isEmpty {
                    PSzkCalm(headline: "Most nincs nyitott vélemény",
                             text: "Amit a szakértők gondolnak rólad, itt jelenik meg, és megmondhatod, igaz-e.")
                } else {
                    let cards = list.map { PSzkPageModel.card($0, answered: store.answers[$0.claimId] != nil) }
                    PSzkDeck(items: cards, current: $current) { card in
                        PSzkCard(card: card, tint: .recovery, onAnswer: { answer in
                            if let id = card.claimId { Task { await store.answer(claimID: id, kind: answer) } }
                            if let i = cards.firstIndex(where: { $0.id == card.id }), i + 1 < cards.count {
                                let next = cards[i + 1].id
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(900))
                                    if reduceMotion { current = next } else { withAnimation(PCMotion.component) { current = next } }
                                }
                            }
                        })
                    }
                    .animation(reduceMotion ? nil : PCMotion.component, value: list.map(\.claimId))
                    Text("Ha azt mondod, már nem igaz, a vélemény lekerül. A „Nem tudom” után marad.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                    if let line = store.errorLine {
                        Text(line).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}
