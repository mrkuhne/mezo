import SwiftUI
import BoopCore
import BoopDesign

/// **Ma** — the new home (spec §5.2, §11, `mezo-r36n9.288.3`): how am I today, why, what next. The three daily rings
/// in the lit top panel, Boop's message, Kaja, Sport, Egészségfigyelő and the day's Idővonal; every card opens its
/// place. The brief is the store's (fetched and kept fresh by the shell); a past day picked from the date menu is
/// fetched on its own and never replaces the store's today.
struct MaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openAccount) private var openAccount
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(HealthLink.self) private var link: HealthLink?
    @State private var connecting = false
    @State private var etel = EtelStore()
    /// Today's Kaja score (mezo-r36n9.288.8).
    @State private var kaja: KajaDay?
    /// A past day picked from the date menu, and its brief once it is here.
    @State private var pastDay: Date?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false

    private var brief: Brief? { pastDay == nil ? morning?.brief : pastBrief }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: VK.gap) {
                hero.id("top")
                VStack(spacing: VK.gap) {
                    if let note = problemNote { problemCard(note) }
                    if let brief {
                        boopCard(brief)
                        MaKajaCard(brief: brief, points: pastDay == nil ? kaja?.score : nil) { onRoom(RoomEntry(.fuel)) }
                        MaSportCard(brief: brief, today: pastDay == nil) { onTab(.edzes) }.id("mid")
                        if pastDay == nil {
                            MaHealthCard(vitals: vitals) { onTab(.test) }
                        }
                        MaTimeline(entries: dayTimeline(brief)).id("bottom")
                    } else if morning?.loading ?? false || (pastDay != nil && !pastFailed) {
                        MaPlaceholderCards()
                    } else if pastDay == nil, problemNote == nil {
                        emptyCard(napEmptyState(link))
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 170)   // room for the Boop bar and the tab bar
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // Simulator review: `-maScroll mid|bottom`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "maScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            proxy.scrollTo(to, anchor: .top)
        }
        #endif
        }
        .background(VK.ground.ignoresSafeArea())
        .task(id: vitals != nil) { await vitals?.load() }   // re-runs once the store arrives after sign-in
        .task { await loadFood() }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await vitals?.load(); await loadFood() } } }
        .connectCover(link, isPresented: $connecting)
        .onChange(of: ritmus?.mealDraftsTick) { Task { await loadFood() } }
    }

    private func loadFood() async {
        guard let food else { return }
        async let k = try? food.kajaDay(on: Date(), week: false)
        await etel.loadDay(food: food, now: Date())
        kaja = await k
    }

    // MARK: - Hero: date, greeting, profile, the three rings

    private var hero: some View {
        VStack(alignment: .leading, spacing: 22) {
            header
            HStack(alignment: .top, spacing: 4) {
                ForEach(dailyScores(brief)) { ring in
                    Button { onScore(ring.kind) } label: {
                        VKScoreRing(title: ring.kind.title, spec: ring.spec, percent: ring.percent, caption: ring.caption,
                                    accessibility: ring.accessibility)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
                    .disabled(pastDay != nil)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 26)
        .background { VKHeroPanel(tone: brief == nil ? .nodata : .ma) }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 10) {
                Menu {
                    ForEach(0..<14, id: \.self) { back in
                        let day = Calendar.current.date(byAdding: .day, value: -back, to: Date()) ?? Date()
                        Button(back == 0 ? "Ma" : (back == 1 ? "Tegnap" : maDateLabel(day))) { pick(back == 0 ? nil : day) }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(pastDay == nil ? "Ma" : "Korábbi nap").font(.subheadline).foregroundStyle(VK.ink2)
                        HStack(spacing: 6) {
                            Text(maDateLabel(pastDay ?? Date())).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                            Image(systemName: "chevron.down").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        }
                    }
                }
                .accessibilityLabel(pastDay == nil ? "Ma, \(maDateLabel(Date()))" : maDateLabel(pastDay!))
                .accessibilityHint("Korábbi nap választása")
                if pastDay == nil {
                    Text("\(greeting())!").font(.title.weight(.bold)).foregroundStyle(VK.ink).padding(.top, 8)
                } else {
                    Button("Vissza a mai napra") { pick(nil) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .padding(.top, 8)
                }
            }
            Spacer()
            Button(action: openAccount) {
                Image(systemName: "person.crop.circle").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fiók")
        }
        .padding(.top, 6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func pick(_ day: Date?) {
        pastDay = day
        pastBrief = nil
        pastFailed = false
        guard let day, let morning else { return }
        let ymd = maDayString(day)
        Task {
            do {
                let b = try await morning.brief(for: ymd)
                if pastDay.map(maDayString) == ymd { pastBrief = b }
            } catch {
                if pastDay.map(maDayString) == ymd { pastFailed = true }
            }
        }
    }

    // MARK: - Cards

    private func boopCard(_ brief: Brief) -> some View {
        let head = maiCopy(brief, .forma).headline
        let text = brief.brief.map(\.text).joined(separator: " ")
        return VKBoopMessageCard(title: head.isEmpty ? "Boop üzenete" : head,
                                 text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                                 time: maClock(brief.generatedAt), onOpen: onChat)
    }

    private var problemNote: String? {
        if pastDay != nil { return pastFailed ? "Ezt a napot most nem érem el." : nil }
        guard let morning, let problem = morning.problem else { return nil }
        let offline = problem == .offline
        if morning.brief != nil { return offline ? "Nem frissült — nincs net." : "Nem frissült." }
        return offline ? "Nincs net — amint visszajön, betöltöm a napot." : "Most nem érem el Boopot."
    }

    /// No brief yet (not connected, first sync, learning, no calendar): the Nap page's state, in the kit's card.
    private func emptyCard(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text(copy.title).font(.headline).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                Text(copy.sentence).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                if let action = copy.action {
                    Button(action) {
                        switch state {
                        case .notConnected: connecting = true
                        case .offline, .syncFailed: Task { await link?.syncNow() }
                        default: break
                        }
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(Capsule().fill(VK.ink.opacity(0.12)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func problemCard(_ note: String) -> some View {
        VKCard(padding: 16) {
            HStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark").foregroundStyle(VK.ink3).accessibilityHidden(true)
                Text(note).font(.subheadline).foregroundStyle(VK.ink2)
                Spacer(minLength: 8)
                Button("Újra") {
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            }
        }
    }
}

extension ScoreRing {
    /// The kit's drawing of this ring.
    var spec: VKRingSpec {
        let hue: VKHue = switch kind {
        case .terheles: .terheles
        case .regeneracio: .regeneracio
        case .alvas: .alvas
        }
        return VKRingSpec(value: fraction, hue: hue, band: band.map(vkBandTrim),
                          learning: learning.map { .init(done: $0.done, of: $0.of) }, over: over)
    }
}

/// „dec. 7., hétfő".
func maDateLabel(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "MMM d., EEEE"
    return f.string(from: date)
}

/// "yyyy-MM-dd" in the device's zone, Gregorian (the wire's day).
func maDayString(_ date: Date) -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current
    let c = cal.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

/// "07:42" in the device's zone.
func maClock(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "HH:mm"
    return f.string(from: date)
}
