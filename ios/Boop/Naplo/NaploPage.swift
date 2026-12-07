import SwiftUI
import BoopCore
import BoopDesign

/// **Napló** — the second tab (spec §5.5, §8, §11, `mezo-r36n9.288.5`): today's check-in, the quick marks (víz,
/// koffein, alkohol, kiegészítők), the free-text journal, the day's activities, „Mai számok" computed on the phone,
/// and the earlier days. The check-in, the evening close, the day detail and the quick sheets are the existing
/// screens (they are lightened in their own S6 slices); every presentation hangs at this page's level (boop-ios.md §9).
struct NaploPage: View {
    let onTab: (VKTab) -> Void

    @Environment(RitmusEnvironment.self) private var env: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openPick) private var openPick
    @Environment(\.scenePhase) private var scenePhase
    @State private var etel = EtelStore()
    @State private var openDay: NapOpenDay?
    @State private var markNote: String?
    @State private var draft = ""
    @State private var saving = false
    @State private var journalProblem: String?
    @FocusState private var typing: Bool

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VK.gap) {
                    hero
                    VStack(spacing: VK.gap) {
                        if let env {
                            content(env)
                        } else {
                            NaploPlaceholderCards()
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 170)   // room for the Boop bar and the tab bar
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            #if DEBUG
            // Simulator review: `-naploScroll marks|numbers|days`.
            .task {
                guard let to = UserDefaults.standard.string(forKey: "naploScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
            #endif
        }
        .background(VK.ground.ignoresSafeArea())
        .task(id: env.map(ObjectIdentifier.init)) { await refresh() }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refresh() } } }
        .onChange(of: env?.mealDraftsTick) { Task { await loadFood() } }
        .sheet(item: $openDay) { day in
            if let env {
                NaploDayDetail(env: env, date: day.id)
                    .presentationDetents([.large]).presentationBackground(NK.ground).presentationCornerRadius(34)
                    .presentationDragIndicator(.visible)
            }
        }
        .toolbar {
            // the keyboard's own bar covers the card's buttons while typing: the save lives here too
            ToolbarItemGroup(placement: .keyboard) {
                if typing, let env {
                    Button("Mentés") { Task { await saveJournal(env) } }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || saving)
                }
                Spacer()
                Button("Kész") { typing = false }
            }
        }
    }

    private func refresh() async {
        async let food: Void = loadFood()
        async let naplo: Void = env?.refreshNaplo() ?? ()
        async let marks: Void = env?.refreshDayMarks() ?? ()
        _ = await (food, naplo, marks)
    }

    private func loadFood() async {
        guard let food else { return }
        await etel.loadDay(food: food, now: BoopClock.now())
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Napló").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                .accessibilityAddTraits(.isHeader)
            Text(maDateLabel(BoopClock.now())).font(.title3.weight(.semibold)).foregroundStyle(VK.ink2)
            if let env {
                Text(naploDaySoFar(env.ledger.ledger(for: env.today), calendar: env.calendar))
                    .font(.subheadline).foregroundStyle(VK.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 26)
        .background { VKHeroPanel(tone: .naplo) }
    }

    // MARK: - Sections

    @ViewBuilder private func content(_ env: RitmusEnvironment) -> some View {
        let today = env.ledger.ledger(for: env.today)
        let brief = morning?.brief
        NaploCheckinCard(checkIn: NaploCheckinSummary(today.checkIns), calendar: env.calendar,
                         evening: BoopClock.now().hourOf(env.calendar) >= 18,
                         onCheckIn: { openPick(.cover(.checkin)) }, onClose: { openPick(.cover(.este)) })

        VKSectionTitle("Gyors jelölők").id("marks")
        marks(env)

        VKSectionTitle("Mai bejegyzések")
        NaploJournalCard(lines: today.journal, calendar: env.calendar, draft: $draft, typing: $typing,
                         saving: saving, problem: journalProblem,
                         onSave: { Task { await saveJournal(env) } }, onLonger: { openPick(.quick(.journal)) })

        VKSectionTitle("Aktivitások")
        NaploActivitiesCard(session: brief?.day.session, sport: brief?.day.sport ?? [], loaded: brief != nil,
                            onOpen: { onTab(.edzes) }, onLog: { openPick(.quick(.sport)) })

        VKSectionTitle("Mai számok").id("numbers")
        NaploNumbersGrid(numbers: numbers(env, brief: brief), foodLoaded: etel.day != nil || etel.dayProblem != nil)

        VKSectionTitle("Korábbi napok").id("days")
        NaploPastDays(env: env) { openDay = NapOpenDay(id: $0) }
    }

    @ViewBuilder private func marks(_ env: RitmusEnvironment) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: env.today)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        NaploMarksGrid(
            water: water, waterProblem: etel.dayProblem != nil,
            caffeine: counts[.caffeine], alcohol: counts[.alcohol],
            onWater: { Task { markNote = await etel.addWater(200) } },
            onMark: { kind, delta in Task { await mark(env, kind, delta: delta, from: counts[kind] ?? 0) } },
            onSupplements: { openPick(.quick(.supplements)) })
        if let markNote {
            Text(markNote).font(.footnote).foregroundStyle(VK.ink3)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func mark(_ env: RitmusEnvironment, _ kind: DayMarkKind, delta: Int, from count: Int) async {
        let next = count + delta
        guard next >= 0, next <= DayMarkerPayload.maxCount else { return }
        do {
            try await env.setDayMark(kind, count: next)
            markNote = nil
        } catch {
            markNote = "Most nem sikerült elmenteni — próbáld újra."
        }
    }

    private func saveJournal(_ env: RitmusEnvironment) async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !saving else { return }
        saving = true
        defer { saving = false }
        do {
            try await env.captureJournal(text: text, at: BoopClock.now())
            draft = ""
            journalProblem = nil
            typing = false
        } catch {
            journalProblem = "Most nem sikerült elmenteni — próbáld újra."
        }
    }

    private func numbers(_ env: RitmusEnvironment, brief: Brief?) -> NaploNumbers {
        let history = NaploDays.days(from: NaploDays.range(endingOn: env.today).from, to: env.today)
            .filter { $0 != env.today }
            .compactMap { NaploNumbers.latestStress(env.ledger.ledger(for: $0).checkIns) }
        let briefToday = brief?.date == env.today ? brief : nil
        return NaploNumbers(kaja: etelDayPoints(etel.day),
                            stressToday: NaploNumbers.latestStress(env.ledger.ledger(for: env.today).checkIns),
                            stressHistory: history,
                            gymMinutes: NaploNumbers.gymMinutes(briefToday?.day.session),
                            sportMinutes: NaploNumbers.sportMinutes(briefToday?.day.sport ?? []),
                            steps: briefToday?.day.steps, stepsGoal: briefToday?.day.stepsGoal ?? 8000)
    }
}

/// The hero's one line on the day so far: „2 bejelentkezés · utolsó 14:10 · 1 napló-sor", or nothing yet.
func naploDaySoFar(_ day: DayLedger, calendar: Calendar) -> String {
    var parts: [String] = []
    if let last = day.checkIns.max(by: { $0.capturedAt < $1.capturedAt }) {
        parts.append("\(day.checkIns.count) bejelentkezés · utolsó \(naploTime(last.capturedAt, calendar: calendar))")
    }
    let lines = day.journal.filter { !($0.text ?? "").isEmpty }.count
    if lines > 0 { parts.append("\(lines) napló-sor") }
    if day.close != nil { parts.append("a nap lezárva") }
    return parts.isEmpty ? "Még nincs mai bejegyzés" : parts.joined(separator: " · ")
}

/// „14:10" in the phone's calendar.
func naploTime(_ date: Date, calendar: Calendar) -> String {
    let c = calendar.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
}

extension Date {
    func hourOf(_ calendar: Calendar) -> Int { calendar.component(.hour, from: self) }
}
