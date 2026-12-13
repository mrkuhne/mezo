import SwiftUI
import BoopCore
import BoopDesign

// **Ma in the Csillagkép look** (`mezo-r36n9.436`). One question — „Mit kell ma tudnom?" — answered in three depths:
// the sphere with the day's three scores and Atlas' sentence (glance), the day's three lenses and the standing cards
// (explore), and the shipped pages behind every tap (deep). It is a face only: every value, state, sheet and route
// is `MaPage`'s own; the section order still comes from `maSections`.

extension ScoreKind {
    var ckHue: Color {
        switch self { case .terheles: CK.amber; case .regeneracio: CK.mint; case .alvas: CK.sleep }
    }
}

extension MaPage {
    private var ckShown: Date { pastDay ?? Date() }

    var ckFace: some View {
        CKPage(tab: .ma, dateLine: CKWeek.shortLine(ckShown), active: ckActive, onCompactTap: { calendarOpen = true }) {
            CKHeader(page: "Ma", dateLine: CKWeek.dateLine(ckShown),
                     days: CKWeek.days(selected: ckShown, mark: { $0 == CKWeek.ymd(Date()) ? .now : .none }),
                     hue: CK.cyan,
                     onCalendar: { calendarOpen = true },
                     onPick: { ymd in pick(CKWeek.date(ymd)) },
                     onWeek: { step in pick(CKWeek.shifted(ckShown, weeks: step)) },
                     onToday: pastDay == nil ? nil : { pick(nil) },
                     actions: [CKHeaderAction("person", label: "Fiók", action: openAccount)])
        } content: {
            VStack(alignment: .leading, spacing: CK.section) {
                ckHero
                VStack(alignment: .leading, spacing: CK.section) {
                    if waiting { CKMaLoading().transition(.opacity) }
                    ForEach(sections, id: \.self) { ckSection($0) }
                    if brief == nil, !waiting, pastDay == nil, problemNote == nil {
                        ckEmpty(napEmptyState(link))
                    }
                }
                .padding(.horizontal, CK.margin)
            }
            .padding(.top, 10)
        }
        .onChange(of: ckDay?.ymd, initial: true) { _, shared in
            if shared != pastDay.map(CKWeek.ymd) { pick(shared.flatMap(CKWeek.date)) }
        }
        .onChange(of: pastDay) { _, d in ckDay?.share(d.map(CKWeek.ymd), today: CKWeek.ymd(Date())) }
    }

    // MARK: glance — the sphere and the three scores

    private var ckHero: some View {
        let rings = dailyScores(brief)
        return HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(rings) { ring in
                    Button { onScore(ring.kind) } label: { CKScoreLine(ring: ring, waiting: waiting) }
                        .buttonStyle(CKPressStyle())
                        .vkZoomSource(ShellPage.score(ring.kind), radius: 18)
                        .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
                        .disabled(pastDay != nil)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            CKArmillary(orbits: rings.map { r in
                CKOrbitValue(id: r.kind.rawValue, value: r.fraction,
                             band: r.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) }, hue: r.kind.ckHue)
            }, turning: ckActive)
            .containerRelativeFrame(.horizontal) { w, _ in min(w * 0.52, 236) }
            .offset(x: 22)
            .accessibilityHidden(true)
        }
        .padding(.leading, CK.margin)
    }

    // MARK: sections

    @ViewBuilder private func ckSection(_ s: MaSection) -> some View {
        switch s {
        case .problem:
            if let note = problemNote {
                CKNotice(.problem, title: note, action: "Újra") {
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                }
            }
        case .boop:
            if let brief { ckMessage(brief) }
        case .napCarousel:
            if let brief { ckLenses(brief) }
        case .timeline:
            if let brief { CKMaTimeline(entries: dayTimeline(brief), brief: brief).id("bottom") }
        case .szokasok, .rutinCard, .rutinScene, .szakertok, .tanulas:
            // standing cards: the shipped components, wired exactly as on the shipped page
            section(s)
        }
    }

    private func ckMessage(_ brief: Brief) -> some View {
        let head = maiCopy(brief, .forma).headline
        let text = brief.brief.map(\.text).joined(separator: " ")
        return CKMaMessage(title: head.isEmpty ? "Atlas üzenete" : head,
                           text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                           time: maClock(brief.generatedAt), today: pastDay == nil,
                           yesterday: yesterdayReview?.preview,
                           onYesterday: { yesterdayOpen = yesterdayReview }, onAsk: onChat)
            .id("scene")
    }

    private func ckLenses(_ brief: Brief) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            CKSectionHead(pastDay == nil ? "A mai napod" : "Ez a nap")
            CKMaFoodLens(day: brief.day, points: pastDay == nil ? kaja?.score : nil) { onRoom(RoomEntry(.fuel)) }
            CKMaMoveLens(brief: brief, today: pastDay == nil) { onTab(.edzes) }
            if pastDay == nil {
                CKMaHealthLens(vitals: vitals) { onTab(.test) }
            }
        }
        .id("mid")
    }

    private func ckEmpty(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return CKNotice(.empty, title: copy.title, text: copy.sentence, action: copy.action) {
            switch state {
            case .notConnected: connecting = true
            case .offline, .syncFailed: Task { await link?.syncNow() }
            default: break
            }
        }
    }
}

// MARK: - pieces

/// One score beside the sphere: its orbit's colour, its name, the number, and the line under it.
private struct CKScoreLine: View {
    let ring: ScoreRing
    let waiting: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Capsule().fill(ring.kind.ckHue).frame(width: 3, height: 40).padding(.top, 4)
                .shadow(color: ring.kind.ckHue.opacity(0.6), radius: 4)
            VStack(alignment: .leading, spacing: 0) {
                Text(ring.kind.title).ckLabel(CK.ink2)
                CKNumber(ring.percent.map { "\($0)" } ?? "–", unit: ring.percent == nil ? nil : "%", size: 32)
                if waiting { CKBone(width: 70, height: 9).padding(.top, 6) } else {
                    Text(ring.caption).font(.caption).foregroundStyle(CK.ink2)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .padding(.vertical, 5)
        .contentShape(.rect)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
        .accessibilityAddTraits(.isButton)
    }
}

/// Atlas' sentence for the day, on the open sky: the headline large, the rest folded to four lines until asked for.
private struct CKMaMessage: View {
    let title: String
    let text: String
    let time: String
    let today: Bool
    let yesterday: String?
    let onYesterday: () -> Void
    let onAsk: () -> Void
    @State private var open = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                CKAtlasMark(size: 13)
                Text("Atlas · \(time)").ckLabel(CK.ink2)
            }
            Text(title)
                .font(.ckDisplay(27, .regular, relativeTo: .title2))
                .foregroundStyle(CK.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(text).ckBody()
                .lineLimit(open ? nil : 4)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Kérdezz rá", action: onAsk).buttonStyle(CKPrimaryButtonStyle(compact: true))
                    .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
                if text.count > 190 {
                    Button(open ? "Kevesebb" : "Tovább olvasom") {
                        withAnimation(CK.motion(CK.component, reduce: reduce)) { open.toggle() }
                    }
                    .buttonStyle(CKSecondaryButtonStyle(compact: true))
                }
            }
            .padding(.top, 2)
            if today, let yesterday {
                Button(action: onYesterday) {
                    HStack(spacing: 12) {
                        CKNode(.done, hue: CK.violet, size: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Atlas a tegnapodról").font(.subheadline.weight(.semibold)).foregroundStyle(CK.ink)
                            Text(yesterday).font(.footnote).foregroundStyle(CK.ink2).lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
                    }
                    .padding(.vertical, 12)
                    .frame(minHeight: CK.hit)
                    .contentShape(.rect)
                }
                .buttonStyle(CKPressStyle())
                .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
                .overlay(alignment: .top) { Rectangle().fill(CK.hairline).frame(height: 1) }
            }
        }
        .padding(.leading, 18)
        .overlay(alignment: .leading) {
            Capsule().fill(CK.light).frame(width: 2).padding(.vertical, 2)
        }
    }
}

/// A day lens: an instrument on the left, the words, and where it leads. The whole row is the button.
private struct CKLens<Instrument: View, Content: View>: View {
    let label: String
    let hint: String
    let spoken: String
    let action: () -> Void
    @ViewBuilder let instrument: Instrument
    @ViewBuilder let content: Content

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 16) {
                instrument.frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 6) {
                    Text(label).ckLabel()
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
            }
            .padding(16)
            .ckPanel()
            .contentShape(.rect)
        }
        .buttonStyle(CKPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

private struct CKMaFoodLens: View {
    let day: Brief.Day
    let points: Int?
    let onOpen: () -> Void

    var body: some View {
        CKLens(label: "Étel", hint: "Megnyitja az Étel oldalt",
               spoken: "Étel: \(day.kcalSoFar) a \(day.kcalTarget) kilokalóriából. Fehérje \(day.proteinG) gramm, szénhidrát \(day.carbsG) gramm, zsír \(day.fatG) gramm\(points.map { ". \($0) pont" } ?? "")",
               action: onOpen) {
            CKOrbit(value: Double(day.kcalSoFar) / Double(max(day.kcalTarget, 1)), hue: CK.gold, line: 4) {
                if let points {
                    VStack(spacing: -2) {
                        Text("\(points)").font(.ckFixed(19, .medium)).foregroundStyle(CK.ink)
                        Text("pont").font(.ckFixed(9.5)).foregroundStyle(CK.ink3)
                    }
                }
            }
        } content: {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                CKNumber(maThousands(day.kcalSoFar), size: 26)
                Text("/ \(maThousands(day.kcalTarget)) kcal").font(.footnote).foregroundStyle(CK.ink2)
            }
            HStack(spacing: 10) {
                macro("F", day.proteinG, Double(day.proteinG) / max(Double(day.proteinTarget), 1), CK.cyan)
                macro("Sz", day.carbsG, Double(day.carbsG) / max(Double(day.kcalTarget) * 0.5 / 4, 1), CK.gold)
                macro("Zs", day.fatG, Double(day.fatG) / max(Double(day.kcalTarget) * 0.3 / 9, 1), CK.rose)
            }
        }
    }

    private func macro(_ letter: String, _ grams: Int, _ share: Double, _ hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                Text(letter).font(.caption2.weight(.semibold)).foregroundStyle(hue)
                Text("\(grams) g").font(.caption).monospacedDigit().foregroundStyle(CK.ink2)
            }
            CKMeter(value: share, hue: hue, height: 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CKMaMoveLens: View {
    let brief: Brief
    let today: Bool
    let onOpen: () -> Void

    var body: some View {
        let d = brief.day, item = MaSportItem.of(brief)
        CKLens(label: "Mozgás", hint: "Megnyitja az Edzés oldalt", spoken: MaSportItem.spoken(brief), action: onOpen) {
            ZStack {
                CKOrbit(value: d.steps.map { Double($0) / Double(max(d.stepsGoal, 1)) }, hue: CK.amber, line: 4)
                Image(systemName: item?.done == true ? "checkmark" : item == nil ? "moon" : "figure.strengthtraining.traditional")
                    .font(.system(size: 19, weight: .light)).foregroundStyle(item?.done == true ? CK.mint : CK.ink)
            }
        } content: {
            Text(item?.title ?? "Ma pihenőnap")
                .font(.ckDisplay(20, .regular, relativeTo: .headline)).foregroundStyle(CK.ink).lineLimit(2)
            HStack(spacing: 8) {
                if let t = item?.time { CKChip(t, hue: CK.amber) }
                if let item, !item.detail.isEmpty { Text(item.detail).font(.footnote).foregroundStyle(CK.ink2).lineLimit(1) }
            }
            HStack(spacing: 10) {
                if let item, item.done {
                    CKStatus("Kész", tone: .good)
                } else if item != nil, today {
                    Text("Indítás").font(.footnote.weight(.semibold)).foregroundStyle(CK.onLight)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background { Capsule().fill(CK.lightFill) }
                }
                if let steps = d.steps {
                    Text("\(maThousands(steps)) lépés").font(.footnote).monospacedDigit().foregroundStyle(CK.ink2)
                }
            }
        }
    }
}

private struct CKMaHealthLens: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let lens = MaHealthLens(vitals: vitals, suly: suly, brief: morning?.brief)
        CKLens(label: "Egészség", hint: "Megnyitja a Test oldalt",
               spoken: "Egészségfigyelő: \(lens.headline). \(lens.sub)", action: onOpen) {
            CKOrbit(value: lens.summary.map { Double($0.normal) / Double(max($0.checked, 1)) }, hue: CK.mint, line: 4) {
                if let s = lens.summary {
                    Text("\(s.normal)/\(s.checked)").font(.ckFixed(17, .medium)).foregroundStyle(CK.ink)
                }
            }
        } content: {
            if lens.waiting {
                CKBone(width: 180, height: 16); CKBone(width: 220, height: 10)
            } else {
                Text(lens.headline).font(.ckDisplay(20, .regular, relativeTo: .headline)).foregroundStyle(CK.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(lens.sub).font(.footnote).foregroundStyle(CK.ink2).lineLimit(3)
            }
        }
        .task(id: suly != nil) {
            // as on the shipped slide: the weight snapshot is read a moment after launch, never during it
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }
}

/// The day's stations on one line: time, a point of light (hollow while only planned), what happened.
private struct CKMaTimeline: View {
    let entries: [TimelineEntry]
    let brief: Brief

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CKSectionHead("Idővonal")
            if entries.isEmpty {
                Text("Ma még nem történt semmi.").ckBody()
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(entries) { e in row(e) }
                }
                .background(alignment: .leading) {
                    Rectangle().fill(CK.hairline).frame(width: 1).padding(.leading, 57.5).padding(.vertical, 18)
                }
            }
        }
    }

    private func row(_ e: TimelineEntry) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(e.time).font(.ckFixed(14)).monospacedDigit().foregroundStyle(CK.ink3).frame(width: 44, alignment: .leading)
            CKNode(e.planned ? .planned : .done, hue: hue(e.kind), size: 11)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            VStack(alignment: .leading, spacing: 3) {
                Text(e.title).font(.subheadline.weight(.medium)).foregroundStyle(e.planned ? CK.ink2 : CK.ink)
                if !e.detail.isEmpty { Text(e.detail).font(.footnote).foregroundStyle(CK.ink2) }
                if let m = meal(e) {
                    // energy and protein in the kit's macro marks (never a „kcal · g fehérje" sentence)
                    HStack(spacing: 12) {
                        Text("\(m.kcal) kcal").foregroundStyle(CK.gold)
                        HStack(spacing: 3) { Text("F").fontWeight(.semibold); Text("\(m.proteinG) g") }.foregroundStyle(CK.cyan)
                    }
                    .font(.footnote).monospacedDigit()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(m.kcal) kilokalória, \(m.proteinG) gramm fehérje")
                }
                if e.kind == .sleep, let night {
                    Text("Alvás \(night) pont").font(.footnote).monospacedDigit().foregroundStyle(CK.sleep)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private func hue(_ k: TimelineEntry.Kind) -> Color {
        switch k {
        case .sleep, .bedtime: CK.sleep
        case .meal: CK.gold
        case .workout: CK.amber
        case .sport: CK.sky
        case .checkin: CK.rose
        }
    }

    /// A meal's own numbers and the night's score — the same two extras the shipped timeline carries.
    private func meal(_ e: TimelineEntry) -> (kcal: Int, proteinG: Int)? {
        guard e.kind == .meal, let i = Int(e.id.dropFirst("meal-".count)), brief.day.meals.indices.contains(i) else { return nil }
        let m = brief.day.meals[i]
        return (m.kcal, m.proteinG)
    }

    private var night: Int? {
        dailyScores(brief).first(where: { $0.kind == .alvas })?.percent.map { min($0, 100) }
    }
}

/// While the first brief is on its way: the shape of the message and two lenses, no numbers.
private struct CKMaLoading: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CKBone(width: 90, height: 10)
            CKBone(width: 240, height: 24)
            CKBone(); CKBone(); CKBone(width: 200)
            CKBone(height: 84).padding(.top, 10)
            CKBone(height: 84)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap betöltése folyamatban")
    }
}
