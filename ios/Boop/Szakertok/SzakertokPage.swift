import SwiftUI
import BoopCore
import BoopDesign

/// „Boop szakértői” (mezo-r36n9.362), redesigned after the owner's phone walk 2026-12-11 („a dumped list”): one screen of
/// story in the Napkelte canon instead of grey rows. A painted-sky hero with the seven glossy experts and one summary
/// line, then four full-width scene carousels built from the Ma row's own scene frame — Kísérlet (the running one or
/// the status card, then each closed one), Jóslatok, Mérleg (one scene per expert) and Véleményeik rólad (the Ma
/// confirm card, ordered by expert). Every carousel folds to a stack at the accessibility sizes (VKSceneCarousel).
struct SzakertokPage: View {
    let store: SzakertokStore
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// „Hasznos volt?” answers given on this page (spike: local only).
    @State private var feedbackAnswers: [String: SzFeedback] = [:]

    private var page: SzakertokPageData? { store.page }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 30) {
                    hero.id("top")
                    VStack(alignment: .leading, spacing: 30) {
                        if page == nil && store.pageState == .failed {
                            retryRow
                        } else if let page, page.available {
                            section("Kísérlet", eyebrow: "Két hétig próbáljuk, utána mérjük") {
                                VKSceneCarousel(items: experimentScenes(page), height: 380, fullBleed: true) { scene($0) }
                            }
                            .id("futo")
                            section("Jóslatok", eyebrow: "Amit mondanak, azt megmérjük") {
                                VKSceneCarousel(items: predictionScenes(page), height: height(predictions: page.predictions),
                                                fullBleed: true) { scene($0) }
                            }
                            .id("joslat")
                            section("Mérleg", eyebrow: "Ki hányszor talált") {
                                VKSceneCarousel(items: recordScenes(page), height: 290, fullBleed: true) { scene($0) }
                                if !page.records.isEmpty {
                                    Text("Százalékot csak 10 jóslat után mutatok — addig túl kevés, hogy számítson.")
                                        .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                                        .padding(.horizontal, 4)
                                }
                            }
                            .id("merleg")
                            section("Véleményeik rólad", eyebrow: "\(page.opinions.count) vélemény") {
                                opinions(page.opinions)
                            }
                            .id("velemeny")
                            if store.pageState == .failed || store.pageState == .offline { retryRow }
                        } else if page != nil {
                            SzSceneCard(expert: .boop) {
                                calm(label: "Boop · még csendben figyelnek",
                                     headline: "A szakértők még nem írtak rólad",
                                     body: "Ha Boop elég mindent lát a napjaidból, a hét szakértő itt mondja el, mit gondol rólad, és kísérleteket javasol.")
                            }
                            .frame(minHeight: 300)
                            .id("ures")
                        } else {
                            loadingScenes
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 120)   // clear of the „Kérdezd Boopot" bar
            }
            .scrollIndicators(.hidden)
            #if DEBUG
            .task {
                if let to = UserDefaults.standard.string(forKey: "szakertokScroll") {
                    try? await Task.sleep(for: .milliseconds(900)); proxy.scrollTo(to, anchor: .top)
                }
            }
            #endif
        }
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose)
        .task { await store.loadPage() }
    }

    // MARK: Hero

    private var summary: String? {
        guard let page, page.available else { return nil }
        var parts: [String] = []
        if page.running != nil { parts.append("1 futó kísérlet") }
        else if statusCard(page)?.ready == true { parts.append("kísérlet úton") }
        let pending = page.predictions.filter { $0.status == .pending }.count
        if pending > 0 { parts.append("\(pending) jóslat vár") }
        if !page.opinions.isEmpty { parts.append("\(page.opinions.count) vélemény") }
        return parts.isEmpty ? "Még csendben figyelnek" : parts.joined(separator: " · ")
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            VKPageHead("Boop szakértői", line: "Hét szakértő figyel rád").padding(.horizontal, -4)
            SzCouncilArc()
                .padding(.vertical, 6)
            VStack(alignment: .leading, spacing: 6) {
                if let summary {
                    Text(summary).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
                Text("Boop velük gondolkodik. Amit jósolnak, azt utána meg is mérjük.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKHeroPanel(tone: .alvas) }
    }

    private func section<C: View>(_ title: String, eyebrow: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.title3.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                Text(eyebrow).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
            content()
        }
    }

    // MARK: Scenes

    /// One page scene: a Ma card (status, opinion) or a page-only scene in the same frame.
    private enum Scene: Identifiable {
        case card(SzCardData)
        case running(SzExperimentData)
        case closed(SzExperimentData)
        case prediction(SzPredictionData)
        case record(SzRecordData)
        case calm(id: String, label: String, headline: String, body: String)

        var id: String {
            switch self {
            case .card(let c): "card|\(c.id)"
            case .running(let e): "run|\(e.id)"
            case .closed(let e): "closed|\(e.id)"
            case .prediction(let p): "pred|\(p.id)"
            case .record(let r): "rec|\(r.id)"
            case .calm(let id, _, _, _): "calm|\(id)"
            }
        }
    }

    /// The status card of Ma (waiting / ready) when the row has it; else one drawn from the page's data status.
    private func statusCard(_ page: SzakertokPageData) -> SzCardData? {
        guard page.running == nil else { return nil }
        if let c = store.today?.cards.first(where: { $0.kind == .waiting }) { return c }
        guard let s = page.dataStatus, s.waiting else { return nil }
        let best = s.metrics.max { $0.covered < $1.covered }
        return SzCardData(kind: .waiting, expertKey: "boop", title: "Boop · a kísérlet és a jóslat adatra vár",
                          body: s.line, value: "\(best?.covered ?? 0)/\(s.needed)", dataStatus: s)
    }

    private func experimentScenes(_ page: SzakertokPageData) -> [Scene] {
        var out: [Scene] = []
        if let r = page.running { out.append(.running(r)) }
        else if let c = statusCard(page) { out.append(.card(c)) }
        out += page.closed.map { .closed($0) }
        if out.isEmpty {
            out.append(.calm(id: "kiserlet", label: "Boop · még nincs kísérlet",
                             headline: "Még nem próbáltunk ki semmit",
                             body: "Ha egy szakértő javasol egy kéthetes kísérletet, a Ma oldalon kérdezlek, és itt követed."))
        }
        return out
    }

    private func predictionScenes(_ page: SzakertokPageData) -> [Scene] {
        if page.predictions.isEmpty {
            return [.calm(id: "joslat", label: "Boop · még nincs jóslat", headline: "Még senki nem jósolt",
                          body: "Ha egy szakértő megjósol valamit a napjaidról, itt látod, és amikor kiderül, megmérjük, bejött-e.")]
        }
        return page.predictions.map { .prediction($0) }
    }

    private func recordScenes(_ page: SzakertokPageData) -> [Scene] {
        if page.records.isEmpty {
            return [.calm(id: "merleg", label: "Boop · mérleg", headline: "Még nincs kiértékelt jóslat",
                          body: "Ha lesz, itt látod, melyik szakértő hányszor talált.")]
        }
        return page.records.map { .record($0) }
    }

    private func height(predictions: [SzPredictionData]) -> CGFloat {
        predictions.contains { ($0.sentence?.count ?? 0) > 90 } ? 400 : 350
    }

    @ViewBuilder private func scene(_ s: Scene) -> some View {
        Group {
            switch s {
            case .card(let c): SzCardView(card: c)
            case .running(let e): SzSceneCard(expert: e.expert) { running(e) }
            case .closed(let e): SzSceneCard(expert: e.expert) { closed(e) }
            case .prediction(let p): SzSceneCard(expert: p.expert) { prediction(p) }
            case .record(let r): SzSceneCard(expert: r.expert) { record(r) }
            case .calm(_, let label, let headline, let body):
                SzSceneCard(expert: .boop) { calm(label: label, headline: headline, body: body) }
            }
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder private func calm(label: String, headline: String, body: String) -> some View {
        SzHeader(labels: [label])
        SzHeadline(text: headline)
        SzNote(text: body)
        Spacer(minLength: 0)
        HStack(spacing: -8) { ForEach(SzExpertKey.council) { SzExpertOrb(expert: $0, size: 30) } }
            .accessibilityHidden(true)
    }

    /// The running experiment: whose it is, the big „6/14 nap”, what it measures, the 14 dots. Answered on Ma.
    @ViewBuilder private func running(_ e: SzExperimentData) -> some View {
        let x = e.expert
        SzHeader(labels: ["Futó kísérlet · \(x.name)"])
        SzBig(value: "\(e.dayIndex ?? 0)/\(e.totalDays)", unit: "nap")
            .accessibilityLabel("\(e.dayIndex ?? 0). nap a \(e.totalDays)-ból")
        SzSubtitle(text: e.title)
        SzDayDots(days: e.days, expert: x)
        Spacer(minLength: 0)
        if let m = e.metricLabel {
            Label("Mérjük: \(m)", systemImage: "chart.line.uptrend.xyaxis").font(.subheadline.weight(.medium))
                .foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        Label("A napi kérdést a Ma oldalon kapod.", systemImage: "sun.horizon").font(.subheadline)
            .foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
    }

    /// A closed experiment: the big „7,4 vs 6,6”, the title, the outcome sentence and what he decided.
    @ViewBuilder private func closed(_ e: SzExperimentData) -> some View {
        let x = e.expert
        let kept = e.decision == "kept"
        SzHeader(labels: ["Lezárt kísérlet · \(x.name)", "\(e.totalDays) nap"])
        if let yes = e.yesMean, let no = e.noMean {
            SzBig(value: szHours(yes), unit: "vs \(szHours(no))")
                .accessibilityLabel("Igen napokon \(szHours(yes)), Nem napokon \(szHours(no))")
        } else {
            Text("Kevés adat").font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                .minimumScaleFactor(0.6).lineLimit(1).padding(.trailing, 76)
        }
        SzSubtitle(text: e.title)
        if let outcome = e.outcome { SzNote(text: outcome) }
        Spacer(minLength: 0)
        if e.decision != nil {
            Label(kept ? "Megtartottad" : "Elengedted", systemImage: kept ? "checkmark.circle.fill" : "xmark.circle")
                .font(.subheadline.weight(.semibold)).foregroundStyle(kept ? VK.onHue : VK.ink)
                .padding(.horizontal, 14).frame(minHeight: 40)
                .background(Capsule().fill(kept ? AnyShapeStyle(x.light) : AnyShapeStyle(Color.black.opacity(0.22))))
        }
    }

    /// A pending prediction (the threshold, the sentence, the deadline) or a resolved one (Bejött / Nem jött be).
    @ViewBuilder private func prediction(_ p: SzPredictionData) -> some View {
        let x = p.expert
        switch p.status {
        case .pending where p.weekly:
            SzHeader(labels: ["Boop · heti jóslat"])
            SzBig(value: p.value ?? "", unit: p.metricLabel)
            if let s = p.sentence { SzSubtitle(text: "„\(s)”") }
            Spacer(minLength: 0)
            let line = [p.baseline, p.note].compactMap { $0 }.joined(separator: " · ")
            if !line.isEmpty {
                Label(line, systemImage: "clock").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .pending:
            SzHeader(labels: ["Boop · \(x.yours) jósol"])
            SzBig(value: p.value ?? "", unit: p.metricLabel)
            if let s = p.sentence { SzSubtitle(text: "„\(s)”") }
            Spacer(minLength: 0)
            if let note = p.note {
                Label(note, systemImage: "clock").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .hit, .miss:
            let hit = p.status == .hit
            SzHeader(labels: [p.weekly ? "Boop · heti jóslat" : "Boop · \(x.yours) jóslata"])
            SzBig(value: hit ? "Bejött" : "Nem jött be")
            if let s = p.sentence { SzSubtitle(text: "„\(s)”") }
            Spacer(minLength: 0)
            if let note = p.note {
                Label(note, systemImage: hit ? "checkmark.circle.fill" : "xmark.circle")
                    .font(.subheadline.weight(.medium)).foregroundStyle(hit ? x.light : VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if p.weekly {
                SzFeedbackRow(answer: feedbackAnswers[p.id] ?? p.feedback) { feedbackAnswers[p.id] = $0 }
            }
        }
    }

    /// One expert's record: the big „9/12”, the last ten as dots, the percentage only from ten.
    @ViewBuilder private func record(_ r: SzRecordData) -> some View {
        let x = r.expert
        SzHeader(labels: ["Mérleg · \(x.name)"])
        SzBig(value: "\(r.hits)/\(r.total)", unit: "bejött")
        if let p = r.percent {
            Text("\(p) % találat").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(x.light)
        } else {
            SzNote(text: "\(r.total) jóslatból \(r.hits) jött be")
        }
        Spacer(minLength: 0)
        VStack(alignment: .leading, spacing: 8) {
            Text("Utolsó \(r.recent.count)").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
            SzHitDots(recent: r.recent, expert: x, size: 16)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(x.name): \(r.total) jóslatból \(r.hits) jött be\(r.percent.map { ", \($0) százalék" } ?? ""). \(szSentence(szRecordLabel(r.recent))).")
    }

    // MARK: Opinions

    /// The opinions as the Ma confirm card, ordered by expert (the council's order), each answerable here.
    @ViewBuilder private func opinions(_ list: [SzOpinionData]) -> some View {
        if list.isEmpty {
            SzSceneCard(expert: .boop) {
                calm(label: "Boop · vélemények", headline: "Most nincs nyitott vélemény",
                     body: "Amit a szakértők gondolnak rólad, itt jelenik meg, és megmondhatod, igaz-e.")
            }
            .frame(minHeight: 280)
        } else {
            let order = SzExpertKey.council
            let sorted = list.enumerated().sorted { a, b in
                let ia = order.firstIndex(of: a.element.expert) ?? order.count
                let ib = order.firstIndex(of: b.element.expert) ?? order.count
                return ia == ib ? a.offset < b.offset : ia < ib
            }.map(\.element)
            let cards = sorted.map { o in
                SzCardData(kind: .confirm, expertKey: o.expertKey, answered: store.answers[o.claimId] != nil,
                           claimId: o.claimId, title: "Boop · \(o.expert.yours) szerint", body: o.text)
            }
            VKSceneCarousel(items: cards, height: cards.contains { ($0.body?.count ?? 0) > 110 } ? 420 : 360,
                            fullBleed: true) { card in
                SzCardView(card: card, onAnswer: { answer in
                    if let id = card.claimId { Task { await store.answer(claimID: id, kind: answer) } }
                })
                .padding(.horizontal, 16)
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: list.map(\.claimId))
            if let line = store.errorLine {
                Text(line).font(.footnote).foregroundStyle(VK.ink2).padding(.horizontal, 4)
            }
        }
    }

    // MARK: Loading / error

    private var loadingScenes: some View {
        VKSkeleton("Töltöm a szakértőket") {
            VStack(alignment: .leading, spacing: 12) {
                VKBone(120, height: 22)
                VKBone(height: 340, radius: 28)
            }
            .vkShimmer()
        }
    }

    private var retryRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(store.pageState == .offline ? "Most nincs kapcsolat — amit korábban láttál, az látszik." : "Most nem sikerült betölteni.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            Button { Task { await store.loadPage() } } label: {
                Text("Újra").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 18).frame(minHeight: 44).background(VK.fg.opacity(0.10), in: .capsule)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
    }
}

/// The seven experts as glossy orbs on a gentle arc — the council rising like the morning sun over the hero. Names
/// under it in one quiet line; VoiceOver reads them as one sentence.
struct SzCouncilArc: View {
    var body: some View {
        let experts = SzExpertKey.council
        let mid = Double(experts.count - 1) / 2
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                ForEach(Array(experts.enumerated()), id: \.element) { i, e in
                    let d = (Double(i) - mid) / mid
                    SzExpertOrb(expert: e, size: 46)
                        .shadow(color: e.hue.opacity(0.55), radius: 10)
                        .offset(y: 18 * d * d)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 70, alignment: .top)
            Text(experts.map(\.name).joined(separator: " · "))
                .font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A hét szakértő: " + experts.map(\.name).joined(separator: ", "))
    }
}
