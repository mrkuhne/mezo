import SwiftUI
import BoopCore
import BoopDesign

/// **The Szakértők page in Porcelán** (row 4, `mezo-r36n9.421.30`): the same store, answers and states as
/// `SzakertokPage`, in Ma's teal. The council leads in the one coloured card (the seven faces, the summary, Atlas's
/// line); then four groups — Kísérlet, Jóslatok, Mérleg, Véleményeik rólad — read-only facts in wells, the opinions as
/// „A heted"'s question deck. No character: the experts have their own faces (canon §6).
struct PSzakertokPage: View {
    let store: SzakertokStore
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opinion: String?

    private var page: SzakertokPageData? {
        #if DEBUG
        if PSzkPreview.state == "loading" { return nil }
        #endif
        return store.page
    }
    private var pageState: SzakertokStore.LoadState {
        #if DEBUG
        switch PSzkPreview.state {
        case "failed": return .failed
        case "offline": return .offline
        case "loading": return .loading
        default: break
        }
        #endif
        return store.pageState
    }

    var body: some View {
        PSzBackPage(title: "Szakértők", onClose: onClose) {
            if page == nil && pageState == .failed {
                retryRow
            } else if let page, page.available {
                let m = PSzkPageModel(page: page, todayCards: store.today?.cards ?? [])
                lead(summary: m.summary)
                experiments(page, model: m)
                predictions(page)
                records(page)
                opinions(m)
                if pageState == .failed || pageState == .offline { retryRow }
            } else if page != nil {
                lead(summary: nil)
                PCAtlasNote(title: "A szakértők még nem írtak rólad",
                            text: "Ha Atlas elég mindent lát a napjaidból, a hét szakértő itt mondja el, mit gondol rólad, és kísérleteket javasol.")
            } else {
                loading
            }
        }
        .task { await store.loadPage() }
        .refreshable { await store.loadPage() }
    }

    // MARK: Lead

    /// The council: the seven faces, their names, the summary and Atlas's line, in Ma's one coloured card.
    private func lead(summary: String?) -> some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .recovery, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                PSzkCouncil(size: 42)
                Text(SzExpertKey.council.map(\.name).joined(separator: " · "))
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                if let summary {
                    Text(summary).font(PCFont.group).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                Text("Atlas velük gondolkodik. Amit jósolnak, azt utána meg is mérjük.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Kísérlet

    @ViewBuilder private func experiments(_ page: SzakertokPageData, model m: PSzkPageModel) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Kísérlet", line: "Két hétig próbáljuk, utána mérjük")
            if let r = page.running {
                running(r)
            } else if let c = m.statusCard {
                PSzkCard(card: c, onCheckin: nil)
            }
            if !page.closed.isEmpty {
                PCWell(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(page.closed.enumerated()), id: \.element.id) { i, e in
                            if i > 0 { PCRule() }
                            closed(e).padding(16)
                        }
                    }
                }
            }
            if page.running == nil && m.statusCard == nil && page.closed.isEmpty {
                calm("Még nem próbáltunk ki semmit",
                     "Ha egy szakértő javasol egy kéthetes kísérletet, a Ma oldalon kérdezlek, és itt követed.")
            }
        }
    }

    /// The running experiment: whose, the big „6/14 nap", what it is, the days, what it measures. Answered on Ma.
    private func running(_ e: SzExperimentData) -> some View {
        let h = PSzk.hue(e.expert)
        return PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 12) {
                PSzkHead(expert: e.expert, line: "Futó kísérlet · \(PSzk.name(e.expert))")
                PSzkBig(value: "\(e.dayIndex ?? 0)/\(e.totalDays)", unit: "nap", hue: h,
                        spoken: "\(e.dayIndex ?? 0). nap a \(e.totalDays)-ból")
                Text(e.title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                PSzkDayBeads(days: e.days, hue: h)
                if let metric = e.metricLabel { PSzkNote(symbol: "chart.line.uptrend.xyaxis", text: "Mérjük: \(metric)") }
                PSzkNote(symbol: "sun.horizon.fill", text: "A napi kérdést a Ma oldalon kapod.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// A closed experiment: the face, the title, „7,4 vs 6,6", the outcome and what he decided.
    private func closed(_ e: SzExperimentData) -> some View {
        let kept = e.decision == "kept"
        return VStack(alignment: .leading, spacing: 8) {
            PSzkHead(expert: e.expert, line: e.title, trailing: "Lezárt kísérlet · \(PSzk.name(e.expert)) · \(e.totalDays) nap")
            if let yes = e.yesMean, let no = e.noMean {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(szHours(yes)).font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PSzk.hue(e.expert).text)
                    Text("vs \(szHours(no))").font(PCFont.body).foregroundStyle(PC.ink2)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Igen napokon \(szHours(yes)), Nem napokon \(szHours(no))")
            } else {
                Text("Kevés adat").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
            }
            if let outcome = e.outcome {
                Text(outcome).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if e.decision != nil {
                HStack(spacing: 6) {
                    Image(systemName: kept ? "checkmark" : "xmark").font(.caption.weight(.bold)).accessibilityHidden(true)
                    Text(kept ? "Megtartottad" : "Elengedted").font(PCFont.bodyStrong)
                }
                .foregroundStyle(kept ? PC.better : PC.ink2)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(kept ? PC.better.opacity(0.14) : PC.tile))
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Jóslatok

    @ViewBuilder private func predictions(_ page: SzakertokPageData) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Jóslatok", line: "Amit mondanak, azt megmérjük")
            if page.predictions.isEmpty {
                calm("Még senki nem jósolt",
                     "Ha egy szakértő megjósol valamit a napjaidról, itt látod, és amikor kiderül, megmérjük, bejött-e.")
            } else {
                PCWell(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(page.predictions.enumerated()), id: \.element.id) { i, p in
                            if i > 0 { PCRule() }
                            prediction(p).padding(16)
                        }
                    }
                }
            }
        }
    }

    /// A pending prediction (the threshold big, the sentence, when it turns out) or a resolved one (its verdict, and for
    /// the weekly one „Hasznos volt?").
    @ViewBuilder private func prediction(_ p: SzPredictionData) -> some View {
        let x = p.expert
        let h = PSzk.hue(x)
        VStack(alignment: .leading, spacing: 10) {
            switch p.status {
            case .pending:
                PSzkHead(expert: x, line: p.weekly ? "Heti jóslat" : "\(cap(PSzk.yours(x))) jósol")
                PSzkBig(value: p.value ?? "", unit: p.metricLabel, hue: h, spoken: szSpokenThreshold(p.value, p.metricLabel))
                if let s = p.sentence { quote(s) }
                let line = (p.weekly ? [p.baseline, p.note] : [p.note]).compactMap { $0 }.joined(separator: " · ")
                if !line.isEmpty { PSzkNote(symbol: "clock", text: line) }
            case .hit, .miss:
                let hit = p.status == .hit
                PSzkHead(expert: x, line: p.weekly ? "Heti jóslat" : "\(cap(PSzk.yours(x))) jóslata")
                PSzkStamp(text: hit ? "Bejött" : "Nem jött be", good: hit)
                if let s = p.sentence { quote(s) }
                if let note = p.note {
                    Text(note).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if p.weekly {
                    PSzFeedbackRow(answer: store.feedbacks[p.id] ?? p.feedback) { answer in
                        Task { await store.rate(predictionID: p.id, answer) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Mérleg

    @ViewBuilder private func records(_ page: SzakertokPageData) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Mérleg", line: "Ki hányszor talált")
            if page.records.isEmpty {
                calm("Még nincs kiértékelt jóslat", "Ha lesz, itt látod, melyik szakértő hányszor talált.")
            } else {
                PCWell(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(page.records.enumerated()), id: \.element.id) { i, r in
                            if i > 0 { PCRule() }
                            record(r).padding(16)
                        }
                    }
                }
                Text("Százalékot csak 10 jóslat után mutatok — addig túl kevés, hogy számítson.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }

    /// One expert's record: the face and name, „9/12 bejött", the percentage from ten, the last ones as beads.
    private func record(_ r: SzRecordData) -> some View {
        let h = PSzk.hue(r.expert)
        return HStack(alignment: .center, spacing: 12) {
            PSzkFace(expert: r.expert, size: 40)
            VStack(alignment: .leading, spacing: 6) {
                Text(PSzk.name(r.expert)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                PSzkHitBeads(recent: r.recent, hue: h)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(r.hits)/\(r.total)").font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(h.text)
                Text(r.percent.map { "\($0) % találat" } ?? "bejött").font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(PSzk.name(r.expert)): \(r.total) jóslatból \(r.hits) jött be\(r.percent.map { ", \($0) százalék" } ?? ""). \(szSentence(szRecordLabel(r.recent))).")
    }

    // MARK: Véleményeik rólad

    @ViewBuilder private func opinions(_ m: PSzkPageModel) -> some View {
        let list = m.opinions
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Véleményeik rólad", line: "\(list.count) vélemény")
            if list.isEmpty {
                calm("Most nincs nyitott vélemény", "Amit a szakértők gondolnak rólad, itt jelenik meg, és megmondhatod, igaz-e.")
            } else {
                let cards = list.map { PSzkPageModel.card($0, answered: store.answers[$0.claimId] != nil) }
                PAHetedDeck(items: cards, current: $opinion) { card in
                    PSzkCard(card: card, onAnswer: { answer in
                        if let id = card.claimId { Task { await store.answer(claimID: id, kind: answer) } }
                    })
                }
                .animation(reduceMotion ? nil : PCMotion.component, value: list.map(\.claimId))
                if let line = store.errorLine {
                    Text(line).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Pieces

    private func quote(_ s: String) -> some View {
        Text("„\(s)”").font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
    }

    /// A group with nothing in it yet: one quiet well, the headline and one sentence.
    private func calm(_ headline: String, _ body: String) -> some View {
        PCWell(padding: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(headline).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(body).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCBone(height: 180, radius: PC.tileRadius)
            PCBone(width: 120, height: 20)
            PCBone(height: 220, radius: PC.wellRadius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a szakértőket")
    }

    private var retryRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(pageState == .offline ? "Most nincs kapcsolat — amit korábban láttál, az látszik." : "Most nem sikerült betölteni.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await store.loadPage() } }
        }
    }

    private func cap(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
