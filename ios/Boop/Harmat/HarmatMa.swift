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
                     onCalendar: { calendarOpen = true })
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
            hmStatus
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

    /// Round 2 (the reference's "Today's progress"): Regeneráció as the one big ring, the other two scores, the
    /// day's training and food as a list of doors beside it. Every score still opens its own details.
    private var hmStatus: some View {
        let rings = dailyScores(brief)
        let big = rings.first { $0.kind == .regeneracio } ?? rings.first
        let rest = rings.filter { $0.kind != big?.kind }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(pastDay == nil ? "Mai állapot" : "A nap állapota").font(.hmHeadline).foregroundStyle(HM.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if waiting { HMBone(60, height: 10) }
            }
            HStack(alignment: .center, spacing: 16) {
                if let big {
                    Button { onScore(big.kind) } label: {
                        HMRing(big.fraction ?? 0, tone: big.kind.hmTone, width: 11) {
                            VStack(spacing: 0) {
                                HStack(alignment: .firstTextBaseline, spacing: 1) {
                                    Text(big.percent.map(String.init) ?? "–").font(.hmNumberL).foregroundStyle(HM.ink)
                                        .contentTransition(.numericText())
                                    Text("%").font(.hmCaption).foregroundStyle(HM.ink3)
                                }
                                Text(big.kind.title).font(.caption2.weight(.medium)).foregroundStyle(HM.ink3)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .padding(8)
                        }
                        .frame(width: 116, height: 116)
                    }
                    .buttonStyle(HMPress())
                    .vkZoomSource(ShellPage.score(big.kind), radius: 58)
                    .disabled(pastDay != nil)
                    .accessibilityLabel(big.accessibility)
                    .accessibilityHint("Megnyitja a \(big.kind.title) részleteit")
                }
                VStack(spacing: 0) {
                    ForEach(Array(rest.enumerated()), id: \.element.id) { i, ring in
                        if i > 0 { Rectangle().fill(HM.hairline).frame(height: 1) }
                        Button { onScore(ring.kind) } label: {
                            hmStatusRow(symbol: ring.kind == .alvas ? "moon.fill" : "bolt.fill", tone: ring.kind.hmTone,
                                        label: ring.kind.title, value: ring.percent.map { "\($0) %" } ?? "–", note: ring.caption)
                        }
                        .buttonStyle(HMPress())
                        .vkZoomSource(ShellPage.score(ring.kind), radius: HM.rTile)
                        .disabled(pastDay != nil)
                        .accessibilityLabel(ring.accessibility)
                        .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
                    }
                    if let brief {
                        Rectangle().fill(HM.hairline).frame(height: 1)
                        Button { onTab(.edzes) } label: {
                            hmStatusRow(symbol: "dumbbell.fill", tone: .good, label: "Edzés", value: hmMoveValue(brief), note: nil)
                        }
                        .buttonStyle(HMPress())
                        .accessibilityHint("Megnyitja az Edzés oldalt")
                        Rectangle().fill(HM.hairline).frame(height: 1)
                        Button { onRoom(RoomEntry(.fuel)) } label: {
                            hmStatusRow(symbol: "flame.fill", tone: .warm, label: "Energia",
                                        value: "\(maThousands(brief.day.kcalSoFar)) kcal", note: nil)
                        }
                        .buttonStyle(HMPress())
                        .accessibilityHint("Megnyitja az Étel oldalt")
                    }
                }
            }
        }
        .hmPanel()
    }

    private func hmStatusRow(symbol: String, tone: HMTone, label: String, value: String, note: String?) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.caption.weight(.bold)).foregroundStyle(tone.text).frame(width: 18)
            VStack(alignment: .leading, spacing: 0) {
                Text(label).font(.footnote.weight(.medium)).foregroundStyle(HM.ink2).lineLimit(1)
                if let note, !note.isEmpty { Text(note).font(.caption2).foregroundStyle(HM.ink3).lineLimit(1) }
            }
            Spacer(minLength: 4)
            Text(value).font(.footnote.weight(.semibold)).foregroundStyle(HM.ink).lineLimit(1).minimumScaleFactor(0.75)
                .monospacedDigit()
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func hmMoveValue(_ brief: Brief) -> String {
        if let s = brief.day.session { return s.done ? "Kész" : (s.time ?? s.plannedTime ?? "Ma") }
        if let sp = brief.day.sport.first { return sp.done ? "Kész" : (sp.time ?? "Ma") }
        return "Pihenőnap"
    }

    /// The reference's quick actions: four doors that already exist in the app, as a 2×2 grid. Today only.
    private func hmQuick(_ brief: Brief) -> some View {
        let d = brief.day
        let left = d.kcalTarget - d.kcalSoFar
        return VStack(alignment: .leading, spacing: 12) {
            Text("Gyors műveletek").font(.hmHeadline).foregroundStyle(HM.ink).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                HMQuickTile("dumbbell.fill", tone: .good, title: "Edzés", line: hmMoveValue(brief)) { onTab(.edzes) }
                HMQuickTile("fork.knife", tone: .warm, title: "Étel",
                            line: left >= 0 ? "még \(maThousands(left)) kcal" : "\(maThousands(-left)) kcal fölötte") {
                    onRoom(RoomEntry(.fuel))
                }
                HMQuickTile("heart.fill", tone: .sleep, title: "Test", line: "Egészségfigyelő") { onTab(.test) }
                HMQuickTile("bubble.left.fill", tone: .water, title: "Atlas", line: "Beszéljük meg", action: onChat)
            }
        }
        .hmPanel()
    }

    /// The weekly lesson in the look's own words: the signed change, the headline, the old → new budget, the week's
    /// usable days as capsule bars, and the two buttons (open / dismiss) the shipped scene keeps.
    private func hmTanulas(_ card: TDWeeklyCard) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onHeti) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        HMIcon("chart.line.uptrend.xyaxis", tone: .sleep, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Heti tanulás").font(.hmHeadline).foregroundStyle(HM.ink)
                            Text(tdWeekRange(card.weekStart)).font(.caption).foregroundStyle(HM.ink3)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(HM.ink3)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(tdSigned(card.stepKcal)).font(.hmNumberXL).foregroundStyle(HM.ink).monospacedDigit()
                        Text("kcal").font(.subheadline.weight(.medium)).foregroundStyle(HM.ink3)
                        Spacer(minLength: 6)
                        HStack(spacing: 6) {
                            Text(tdKcal(card.appliedBaseKcal - card.stepKcal)).strikethrough().foregroundStyle(HM.ink3)
                            Image(systemName: "arrow.right").foregroundStyle(HM.emeraldText)
                            Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(HM.ink)
                        }
                        .font(.footnote.weight(.semibold).monospacedDigit())
                    }
                    Text(tdCardHeadline(card)).font(.subheadline).foregroundStyle(HM.ink2).fixedSize(horizontal: false, vertical: true)
                    HMBars(["H", "K", "Sz", "Cs", "P", "Sz", "V"].enumerated().map { i, d in
                        HMBars.Bar(id: i, value: i < card.usableDays ? 1 : 0.18, label: d, highlighted: i < card.usableDays)
                    }, tone: .good, height: 34)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(card.usableDays) jó nap a hétből")
                    if let line = tdSuspiciousLine(card) {
                        Text(line).font(.footnote).foregroundStyle(HM.ink2).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading).hmTile(padding: 12, tone: .caution)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(HMPress(tick: false))
            .accessibilityHint("Megnyitja a heti tanulást")
            HStack(spacing: 10) {
                HMPillButton("Megnézem", symbol: "arrow.right", kind: .go, wide: true, action: onHeti)
                HMPillButton("Rendben", kind: .quiet, wide: true) { Task { await testadatok?.dismissCard() } }
                    .accessibilityHint("Elrejti a kártyát")
            }
        }
        .hmPanel()
    }

    // MARK: Sections, in the order `maSections` gives

    @ViewBuilder private func hmSection(_ s: MaSection) -> some View {
        switch s {
        case .problem:
            if let note = problemNote { hmProblem(note).padding(.horizontal, HM.margin) }
        case .boop:
            if let brief {
                VStack(spacing: 24) {
                    hmAtlas(brief)
                    if pastDay == nil { hmQuick(brief) }
                }
                .padding(.horizontal, HM.margin)
            }
        case .napCarousel:
            if let brief { hmAreas(brief) }
        case .timeline:
            if let brief { hmTimeline(brief) }
        case .tanulas where aHeted?.cardOpen != true && testadatok?.card != nil:
            if let card = testadatok?.card {
                hmTanulas(card).padding(.horizontal, HM.margin)
                    .vkZoomSource(ShellPage.testadatok(.het), radius: HM.rPanel)
            }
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
                .font(.subheadline).foregroundStyle(HM.ink2).lineSpacing(3)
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
                hmMove(brief)
                hmFood(brief)
                if pastDay == nil { HarmatMaHealthTile(vitals: vitals) { onTab(.test) } }
            }
            .padding(.horizontal, HM.margin)
        }
    }

    /// The reference's nutrition card: the day's kcal against its goal on a coral capsule, and the three macros as
    /// small rings with their grams.
    private func hmFood(_ brief: Brief) -> some View {
        let d = brief.day
        let left = d.kcalTarget - d.kcalSoFar
        let share = d.kcalTarget > 0 ? Double(d.kcalSoFar) / Double(d.kcalTarget) : 0
        let points = pastDay == nil ? kaja?.score : nil
        return Button { onRoom(RoomEntry(.fuel)) } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    Text("Kalória").font(.hmHeadline).foregroundStyle(HM.ink)
                    Spacer(minLength: 8)
                    if let points { HMChip("\(points) pont", symbol: "sparkles", tone: .good) }
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(HM.ink3)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(maThousands(d.kcalSoFar)).font(.hmNumberL).foregroundStyle(HM.ink).contentTransition(.numericText())
                    Text("kcal").font(.subheadline.weight(.medium)).foregroundStyle(HM.ink3)
                    Spacer(minLength: 4)
                    Text("\(maThousands(d.kcalSoFar)) / \(maThousands(d.kcalTarget))").font(.caption.weight(.medium))
                        .foregroundStyle(HM.ink3).monospacedDigit()
                }
                HMMeter(share, tone: .warm, height: 8)
                Text(left >= 0 ? "Még \(maThousands(left)) kcal fér bele" : "\(maThousands(-left)) kcal a cél fölött")
                    .font(.caption.weight(.medium)).foregroundStyle(left >= 0 ? HM.emeraldText : HM.coralText)
                HStack(spacing: 10) {
                    hmMacro("Szénhidrát", d.carbsG, target: Int(Double(d.kcalTarget) * 0.5 / 4), tone: .caution)
                    hmMacro("Fehérje", d.proteinG, target: d.proteinTarget, tone: .warm)
                    hmMacro("Zsír", d.fatG, target: Int(Double(d.kcalTarget) * 0.3 / 9), tone: .water)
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

    private func hmMacro(_ name: String, _ grams: Int, target: Int, tone: HMTone) -> some View {
        VStack(spacing: 6) {
            Text(name).font(.caption2.weight(.medium)).foregroundStyle(HM.ink3).lineLimit(1).minimumScaleFactor(0.8)
            Text("\(grams) g").font(.hmNumberS).foregroundStyle(HM.ink)
            HMMiniRing(target > 0 ? Double(grams) / Double(target) : 0, tone: tone, size: 38)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .hmTileBackground()
    }

    /// The day's training as the reference's photo card: what, when and how long on the left, the athlete (the
    /// profile's sex; the neutral arch when it holds none) on the right. Gym first, then sport, else a rest day.
    private func hmMove(_ brief: Brief) -> some View {
        let d = brief.day
        var title = "Ma pihenőnap", detail = "Mozgás helyett regeneráció", time: String?, done = false, gym = true, has = false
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
        let sex = testadatok?.profile?.sex
        let art = HarmatArt.image(has ? .edzes : .pihen, sex: sex)
        let kicker = [gym ? (has ? "Mai edzés" : "Pihenőnap") : "Mai sport", time].compactMap { $0 }.joined(separator: " · ")
        return HMPhotoCard(kicker: kicker, title: title, line: detail.isEmpty ? nil : detail, image: art, imageHeight: 190,
                           tone: .good, goLabel: has ? "Megnyitom az edzést" : "Megnyitom az Edzés oldalt",
                           action: { onTab(.edzes) }) {
            VStack(alignment: .leading, spacing: 8) {
                if let steps = d.steps {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(maThousands(steps)) lépés").font(.caption.weight(.semibold)).foregroundStyle(HM.ink2)
                        HMMeter(d.stepsGoal > 0 ? Double(steps) / Double(d.stepsGoal) : 0, tone: .good, height: 6)
                            .frame(maxWidth: 150)
                    }
                }
                if done { HMChip("Kész", symbol: "checkmark", selected: true) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mozgás: \(title)\(detail.isEmpty ? "" : ", \(detail)")\(done ? ", kész" : "")")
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
                            if e.kind == .meal, !e.planned, let photo = HarmatArt.food(e.title) {
                                HMPhoto(photo, size: 30)
                            } else {
                            Image(systemName: e.kind.symbol).font(.caption2.weight(.bold))
                                .foregroundStyle(e.planned ? HM.ink3 : e.kind.hmTone == .plain ? HM.ink2 : e.kind.hmTone.text)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(e.planned ? HM.tile : e.kind.hmTone.soft))
                                .overlay(Circle().strokeBorder(e.planned ? HM.hairline : .clear, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                            }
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
            .frame(maxWidth: .infinity, alignment: .topLeading)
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
