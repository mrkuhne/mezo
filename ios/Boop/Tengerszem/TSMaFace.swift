import SwiftUI
import BoopCore
import BoopDesign

// The Tengerszem face of Ma (design experiment `mezo-r36n9.432`). `MaPage` keeps its state, loaders, sheets, covers
// and destinations; this only draws them.
//  · glance (one mist pane over the lake): Atlas's headline for the day and the three tarns — Regeneráció large,
//    Terhelés and Alvás beside it, each opening its score page
//  · explore (open ground): Atlas's message + „Atlas a tegnapodról", „A mai napod" as three rows, and the existing
//    weekly / Szokások / Rutin / Szakértők components, in the host's own section order (`maSections`)
//  · deep: the Idővonal as a waterline
// The rows and the timeline live in `TSMaDay.swift`.

extension MaPage {
    var tsFace: some View {
        let day = TSDay.shared
        let list = sections
        return ScrollViewReader { proxy in
            TSPage(weather: .ma, title: TSTab.ma.title, compactDate: day.compact, onCompactDate: { calendarOpen = true },
                   hour: day.plateHour, refresh: nil) {
                TSMainHeader(tab: .ma, marks: [:], markHint: nil, onCalendar: { calendarOpen = true })
            } content: {
                VStack(alignment: .leading, spacing: TS.gapL) {
                    tsGlance.tsMaEnter(0).id("top")
                    if waiting { tsSkeleton.transition(.opacity) }
                    ForEach(Array(list.enumerated()), id: \.element) { i, s in
                        tsSection(s, after: i > 0 ? list[i - 1] : nil).tsMaEnter(i + 1)
                    }
                    if brief == nil, !waiting, pastDay == nil, problemNote == nil {
                        tsEmpty(napEmptyState(link)).tsMaEnter(list.count + 1)
                    }
                }
                .padding(.horizontal, TS.margin)
                .padding(.top, TS.gap)
            }
            #if DEBUG
            // Simulator review: `-maScroll top|scene|mid|bottom|heted|szokasok|rutin|szakertok`.
            .task {
                guard let to = UserDefaults.standard.string(forKey: "maScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
            // the demo tour (`-tsTour 1`, TSShell) scrolls Ma for real, so the header and the bar react as to a finger
            .onReceive(NotificationCenter.default.publisher(for: .tsTourScroll)) { n in
                guard let to = n.object as? String else { return }
                withAnimation(.smooth(duration: 1.4)) { proxy.scrollTo(to, anchor: .top) }
            }
            #endif
        }
        // the shared day: the header writes it, Ma follows with its own `pick` (the calendar sheet already picked)
        .onChange(of: TSDay.shared.day, initial: true) { _, d in
            if d.map(maDayString) != pastDay.map(maDayString) { pick(d) }
        }
    }

    // MARK: glance

    private var tsGlance: some View {
        TSMaGlance(rings: dailyScores(brief), headline: brief.map { maiCopy($0, .forma).headline },
                   waiting: waiting, past: pastDay != nil, onScore: onScore)
    }

    // MARK: sections, in the host's order

    @ViewBuilder private func tsSection(_ s: MaSection, after prev: MaSection?) -> some View {
        switch s {
        case .problem:
            if let note = problemNote {
                TSProblem(note) {
                    // the host's own retry: that day again, or today's brief
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                }
            }
        case .boop:
            if let brief { tsOpen(after: prev) { tsMessage(brief) }.id("scene") }
        case .napCarousel:
            if let brief {
                tsOpen(after: prev) {
                    TSMaDayRows(brief: brief, kajaPoints: pastDay == nil ? kaja?.score : nil, today: pastDay == nil,
                                vitals: pastDay == nil ? vitals : nil, onKaja: { onRoom(RoomEntry(.fuel)) },
                                onSport: { onTab(.edzes) }, onHealth: { onTab(.test) })
                }
                .id("mid")
            }
        case .timeline:
            if let brief {
                tsOpen(after: prev) {
                    TSMaTimeline(entries: dayTimeline(brief),
                                 sleepScore: dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) })
                }
                .id("bottom")
            }
        case .tanulas, .szokasok, .rutinCard, .rutinScene, .szakertok:
            // the existing components, unchanged: the host's own builder, with its closures, ids and zoom sources
            section(s)
        }
    }

    /// An open-ground section: a waterline above it when the one before was open ground too (cards bring their edge).
    private func tsOpen<V: View>(after prev: MaSection?, @ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: TS.gapL) {
            if tsIsOpen(prev) { TSWaterline() }
            content()
        }
    }

    private func tsIsOpen(_ s: MaSection?) -> Bool {
        switch s {
        case .boop?, .napCarousel?, .timeline?: true
        default: false
        }
    }

    /// Atlas's message: the brief's lines, its time, the way into the chat, and yesterday's review when it exists.
    private func tsMessage(_ brief: Brief) -> some View {
        let text = brief.brief.map(\.text).joined(separator: " ")
        let clock = maClock(brief.generatedAt)
        let review = yesterdayReview
        return TSMaMessage(text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                           time: pastDay == nil ? "ma \(clock)" : clock,
                           yesterday: review?.preview,
                           onChat: onChat,
                           onYesterday: { yesterdayOpen = yesterdayReview })
    }

    // MARK: states

    /// The first brief is on its way: bones for the message and the three rows (the glance shows its own).
    private var tsSkeleton: some View {
        TSSkeleton("A nap") {
            VStack(alignment: .leading, spacing: TS.gapL) {
                VStack(alignment: .leading, spacing: 10) {
                    TSBone(140, height: 20)
                    TSBone(); TSBone(); TSBone(220)
                    TSBone(150, height: 44, radius: 16)
                }
                VStack(alignment: .leading, spacing: 18) {
                    TSBone(130, height: 20)
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 14) {
                            TSBone(50, height: 50, radius: 25)
                            VStack(alignment: .leading, spacing: 8) { TSBone(150); TSBone(210, height: 11) }
                        }
                    }
                }
            }
        }
    }

    /// No brief yet (not connected, first sync, learning, no calendar): the Nap page's words and its one action.
    private func tsEmpty(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        let act: (() -> Void)?
        switch state {
        case .notConnected: act = { connecting = true }
        case .offline, .syncFailed: act = { Task { await link?.syncNow() } }
        default: act = nil
        }
        return TSEmpty(copy.title, line: copy.sentence, actionTitle: act == nil ? nil : copy.action, action: act)
    }
}

// MARK: - The glance

/// Atlas's headline and the three tarns, in one mist pane over the lake. Regeneráció is the large tarn; Terhelés and
/// Alvás sit beside it (under it at the accessibility text sizes). Each opens its score page; a past day only shows.
struct TSMaGlance: View {
    let rings: [ScoreRing]
    let headline: String?
    let waiting: Bool
    let past: Bool
    let onScore: (ScoreKind) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var lead: ScoreRing? { rings.first { $0.kind == .regeneracio } }
    private var others: [ScoreRing] { rings.filter { $0.kind != .regeneracio } }

    var body: some View {
        TSMistPane(padding: 18) {
            VStack(alignment: .leading, spacing: 18) {
                if waiting {
                    VStack(alignment: .leading, spacing: 8) { TSBone(230, height: 22); TSBone(160, height: 22) }
                        .tsFog()
                        .accessibilityHidden(true)
                } else if let headline, !headline.isEmpty {
                    TSAtlasNote(headline, large: true)
                }
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 16) {
                        if let lead { tile(lead, large: true).frame(maxWidth: .infinity) }
                        ForEach(others) { tile($0, large: false) }
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        if let lead { tile(lead, large: true) }
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(others) { tile($0, large: false) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private func tile(_ ring: ScoreRing, large: Bool) -> some View {
        Button { onScore(ring.kind) } label: {
            let layout = large ? AnyLayout(VStackLayout(alignment: .center, spacing: 8))
                               : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            layout {
                TSMaTarn(ring: ring, size: large ? 124 : 58, large: large, waiting: waiting)
                VStack(alignment: large ? .center : .leading, spacing: 2) {
                    Text(ring.kind.title).font(TSType.labelStrong).foregroundStyle(TS.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    if waiting {
                        TSBone(60, height: 10).tsFog().padding(.top, 3)
                    } else if !ring.caption.isEmpty {
                        Text(ring.caption).font(TSType.small).foregroundStyle(TS.ink2)
                            .multilineTextAlignment(large ? .center : .leading)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: large ? 140 : nil, alignment: large ? .center : .leading)
            }
            .padding(6)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
        }
        .buttonStyle(TSPressStyle())
        .vkZoomSource(ShellPage.score(ring.kind), radius: TS.rInner)
        .disabled(past)
        .accessibilityHint(past ? "A részletek a mai napnál nyílnak meg"
                                : "Megnyitja \(ring.kind == .alvas ? "az" : "a") \(ring.kind.title) részleteit")
    }
}

/// One daily score as a tarn seen from above: the pool is the score, a ring of mist marks Terhelés's target band, a
/// thin outer ring says it went past 100. Drawn from the ring the host already built (`ScoreRing`), nothing new.
struct TSMaTarn: View {
    let ring: ScoreRing
    let size: CGFloat
    let large: Bool
    let waiting: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    private var tint: Color {
        switch ring.kind {
        case .regeneracio: TS.moss
        case .terheles: TS.stone
        case .alvas: TS.dusk
        }
    }
    private var seed: Double {
        switch ring.kind {
        case .terheles: 0.7
        case .regeneracio: 2.1
        case .alvas: 3.6
        }
    }

    var body: some View {
        ZStack {
            TSDepthGauge(value: waiting ? nil : ring.fraction, tint: tint, rings: large ? 5 : 3, seed: seed, size: size) {
                centre
            }
            if !waiting, let band = ring.dialBand {
                // the target band: a soft ring of mist at the band's depth
                let lo = band.lowerBound / 100, hi = band.upperBound / 100
                TSContour(inset: CGFloat(1 - (lo + hi) / 2), seed: seed)
                    .stroke(tint.opacity(0.2), lineWidth: max(3, size * CGFloat(hi - lo) * 0.43))
            }
            if !waiting, ring.over {
                // past the top: one thin ring just outside the shore
                Circle().stroke(tint, lineWidth: 1.5).frame(width: size + 8, height: size + 8)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var centre: some View {
        if !waiting, let text = ring.dialText {
            Text(text)
                .font(large ? TSType.hero : TSType.numberS)
                .foregroundStyle(TS.ink)
                .lineLimit(1).minimumScaleFactor(0.55)
                .frame(maxWidth: size * 0.8)
                .contentTransition(.numericText())
                .animation(still ? nil : TSMotion.component, value: ring.percent)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        } else {
            Text("–").font(large ? TSType.number : TSType.body).foregroundStyle(TS.ink2)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
    }
}

// MARK: - Atlas's message

/// Atlas's message on the open ground: its words in serif, the time, one quiet way into the chat, and the
/// „Atlas a tegnapodról" row when yesterday's review exists.
struct TSMaMessage: View {
    let text: String
    let time: String
    let yesterday: String?
    let onChat: () -> Void
    let onYesterday: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Atlas üzenete").font(TSType.section).foregroundStyle(TS.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text(time).font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
            }
            TSAtlasNote(text)
                .accessibilityLabel("Atlas üzenete: \(text)")
            TSButton("Beszéljük meg", kind: .secondary, icon: "bubble.left.and.bubble.right", wide: false, action: onChat)
                .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            if let yesterday {
                TSRow(icon: "clock.arrow.circlepath", tint: TS.duskText, title: "Atlas a tegnapodról", sub: yesterday,
                      action: onYesterday)
                    .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
    }
}

// MARK: - Entrance

private struct TSMaEnter: ViewModifier {
    let index: Int
    @State private var shown = false
    func body(content: Content) -> some View {
        content.tsRise(index, shown: shown).onAppear { shown = true }
    }
}

extension View {
    /// A section rises out of the fog once, the first time it appears (`tsRise` with its own "shown").
    fileprivate func tsMaEnter(_ index: Int) -> some View { modifier(TSMaEnter(index: index)) }
}
