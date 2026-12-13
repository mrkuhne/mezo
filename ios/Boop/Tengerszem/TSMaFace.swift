import SwiftUI
import BoopCore
import BoopDesign

// The Tengerszem face of Ma (design experiment `mezo-r36n9.432`, round 2). `MaPage` keeps its state, loaders, sheets,
// covers and destinations; this only draws them. Top to bottom, on the sage lake photograph:
//  · the day's verdict in bold sans straight on the photo, then the „Mai állapot" progress panel: Regeneráció as the
//    big number, Terhelés and Alvás as nested glass tiles (each opens its score page)
//  · „Atlas üzenete" panel (serif note, time + sun illustration, „Beszéljük meg") and „Atlas a tegnapról" as a photo card
//  · „A mai napod" panel (three rows on inner glass) and the „Idővonal" panel; the existing weekly / Szokások / Rutin /
//    Szakértők components follow in the host's own section order (`maSections`)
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
            if let brief { tsMessage(brief).id("scene") }
        case .napCarousel:
            if let brief {
                TSMaDayRows(brief: brief, kajaPoints: pastDay == nil ? kaja?.score : nil, today: pastDay == nil,
                            vitals: pastDay == nil ? vitals : nil, onKaja: { onRoom(RoomEntry(.fuel)) },
                            onSport: { onTab(.edzes) }, onHealth: { onTab(.test) })
                    .id("mid")
            }
        case .timeline:
            if let brief {
                TSMaTimeline(entries: dayTimeline(brief),
                             sleepScore: dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) })
                    .id("bottom")
            }
        case .tanulas, .szokasok, .rutinCard, .rutinScene, .szakertok:
            // the existing components, unchanged: the host's own builder, with its closures, ids and zoom sources
            section(s)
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

/// The day's verdict on the photo, then the progress panel: Regeneráció as the big number, Terhelés and Alvás as two
/// nested glass tiles beside it (under it at the accessibility text sizes). Each opens its score page; a past day only
/// shows. (The host gives no per-day levels for the week here, so no bars.)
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
        VStack(alignment: .leading, spacing: TS.gap) {
            greeting
            TSPanel("Mai állapot") {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 12) {
                        if let lead { hero(lead) }
                        ForEach(others) { tile($0) }
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        if let lead { hero(lead).frame(maxWidth: .infinity, alignment: .leading) }
                        VStack(spacing: 10) {
                            ForEach(others) { tile($0) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    @ViewBuilder private var greeting: some View {
        if waiting {
            VStack(alignment: .leading, spacing: 8) { TSBone(230, height: 26); TSBone(150, height: 26) }
                .tsFog()
                .accessibilityHidden(true)
        } else if let headline, !headline.isEmpty {
            Text(headline)
                .font(.system(.title, design: .default).weight(.bold))
                .foregroundStyle(TS.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func figure(_ ring: ScoreRing) -> String { ring.dialText ?? "–" }

    /// Regeneráció: the big number with its label and state.
    private func hero(_ ring: ScoreRing) -> some View {
        Button { onScore(ring.kind) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(ring.kind.title).font(TSType.labelStrong).foregroundStyle(TS.ink2)
                if waiting {
                    TSBone(90, height: 48).tsFog()
                } else {
                    Text(figure(ring))
                        .font(TSType.hero).foregroundStyle(TS.ink)
                        .lineLimit(1).minimumScaleFactor(0.55)
                        .contentTransition(.numericText())
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    if !ring.caption.isEmpty {
                        Text(ring.caption).font(TSType.small).foregroundStyle(TS.ink2)
                            .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: TS.touch)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
        }
        .buttonStyle(TSPressStyle())
        .vkZoomSource(ShellPage.score(ring.kind), radius: TS.rInner)
        .disabled(past)
        .accessibilityHint(hint(ring))
    }

    /// Terhelés / Alvás: a nested glass tile with the number and its note.
    private func tile(_ ring: ScoreRing) -> some View {
        let shape = RoundedRectangle(cornerRadius: TS.rInner, style: .continuous)
        return Button { onScore(ring.kind) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(ring.kind.title).font(TSType.small.weight(.semibold)).foregroundStyle(TS.ink2)
                if waiting {
                    TSBone(50, height: 22).tsFog()
                } else {
                    Text(figure(ring)).font(TSType.number).foregroundStyle(TS.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    if !ring.caption.isEmpty {
                        Text(ring.caption).font(TSType.small).foregroundStyle(TS.ink2)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: TS.touch, alignment: .leading)
            .tsGlass(in: shape, .inner)
            .contentShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
        }
        .buttonStyle(TSPressStyle())
        .vkZoomSource(ShellPage.score(ring.kind), radius: TS.rInner)
        .disabled(past)
        .accessibilityHint(hint(ring))
    }

    private func hint(_ ring: ScoreRing) -> String {
        past ? "A részletek a mai napnál nyílnak meg"
             : "Megnyitja \(ring.kind == .alvas ? "az" : "a") \(ring.kind.title) részleteit"
    }
}

// MARK: - Atlas's message

/// „Atlas üzenete": its words in serif, the time beside a small painted sun, the way into the chat; and „Atlas a
/// tegnapról" as a photo card when yesterday's review exists.
struct TSMaMessage: View {
    let text: String
    let time: String
    let yesterday: String?
    let onChat: () -> Void
    let onYesterday: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSPanel("Atlas üzenete") {
                TSAtlasNote(text)
                    .accessibilityLabel("Atlas üzenete: \(text)")
                HStack(spacing: 12) {
                    TSIllustration(.sun, radius: 14).frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Elkészült").font(TSType.small).foregroundStyle(TS.ink3)
                        Text(time).font(TSType.numberS).foregroundStyle(TS.ink)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
                .accessibilityElement(children: .combine)
                TSButton("Beszéljük meg", kind: .secondary, icon: "bubble.left.and.bubble.right", action: onChat)
                    .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            }
            if let yesterday {
                TSPhotoCard(image: nil, eyebrow: "Tegnap", title: "Atlas a tegnapról", subtitle: yesterday,
                            symbol: "arrow.right", height: 150, fallback: .naplo, action: onYesterday)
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
