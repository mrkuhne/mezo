import SwiftUI
import BoopCore
import BoopDesign

/// „Boop szakértői” (mezo-r36n9.362): who watches him, the running and closed experiments, each expert's record, what
/// they think of him now. S2 fills the experiment sections; the records stay empty until the first prediction resolves.
struct SzakertokPage: View {
    let store: SzakertokStore
    let onClose: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var page: SzakertokPageData? { store.page }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 28) {
                    hero.id("top")
                    VStack(alignment: .leading, spacing: 28) {
                        if page == nil && store.pageState == .failed {
                            retryRow
                        } else if let page, page.available {
                            if let running = page.running {
                                section("Futó kísérlet") { runningCard(running) }.id("futo")
                            } else if let status = page.dataStatus, status.waiting {
                                section("Futó kísérlet") { waitingLine(status) }.id("futo")
                            }
                            if !page.closed.isEmpty {
                                section("Lezárt kísérletek") {
                                    VStack(spacing: 10) { ForEach(page.closed) { closedRow($0) } }
                                }
                                .id("lezart")
                            }
                            section("Mérleg szakértőnként") {
                                VStack(alignment: .leading, spacing: 12) {
                                    if page.records.isEmpty, let status = page.dataStatus, status.waiting { waitingLine(status) }
                                    records(page.records)
                                }
                            }.id("merleg")
                            section("Mostani véleményeik rólad") { opinions(page.opinions) }.id("velemeny")
                            if store.pageState == .failed || store.pageState == .offline { retryRow }
                        } else if page != nil {
                            Text("A szakértők még nem írtak rólad.").font(.body).foregroundStyle(VK.ink2).padding(.horizontal, 4)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 40)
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
        .task { await store.loadPage() }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            KVBackButton(onClose: onClose)
            VKEyebrow("Boop szakértői", VK.alvas2)
            Text("Hét szakértő figyel rád").font(.system(size: 34, weight: .bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Boop velük gondolkodik. Amit jósolnak, azt utána meg is mérjük.")
                .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            NKFlowRow(spacing: 10, rowSpacing: 10) {
                ForEach(SzExpertKey.council) { e in
                    HStack(spacing: 6) {
                        SzExpertOrb(expert: e, size: 30)
                        Text(e.name).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1)
                    }
                    .padding(.trailing, 10).padding(4)
                    .background(Color.white.opacity(0.08), in: .capsule)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKHeroPanel(tone: .alvas) }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3.weight(.bold)).foregroundStyle(VK.ink).padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    // MARK: Experiments

    /// One calm line: nothing starts until a measured value has enough days (the same fact the Ma card draws).
    private func waitingLine(_ status: SzDataStatus) -> some View {
        Label(status.line, systemImage: "hourglass").font(.subheadline).foregroundStyle(VK.ink2)
            .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
            .accessibilityElement(children: .combine)
    }

    /// The running experiment: whose it is, what it measures, the 14 dots. Answered on Ma, so nothing to tap here.
    private func runningCard(_ e: SzExperimentData) -> some View {
        let x = e.expert
        return VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    SzExpertOrb(expert: x, size: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(e.title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        Text("\(x.name) · \(e.dayIndex ?? 0). nap a \(e.totalDays)-ból")
                            .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        if let m = e.metricLabel {
                            Label("Mérjük: \(m)", systemImage: "chart.line.uptrend.xyaxis").font(.footnote.weight(.medium))
                                .foregroundStyle(VK.ink3)
                        }
                    }
                    Spacer(minLength: 0)
                }
                SzDayDots(days: e.days, expert: x)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func closedRow(_ e: SzExperimentData) -> some View {
        let x = e.expert
        let kept = e.decision == "kept"
        return VKCard(padding: 16) {
            HStack(alignment: .top, spacing: 14) {
                SzExpertOrb(expert: x, size: 40)
                VStack(alignment: .leading, spacing: 6) {
                    Text(e.title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    if let outcome = e.outcome {
                        Text(outcome).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Label(kept ? "Megtartottad" : "Elengedted", systemImage: kept ? "checkmark.circle" : "xmark.circle")
                        .font(.footnote.weight(.semibold)).foregroundStyle(kept ? x.light : VK.ink3)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(e.title), \(x.name). \(e.outcome ?? "") \(kept ? "Megtartottad" : "Elengedted").")
    }

    // MARK: Records

    @ViewBuilder private func records(_ records: [SzRecordData]) -> some View {
        if records.isEmpty {
            Text("Még nem volt kiértékelt jóslat. Ha lesz, itt látod, melyik szakértő hányszor talált.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        } else {
            VKCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(records.enumerated()), id: \.element.id) { i, r in
                        if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1).padding(.leading, 66) }
                        recordRow(r)
                    }
                }
            }
            Text("Százalékot csak 10 jóslat után mutatok — addig túl kevés, hogy számítson.")
                .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }
    }

    private func recordRow(_ r: SzRecordData) -> some View {
        // at the accessibility sizes the count goes under the name, so no word is ever broken
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 14))
        let e = r.expert
        return layout {
            if !stacked { SzExpertOrb(expert: e, size: 38) }
            VStack(alignment: .leading, spacing: 6) {
                Text(e.name).font(.headline).foregroundStyle(VK.ink)
                SzHitDots(recent: r.recent, expert: e, size: 10)
            }
            if !stacked { Spacer(minLength: 8) }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 2) {
                Text("\(szBol(r.total)) \(r.hits)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                if let p = r.percent {
                    Text("\(p) %").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(e.light)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(e.name): \(r.total) jóslatból \(r.hits) jött be\(r.percent.map { ", \($0) százalék" } ?? ""). \(szSentence(szRecordLabel(r.recent))).")
    }

    // MARK: Opinions

    @ViewBuilder private func opinions(_ list: [SzOpinionData]) -> some View {
        if list.isEmpty {
            Text("A szakértők még nem írtak rólad.").font(.subheadline).foregroundStyle(VK.ink2).padding(.horizontal, 4)
        } else {
            VStack(spacing: 10) {
                ForEach(list) { opinion in
                    SzOpinionRow(opinion: opinion, picked: store.answers[opinion.claimId]) { answer in
                        Task { await store.answer(claimID: opinion.claimId, kind: answer) }
                    }
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: list.map(\.claimId))
            if let line = store.errorLine {
                Text(line).font(.footnote).foregroundStyle(VK.ink2).padding(.horizontal, 4)
            }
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

/// One expert's current view of him, with „Így van” / „Már nem igaz”.
struct SzOpinionRow: View {
    let opinion: SzOpinionData
    let picked: SzAnswer?
    let onAnswer: (SzAnswer) -> Void

    var body: some View {
        let e = opinion.expert
        VKCard(padding: 16) {
            HStack(alignment: .top, spacing: 14) {
                SzExpertOrb(expert: e, size: 40)
                VStack(alignment: .leading, spacing: 10) {
                    Text(e.name).font(.footnote.weight(.semibold)).foregroundStyle(e.light)
                    Text("„\(opinion.text)”").font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    NKFlowRow(spacing: 8, rowSpacing: 8) {
                        chip("Így van", .talal)
                        chip("Már nem igaz", .nemIgaz)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func chip(_ title: String, _ answer: SzAnswer) -> some View {
        let on = picked == answer
        return Button { onAnswer(answer) } label: {
            HStack(spacing: 6) {
                if on { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(on ? VK.onHue : VK.ink)
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(on ? AnyShapeStyle(opinion.expert.light) : AnyShapeStyle(VK.fg.opacity(0.10)), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityLabel(title)
        .accessibilityHint("\(opinion.expert.name) véleménye: \(opinion.text)")
    }
}
