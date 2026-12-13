import SwiftUI
import BoopCore
import BoopDesign

// **Ma in the Harmat look** (`mezo-r36n9.433`). The page keeps its state, loading, routes and sheets (`MaPage`); this
// file is only its face. Role: „Mit kell ma tudnom, és mire érdemes figyelnem?" Glance = Atlas's sentence and the three
// scores; explore = what Atlas says, the day's three areas, habits, Rutin, experts; deep = the timeline and every door.

extension MaPage {
    private var hmToday: String { HarmatDate.string(Date()) }
    private var hmSelected: String { pastDay.map(HarmatDate.string) ?? hmToday }

    /// The ground's warmth is the day's own balance: load against recovery (no new metric — the two scores).
    private var hmWarmth: Double {
        let rings = dailyScores(brief)
        guard let load = rings.first(where: { $0.kind == .terheles })?.percent,
              let rest = rings.first(where: { $0.kind == .regeneracio })?.percent else { return 0.5 }
        return min(0.9, max(0.1, 0.5 + Double(min(load, 120) - rest) / 220))
    }

    var harmatFace: some View {
        HMPage(page: "Ma", dateChip: HarmatDate.chip(pastDay ?? Date()), warmth: hmWarmth, onCalendar: { calendarOpen = true }) {
            HMHeader(page: "Ma", dateLine: HarmatDate.line(pastDay ?? Date(), today: pastDay == nil),
                     days: harmatWeek(selected: hmSelected, today: hmToday),
                     onPick: { day in if day <= hmToday { pick(day == hmToday ? nil : HarmatDate.date(day)) } },
                     onWeek: { step in
                         guard let to = HarmatDate.shifted(hmSelected, weeks: step, latest: hmToday) else { return }
                         pick(to == hmToday ? nil : HarmatDate.date(to))
                     },
                     onCalendar: { calendarOpen = true }) {
                HMRoundButton("person.crop.circle", label: "Fiók") { openAccount() }
            }
        } content: {
            VStack(spacing: 24) {
                hmHero.hmAppear(0)
                if waiting { HMSkeleton("A nap betöltése folyamatban").transition(.opacity) }
                ForEach(Array(sections.enumerated()), id: \.element) { i, s in
                    hmSection(s).hmAppear(i + 1)
                }
                if brief == nil, !waiting, pastDay == nil, problemNote == nil {
                    hmEmpty(napEmptyState(link)).padding(.horizontal, HM.margin)
                }
            }
            .padding(.top, 20)
        }
        .onChange(of: harmatDay?.picked, initial: true) { _, day in
            guard day != (pastDay.map(HarmatDate.string)) else { return }
            if let day, day < hmToday { pick(HarmatDate.date(day)) } else if pastDay != nil { pick(nil) }
        }
        .onChange(of: pastDay) { _, d in harmatDay?.picked = d.map(HarmatDate.string) }
    }

    // MARK: Glance — Atlas's sentence and the three scores

    private var hmHero: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let brief {
                Button(action: onChat) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 7) {
                            HMDew(size: 18, live: true)
                            Text(pastDay == nil ? "Atlas · ma \(maClock(brief.generatedAt))" : "Atlas · \(maClock(brief.generatedAt))")
                                .font(.hmCaption).foregroundStyle(HM.ink3)
                        }
                        HMVerdict([HMWord(maiCopy(brief, .forma).headline)])
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(HMPress(tick: false))
                .accessibilityLabel("Atlas üzenete: \(maiCopy(brief, .forma).headline)")
                .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            } else if pastDay != nil {
                Button { pick(nil) } label: {
                    Label("Vissza a mai napra", systemImage: "arrow.uturn.left").font(.hmLabel).foregroundStyle(HM.emeraldText)
                        .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(HM.mintSoft))
                }
                .buttonStyle(HMPress())
            }
            HStack(alignment: .top, spacing: 6) {
                ForEach(dailyScores(brief)) { ring in
                    Button { onScore(ring.kind) } label: { HarmatScoreDial(ring: ring, waiting: waiting) }
                        .buttonStyle(HMPress())
                        .vkZoomSource(ShellPage.score(ring.kind), radius: 46)
                        .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
                        .disabled(pastDay != nil)
                }
            }
            if brief != nil, pastDay != nil {
                Button { pick(nil) } label: {
                    Label("Vissza a mai napra", systemImage: "arrow.uturn.left").font(.hmLabel).foregroundStyle(HM.emeraldText)
                        .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(HM.mintSoft))
                }
                .buttonStyle(HMPress())
            }
        }
        .padding(.horizontal, HM.margin)
    }

    // MARK: Sections, in the order `maSections` gives

    @ViewBuilder private func hmSection(_ s: MaSection) -> some View {
        switch s {
        case .problem:
            if let note = problemNote { hmProblem(note).padding(.horizontal, HM.margin) }
        case .boop:
            if let brief { hmAtlas(brief).padding(.horizontal, HM.margin) }
        case .napCarousel:
            if let brief { hmAreas(brief) }
        case .timeline:
            if let brief { hmTimeline(brief) }
        case .tanulas, .szokasok, .rutinScene, .rutinCard, .szakertok:
            // these blocks keep their own working implementation for now; the look's ground and ink reach them
            // through the re-tinted tokens
            section(s).padding(.horizontal, 16)
        }
    }

    /// What Atlas says about the day, and the door to talk about it.
    private func hmAtlas(_ brief: Brief) -> some View {
        let text = brief.brief.map(\.text).joined(separator: " ")
        return VStack(alignment: .leading, spacing: 14) {
            Text(text.isEmpty ? "Még gyűjtöm a mai képet." : text)
                .font(.body).foregroundStyle(HM.ink2).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                HMPillButton("Beszéljük meg", symbol: "arrow.right", kind: .go, action: onChat)
                    .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
                Spacer(minLength: 0)
            }
            if let review = yesterdayReview {
                Rectangle().fill(HM.hairline).frame(height: 1)
                Button { yesterdayOpen = review } label: {
                    HMRow("moon.stars.fill", tone: .sleep, title: "Atlas a tegnapodról", line: review.preview) {
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(HM.ink3)
                    }
                }
                .buttonStyle(HMPress())
                .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hmPanel()
    }

    /// The day's three areas: food, movement, health — each a door to its own main page.
    private func hmAreas(_ brief: Brief) -> some View {
        VStack(spacing: 12) {
            HMSectionHead(pastDay == nil ? "A mai napod" : "A nap")
            VStack(spacing: 12) {
                hmFood(brief)
                HStack(alignment: .top, spacing: 12) {
                    hmMove(brief)
                    if pastDay == nil { HarmatMaHealthTile(vitals: vitals) { onTab(.test) } }
                }
            }
            .padding(.horizontal, HM.margin)
        }
    }

    private func hmFood(_ brief: Brief) -> some View {
        let d = brief.day
        let left = d.kcalTarget - d.kcalSoFar
        let share = d.kcalTarget > 0 ? Double(d.kcalSoFar) / Double(d.kcalTarget) : 0
        let points = pastDay == nil ? kaja?.score : nil
        return Button { onRoom(RoomEntry(.fuel)) } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    HMIcon("fork.knife", tone: .warm)
                    Text("Étel").font(.hmHeadline).foregroundStyle(HM.ink)
                    Spacer(minLength: 8)
                    if let points { HMChip("\(points) pont", symbol: "sparkles", tone: .good) }
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(HM.ink3)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(maThousands(d.kcalSoFar)).font(.hmNumberXL).foregroundStyle(HM.ink).contentTransition(.numericText())
                    Text("/ \(maThousands(d.kcalTarget)) kcal").font(.subheadline.weight(.medium)).foregroundStyle(HM.ink3)
                    Spacer(minLength: 4)
                    Text(left >= 0 ? "még \(maThousands(left))" : "\(maThousands(-left)) fölötte")
                        .font(.hmLabel).foregroundStyle(left >= 0 ? HM.emeraldText : HM.coralText)
                }
                HMMeter(share, tone: .warm)
                HStack(spacing: 14) {
                    hmMacro("Fehérje", d.proteinG, target: d.proteinTarget, tone: HM.rose)
                    hmMacro("Szénhidrát", d.carbsG, target: Int(Double(d.kcalTarget) * 0.5 / 4), tone: HM.amber)
                    hmMacro("Zsír", d.fatG, target: Int(Double(d.kcalTarget) * 0.3 / 9), tone: HM.sky)
                }
            }
            .hmPanel()
        }
        .buttonStyle(HMPress())
        .vkZoomSource(ShellPage.room(RoomEntry(.fuel)), radius: HM.rPanel)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étel: \(d.kcalSoFar) a \(d.kcalTarget) kalóriából, fehérje \(d.proteinG) gramm")
        .accessibilityHint("Megnyitja az Étel oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private func hmMacro(_ name: String, _ grams: Int, target: Int, tone: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(grams)").font(.hmNumberS).foregroundStyle(HM.ink)
                Text("/ \(target) g").font(.caption2.weight(.medium)).foregroundStyle(HM.ink3)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(HM.track)
                    Capsule().fill(tone).frame(width: max(5, geo.size.width * min(1, target > 0 ? Double(grams) / Double(target) : 0)))
                }
            }
            .frame(height: 5)
            Text(name).font(.caption2.weight(.medium)).foregroundStyle(HM.ink3).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Gym first, then the day's sport, else a rest day — the same choice the shipped slide makes.
    private func hmMove(_ brief: Brief) -> some View {
        let d = brief.day
        var title = "Ma pihenőnap", detail = "", time: String?, done = false, gym = true, has = false
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            title = s.title
            detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            time = s.time ?? s.plannedTime; done = s.done; has = true
        } else if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            title = SportKind(wire: sp.sport).name; detail = minutes.map { "\($0) perc" } ?? ""
            time = sp.time; done = sp.done; gym = false; has = true
        }
        return Button { onTab(.edzes) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    HMIcon(gym ? "dumbbell.fill" : "figure.run", tone: .good, size: 36)
                    Spacer(minLength: 0)
                    if let time { Text(time).font(.hmCaption).monospacedDigit().foregroundStyle(HM.ink3) }
                }
                Text(title).font(.hmHeadline).foregroundStyle(HM.ink).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(HM.ink3).lineLimit(2) }
                if let steps = d.steps {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(maThousands(steps)) lépés").font(.caption.weight(.semibold)).foregroundStyle(HM.ink2)
                        HMMeter(d.stepsGoal > 0 ? Double(steps) / Double(d.stepsGoal) : 0, tone: .good, height: 6)
                    }
                }
                Spacer(minLength: 0)
                if done {
                    HMChip("Kész", symbol: "checkmark", selected: true)
                } else if has, pastDay == nil {
                    HMChip("Indítás", symbol: "play.fill", tone: .good)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
            .hmPanel(padding: 16)
        }
        .buttonStyle(HMPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mozgás: \(title)\(detail.isEmpty ? "" : ", \(detail)")\(done ? ", kész" : "")")
        .accessibilityHint("Megnyitja az Edzés oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private func hmTimeline(_ brief: Brief) -> some View {
        let entries = dayTimeline(brief)
        let alvas = dailyScores(brief).first { $0.kind == .alvas }?.percent
        return VStack(spacing: 12) {
            HMSectionHead("Idővonal")
            VStack(alignment: .leading, spacing: 0) {
                if entries.isEmpty {
                    Text("Ma még nem történt semmi.").font(.subheadline).foregroundStyle(HM.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                    HStack(alignment: .top, spacing: 12) {
                        Text(e.time).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(HM.ink3)
                            .frame(width: 42, alignment: .leading).padding(.top, 9)
                        VStack(spacing: 0) {
                            Image(systemName: e.kind.symbol).font(.caption2.weight(.bold))
                                .foregroundStyle(e.planned ? HM.ink3 : e.kind.hmTone == .plain ? HM.ink2 : e.kind.hmTone.text)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(e.planned ? HM.tile : e.kind.hmTone.soft))
                                .overlay(Circle().strokeBorder(e.planned ? HM.hairline : .clear, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                            if i < entries.count - 1 { Rectangle().fill(HM.hairline).frame(width: 1.5).frame(minHeight: 18) }
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.title).font(.subheadline.weight(.semibold)).foregroundStyle(e.planned ? HM.ink2 : HM.ink)
                            if !e.detail.isEmpty {
                                Text(e.detail).font(.footnote).foregroundStyle(HM.ink3).fixedSize(horizontal: false, vertical: true)
                            }
                            if let chips = hmChips(e, brief: brief, alvas: alvas) {
                                HStack(spacing: 6) { ForEach(chips, id: \.0) { HMChip($0.0, tone: $0.1) } }.padding(.top, 3)
                            }
                        }
                        .padding(.top, 6).padding(.bottom, 14)
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .hmPanel()
            .padding(.horizontal, HM.margin)
        }
    }

    /// A meal's kcal and protein, the night's score: the same extras the shipped timeline shows.
    private func hmChips(_ e: TimelineEntry, brief: Brief, alvas: Int?) -> [(String, HMTone)]? {
        switch e.kind {
        case .meal:
            guard e.id.hasPrefix("meal-"), let i = Int(e.id.dropFirst(5)), brief.day.meals.indices.contains(i) else { return nil }
            let m = brief.day.meals[i]
            return [("\(m.kcal) kcal", .warm), ("\(m.proteinG) g fehérje", .plain)]
        case .sleep:
            return alvas.map { [("\(min($0, 100)) %", .sleep)] }
        default: return nil
        }
    }

    private func hmProblem(_ note: String) -> some View {
        HMNotice(symbol: "wifi.exclamationmark", title: note, line: "Amit látsz, az a legutóbbi mentett állapot.", tone: .warm,
                 actionTitle: "Újra") {
            if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
        }
    }

    private func hmEmpty(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return HMNotice(symbol: "sun.horizon.fill", title: copy.title, line: copy.sentence, tone: .good,
                        actionTitle: copy.action) {
            switch state {
            case .notConnected: connecting = true
            case .offline, .syncFailed: Task { await link?.syncNow() }
            default: break
            }
        }
    }
}

/// The health watch on Ma: how many of the watched values sit in the usual range — the door to Test. Today only.
struct HarmatMaHealthTile: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gap.0
        let sub = summary.map(maHealthSub) ?? gap.1
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    HMIcon("heart.fill", tone: .good, size: 36)
                    Spacer(minLength: 0)
                    if let summary {
                        HMRing(Double(summary.normal) / Double(max(summary.checked, 1)), tone: .good, width: 5) {
                            Text("\(summary.normal)/\(summary.checked)").font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(HM.ink)
                        }
                        .frame(width: 42, height: 42)
                    }
                }
                Text(headline).font(.hmHeadline).foregroundStyle(HM.ink).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                Text(sub).font(.caption).foregroundStyle(HM.ink3).lineLimit(3)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
            .hmPanel(padding: 16)
        }
        .buttonStyle(HMPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(headline). \(sub)")
        .accessibilityHint("Megnyitja a Test oldalt")
        .accessibilityAddTraits(.isButton)
        // the scale's values count too: read the weight snapshot once, after the page has settled
        .task(id: suly != nil) {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }

    /// Why there is no summary yet — the shipped slide's own words.
    private var gap: (String, String) {
        guard let vitals, vitals.loaded else { return ("Betöltöm…", "Az Egészség adataidat olvasom.") }
        if vitals.unavailable { return ("Nem látom az Egészség adataidat", "Ha az óra és az Egészség app adatot ad, itt látod.") }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) {
            return ("Az éjszakáról még nincs mérés", "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e.")
        }
        if let have = watched.compactMap(\.calibrating?.have).max() {
            return ("Még tanulom a szokásodat", "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos.")
        }
        return ("Nem látom az Egészség adataidat", "Ha az óra és az Egészség app adatot ad, itt látod.")
    }
}
