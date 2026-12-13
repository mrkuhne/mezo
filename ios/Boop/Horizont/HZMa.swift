import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Horizont — Ma, „Mit kell ma tudnom, és mire érdemes figyelnem?”
//
// Glance: the painted Kristályváros with Atlas's headline and message, the three states on one instrument panel.
// Explore: the day's bento (Étel → the Étel tab, Edzés, Egészség), the menetrend, the weekly scene, habits, routine,
// experts. Deep dive: the score pages (the ring zooms into its page), rooms, A heted, Rutin, Szakértők — unchanged.
// Every state, task, sheet and push is `MaPage`'s own (MaPage.swift); this file is only its Horizont face.

extension MaPage {
    var hzSelectedDate: Date { pastDay ?? Date() }

    @ViewBuilder var hzScroll: some View {
        HZPageScroll(title: "Ma", dateLine: HZDates.line(hzSelectedDate), onCalendar: { calendarOpen = true },
                     onRefresh: hzRefresh) {
            HZHeader(title: "Ma", dateLine: HZDates.line(hzSelectedDate), isToday: pastDay == nil,
                     week: HZDates.week(selected: hzSelectedDate), hue: HZ.violet,
                     onPick: hzPick, onShift: hzShift, onToday: { hzPickDate(nil) },
                     onCalendar: { calendarOpen = true }, onAccount: openAccount)
            hzHero
            if let review = yesterdayReview {
                Button { yesterdayOpen = review } label: {
                    HZInsightCard(review.preview, source: "Atlas a tegnapodról", vignette: "hz-vig-hold", tint: HZ.violet) {
                        HStack(spacing: 4) {
                            Text("Elolvasom").font(.caption.weight(.semibold))
                            Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(HZ.violetText)
                    }
                }
                .buttonStyle(HZPressStyle())
                .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
            hzStates
            #if DEBUG
            // `-hzIntel YES`: the Discoveries slot of the intelligence program, as a marked preview with invented
            // content — no iOS code calls /api/atlas/** yet, so it never shows in real use (mezo-r36n9.440)
            if UserDefaults.standard.bool(forKey: "hzIntel"), pastDay == nil {
                VStack(alignment: .leading, spacing: 6) {
                    HZPreviewTag().padding(.leading, 4)
                    HZInsightCard("Például: a 21 óra utáni vacsorák utáni éjszakákon rövidebb a mélyalvásod.",
                                  source: "Felfedezés", vignette: "hz-vig-hold", tint: HZ.amber)
                }
            }
            #endif
            if waiting {
                HZSkeletonPanel(height: 120).transition(.opacity)
                HZSkeletonPanel(height: 200, surface: .night).transition(.opacity)
            }
            ForEach(sections.filter { $0 != .boop }, id: \.self) { hzSection($0) }
            if brief == nil, !waiting, pastDay == nil, problemNote == nil {
                hzEmpty(napEmptyState(link))
            }
        }
        .onAppear(perform: hzAdoptSharedDay)
        .onChange(of: hzDay?.selected) { _, _ in hzAdoptSharedDay() }
    }

    // MARK: - day

    func hzPick(_ ymd: String) {
        guard let d = HZDates.date(ymd) else { return }
        // Ma has today and the days behind it; a later day has no brief yet
        if d > Date(), !Calendar.current.isDateInToday(d) { return }
        hzPickDate(d)
    }

    func hzPickDate(_ d: Date?) {
        pick(d)
        hzDay?.set(d.flatMap { Calendar.current.isDateInToday($0) ? nil : HZDates.ymd($0) })
    }

    func hzShift(_ by: Int) {
        guard let d = HZDates.calendar.date(byAdding: .day, value: 7 * by, to: hzSelectedDate) else { return }
        hzPickDate(min(d, Date()))
    }

    func hzAdoptSharedDay() {
        guard let hzDay else { return }
        let mine = pastDay.map(HZDates.ymd)
        guard hzDay.selected != mine else { return }
        guard let ymd = hzDay.selected else { pick(nil); return }
        if let d = HZDates.date(ymd), d <= Date() { pick(d) }   // a later day: Ma stays on today
    }

    var hzRefresh: @Sendable () async -> Void {
        let morning = morning, vitals = vitals
        return { @MainActor in
            await morning?.load(date: Date())
            await vitals?.load()
        }
    }

    // MARK: - glance: the painted world with Atlas's word

    @ViewBuilder var hzHero: some View {
        let head = brief.map { maiCopy($0, .forma).headline } ?? ""
        let text = brief.map { $0.brief.map(\.text).joined(separator: " ") } ?? ""
        HZWorldHero(world: .ma, height: 400, scroll: hzChrome?.scrollY ?? 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    HZSpark().frame(width: 12, height: 12).foregroundStyle(HZ.amber)
                    HZLabel(brief.map { "Atlas · \(pastDay == nil ? "ma" : "akkor") \(maClock($0.generatedAt))" } ?? "Atlas",
                            color: .white.opacity(0.8))
                }
                if waiting {
                    VStack(alignment: .leading, spacing: 10) {
                        HZShimmer(height: 26).frame(width: 220)
                        HZShimmer(height: 12)
                        HZShimmer(height: 12).frame(width: 200)
                    }
                } else if brief != nil {
                    HZHeadline(head.isEmpty ? "Atlas üzenete" : head, font: HZFont.display)
                    Text(text.isEmpty ? "Még gyűjtöm a mai képet." : text)
                        .font(HZFont.subhead).foregroundStyle(.white.opacity(0.86))
                        .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                } else {
                    HZHeadline(pastDay == nil ? "A nap még gyűlik" : "Ehhez a naphoz nincs üzenet", font: HZFont.title)
                }
                HZPromptPill(pastDay == nil ? "Mire figyeljek ma?" : "Beszéljük meg ezt a napot", action: onChat)
                    .padding(.top, 4)
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - glance: the three states on one instrument

    @ViewBuilder var hzStates: some View {
        let rings = dailyScores(brief)
        VStack(alignment: .leading, spacing: HZSpace.m) {
            HZSectionHead(pastDay == nil ? "Állapotod ma" : "Állapotod aznap")
            HStack(alignment: .top, spacing: HZSpace.s) {
                ForEach(rings) { ring in
                    Button { onScore(ring.kind) } label: {
                        VStack(spacing: 8) {
                            HZRing(value: waiting ? nil : ring.percent.map { min(1, Double($0) / 100) },
                                   center: waiting ? "…" : ring.percent.map { "\($0)" } ?? "–",
                                   caption: nil, colors: ring.hzColors, lineWidth: 8)
                                .frame(width: 84, height: 84)
                                .overlay { if let band = ring.dialBand { HZBandTick(band: band) } }
                            Text(ring.kind.title).font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(waiting ? " " : ring.caption).font(.caption).foregroundStyle(HZ.ink2)
                                .multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                    }
                    .buttonStyle(HZPressStyle())
                    .vkZoomSource(ShellPage.score(ring.kind), radius: HZRadius.inner)
                    .disabled(pastDay != nil)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
                    .accessibilityHint(pastDay == nil ? "Megnyitja a \(ring.kind.title) részleteit" : "")
                    .accessibilityAddTraits(.isButton)
                }
            }
        }
        .hzPanel(.night)
    }

    // MARK: - explore

    @ViewBuilder func hzSection(_ s: MaSection) -> some View {
        switch s {
        case .problem:
            if let note = problemNote {
                HZErrorPanel(note, retry: {
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                })
            }
        case .napCarousel:
            if let brief { hzDayBento(brief) }
        case .timeline:
            if let brief { hzMenetrend(dayTimeline(brief)) }
        case .boop:
            EmptyView()
        default:
            // the weekly scene, habits, routine and experts keep their own faces inside the Horizont frame
            section(s)
        }
    }

    /// „A MAI NAPOD”: Étel and Edzés side by side, Egészség under them — each opens its own place.
    @ViewBuilder func hzDayBento(_ brief: Brief) -> some View {
        let d = brief.day
        VStack(alignment: .leading, spacing: HZSpace.gap) {
            HZSectionHead(pastDay == nil ? "A mai napod" : "Aznap")
                .padding(.horizontal, 4).padding(.top, HZSpace.s)
            HStack(alignment: .top, spacing: HZSpace.gap) {
                Button { onRoom(RoomEntry(.fuel)) } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            HZGlyph.etel.view(size: 18).foregroundStyle(HZ.greenText)
                            HZLabel("Étel")
                            Spacer(minLength: 0)
                            if let p = pastDay == nil ? kaja?.score : nil {
                                Text("\(p) pont").font(.caption2.weight(.bold)).foregroundStyle(HZ.greenText)
                            }
                        }
                        HZRing(value: d.kcalTarget > 0 ? Double(d.kcalSoFar) / Double(d.kcalTarget) : nil,
                               center: maThousands(d.kcalSoFar), caption: "kcal",
                               colors: [Color(hex: 0x9BE7C8), HZ.green], lineWidth: 7)
                            .frame(width: 92, height: 92).frame(maxWidth: .infinity)
                        Text(d.kcalTarget > 0 ? "cél \(maThousands(d.kcalTarget)) kcal" : "nincs napi cél")
                            .font(.caption).foregroundStyle(HZ.ink2).frame(maxWidth: .infinity)
                    }
                    .hzPanel(.day, padding: 14)
                }
                .buttonStyle(HZPressStyle())
                .accessibilityLabel("Étel: \(d.kcalSoFar) kilokalória a \(d.kcalTarget)-ból")
                .accessibilityHint("Megnyitja az Étel oldalt")
                hzTrainingTile(brief)
            }
            hzHealthTile
        }
    }

    @ViewBuilder func hzTrainingTile(_ brief: Brief) -> some View {
        let d = brief.day
        let gym = d.session
        let sport = d.sport.first
        Button { onTab(.edzes) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    HZGlyph.edzes.view(size: 18).foregroundStyle(HZ.amberText)
                    HZLabel("Edzés")
                    Spacer(minLength: 0)
                }
                if let gym {
                    let minutes = gym.done ? gym.doneMinutes ?? gym.minutes : gym.minutes
                    Text(gym.title).font(HZFont.title3).foregroundStyle(HZ.ink).lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        HZCheck(done: gym.done, size: 18)
                        Text(gym.done ? "kész" : (gym.time ?? gym.plannedTime).map { "\($0)-kor" } ?? "ma")
                            .font(.caption.weight(.semibold)).foregroundStyle(HZ.ink2)
                    }
                    Text(Self.hzFacts(exercises: gym.exercises.count, minutes: minutes))
                        .font(.caption).foregroundStyle(HZ.ink3)
                } else if let sport {
                    let minutes = sport.done ? sport.doneMinutes ?? sport.minutes : sport.minutes
                    Text(SportKind(wire: sport.sport).name).font(HZFont.title3).foregroundStyle(HZ.ink).lineLimit(2)
                    HStack(spacing: 6) {
                        HZCheck(done: sport.done, size: 18)
                        Text(sport.done ? "kész" : (sport.time.isEmpty ? "ma" : "\(sport.time)-kor"))
                            .font(.caption.weight(.semibold)).foregroundStyle(HZ.ink2)
                    }
                    if let minutes { Text("\(minutes) perc").font(.caption).foregroundStyle(HZ.ink3) }
                } else {
                    Text("Pihenőnap").font(HZFont.title3).foregroundStyle(HZ.ink)
                    Text("Nincs tervezett edzés.").font(.caption).foregroundStyle(HZ.ink3)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 150, alignment: .topLeading)
            .hzPanel(.day, padding: 14)
        }
        .buttonStyle(HZPressStyle())
        .accessibilityHint("Megnyitja az Edzés oldalt")
    }

    static func hzFacts(exercises: Int, minutes: Int?) -> String {
        var parts: [String] = []
        if exercises > 0 { parts.append("\(exercises) gyakorlat") }
        if let minutes { parts.append("\(minutes) perc") }
        return parts.joined(separator: " · ")
    }

    /// Egészség: how many of today's checked signals are in their usual range — the same summary as before.
    @ViewBuilder var hzHealthTile: some View {
        if pastDay == nil {
            HZHealthTile(vitals: vitals) { onTab(.test) }
        }
    }

    /// „MAI MENETREND”: the day's events as a schedule (the reference's TODAY'S SCHEDULE), on a night panel.
    @ViewBuilder func hzMenetrend(_ entries: [TimelineEntry]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HZSectionHead(pastDay == nil ? "Mai menetrend" : "Aznapi menetrend")
            if entries.isEmpty {
                Text("Ehhez a naphoz nincs időponthoz kötött esemény.").font(HZFont.subhead).foregroundStyle(HZ.ink2)
                    .padding(.vertical, 8)
            }
            ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                HZScheduleRow(time: e.time, title: e.title, line: e.detail.isEmpty ? nil : e.detail,
                              state: e.planned ? (pastDay == nil ? .open : .missed) : .done, tint: e.kind.hzTint)
                if i < entries.count - 1 { Rectangle().fill(HZ.hairline).frame(height: 1) }
            }
        }
        .hzPanel(.night)
    }

    func hzEmpty(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        let action: (title: String, run: () -> Void)? = copy.action.map { title in
            (title: title, run: {
                switch state {
                case .notConnected: connecting = true
                case .offline, .syncFailed: Task { await link?.syncNow() }
                default: break
                }
            })
        }
        return HZEmptyState(copy.title, line: copy.sentence, vignette: "hz-vig-kupola", action: action).hzPanel(.day)
    }
}

/// The Terhelés target band as a short bright arc outside the ring.
struct HZBandTick: View {
    let band: ClosedRange<Double>
    var body: some View {
        Circle().trim(from: band.lowerBound / 100, to: max(band.lowerBound / 100 + 0.01, band.upperBound / 100))
            .stroke(Color.white.opacity(0.55), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .padding(-7)
            .accessibilityHidden(true)
    }
}

/// The health summary tile: normal / checked on a ring, the summary's headline beside it.
struct HZHealthTile: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        Button(action: onOpen) {
            HStack(spacing: HZSpace.l) {
                HZRing(value: summary.map { Double($0.normal) / Double(max($0.checked, 1)) },
                       center: summary.map { "\($0.normal)/\($0.checked)" } ?? "–", caption: "normál",
                       colors: [Color(hex: 0x9DBBFF), HZ.blue], lineWidth: 7)
                    .frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        HZGlyph.heart.view(size: 16).foregroundStyle(HZ.blueText)
                        HZLabel("Egészségfigyelő")
                    }
                    Text(summary.map { bodySummaryText($0).headline } ?? "Az egészségadatok még gyűlnek")
                        .font(HZFont.title3).foregroundStyle(HZ.ink).fixedSize(horizontal: false, vertical: true)
                    Text(summary.map(maHealthSub) ?? "A telefon egészségadataiból számolom, amint megérkeznek.")
                        .font(.caption).foregroundStyle(HZ.ink2).lineLimit(3)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(HZ.ink3)
            }
            .hzPanel(.night)
        }
        .buttonStyle(HZPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a Test oldalt")
    }
}

extension ScoreRing {
    /// The ring's two-stop gradient in the Horizont series hues.
    var hzColors: [Color] {
        switch kind {
        case .terheles: [Color(hex: 0xFFD08A), HZ.amber]
        case .regeneracio: [Color(hex: 0x9BE7C8), HZ.green]
        case .alvas: [Color(hex: 0xC3B5FF), HZ.violet]
        }
    }
}

extension TimelineEntry.Kind {
    var hzTint: Color {
        switch self {
        case .sleep, .bedtime: HZ.violet
        case .checkin: HZ.rose
        case .meal: HZ.green
        case .workout, .sport: HZ.amber
        }
    }
}
