import SwiftUI

// What every concept gets for free: the page frame, the launch-time scroll position, the lab handle, the toast,
// and the shared sheets (capture "+", the conversation with Boop, calendar, account, score detail, yesterday,
// experts, check-in, other day) plus the workout flow with the Ignition and Completion clips.
// A concept writes only its four screens and its bottom bar.

extension View {
    func labEnvironment(_ lab: LabState) -> some View {
        self.environmentObject(lab)
            .environment(\.pal, lab.concept.palette(dark: lab.dark))
            .environment(\.concept, lab.concept)
            .environment(\.dataState, lab.dataState)
            .preferredColorScheme(lab.dark ? .dark : .light)
    }
}

/// One concept's whole prototype.
struct LabPrototype: View {
    @ObservedObject var lab: LabState
    @State private var panel = false

    var body: some View {
        let pal = lab.concept.palette(dark: lab.dark)
        ZStack {
            pal.paper.ignoresSafeArea()
            conceptRoot(lab.concept)
        }
        .overlay(alignment: .top) {
            if lab.chrome {
                Button { panel = true } label: {
                    Text("\(lab.concept.rawValue) · Lab")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(pal.onInverse)
                        .padding(.horizontal, 10).frame(height: 22)
                        .background(pal.inverse.opacity(0.72), in: Capsule())
                        .frame(minWidth: 64, minHeight: 36)
                }
                .accessibilityLabel("Lab: koncepció, kinézet, állapot")
                .padding(.top, -16)   // sits right under the Dynamic Island, above every concept's title
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = lab.toast {
                Text(toast)
                    .font(lab.concept.type.body(14))
                    .foregroundStyle(pal.onInverse)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(pal.inverse, in: RoundedRectangle(cornerRadius: max(lab.concept.type.corner, 4)))
                    .padding(.bottom, 150)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .accessibilityAddTraits(.isStaticText)
            }
        }
        .sheet(item: $lab.sheet) { sheet in
            LabSheetView(sheet: sheet).labEnvironment(lab)
        }
        .sheet(isPresented: $panel) { LabPanel().labEnvironment(lab) }
        .fullScreenCover(isPresented: Binding(get: { lab.workoutOnScreen }, set: { if !$0 { lab.playerHidden = true } })) {
            WorkoutFlow().labEnvironment(lab)
        }
        .labEnvironment(lab)
        .tint(pal.ink)
    }
}

/// The scroll container of a screen. Honors `-scrollY` so screenshots can be taken further down the page.
struct LabScroll<Content: View>: View {
    @EnvironmentObject private var lab: LabState
    @State private var position = ScrollPosition(edge: .top)
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollPosition($position)
        .scrollIndicators(.hidden)
        .onAppear { if lab.launchScrollY > 0 { position.scrollTo(y: lab.launchScrollY) } }
    }
}

/// Concept, appearance and data state — the lab's own controls, not part of any design.
struct LabPanel: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Koncepció") {
                    ForEach(Concept.allCases) { c in
                        Button { lab.concept = c } label: {
                            HStack {
                                Text("\(c.rawValue) · \(c.name)").foregroundStyle(Color.primary)
                                Spacer()
                                Text(c.magyar).foregroundStyle(Color.secondary)
                                if lab.concept == c { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
                Section("Kinézet és állapot") {
                    Toggle("Sötét (kréta) változat", isOn: $lab.dark)
                    Picker("Állapot", selection: $lab.dataState) {
                        ForEach(LabDataState.allCases) { Text($0.title).tag($0) }
                    }
                }
                Section {
                    Button("Vissza a galériába") { dismiss(); lab.showGallery = true }
                }
            }
            .navigationTitle("Design Lab")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Kész") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Sheets

struct LabSheetView: View {
    let sheet: LabSheet
    @Environment(\.pal) private var pal

    var body: some View {
        Group {
            switch sheet {
            case .capture: CaptureSheet()
            case .boop: BoopChatSheet()
            case .calendar(let tab): CalendarSheet(tab: tab)
            case .account: AccountSheet()
            case .score(let id): ScoreSheet(id: id)
            case .yesterday: YesterdaySheet()
            case .experts: ExpertsSheet()
            case .checkin(let slot): CheckinSheet(slot: slot)
            case .otherDay: OtherDaySheet()
            case .outside(let title): OutsideSheet(title: title)
            }
        }
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .presentationBackground(pal.plate)
    }
    private var detents: Set<PresentationDetent> {
        switch sheet {
        case .boop, .capture, .experts, .checkin, .calendar: [.large]
        default: [.medium, .large]
        }
    }
}

/// Common frame of a sheet: label, heading, a close button, scrolling content.
struct SheetPage<Content: View>: View {
    var eyebrow: String? = nil
    let title: String
    @ViewBuilder var content: () -> Content
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let eyebrow { Text(eyebrow).labLabel(concept).foregroundStyle(pal.graphite) }
                        Text(title)
                            .font(concept.type.display(28))
                            .textCase(concept == .c ? .uppercase : nil)
                            .foregroundStyle(pal.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer(minLength: 12)
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .medium)).foregroundStyle(pal.ink).tapTarget()
                    }
                    .accessibilityLabel("Bezárás")
                }
                content()
            }
            .padding(.horizontal, 24).padding(.top, 28).padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
    }
}

struct SheetRule: View {
    @Environment(\.pal) private var pal
    var body: some View { Rectangle().fill(pal.hair).frame(height: 1) }
}

private struct CaptureSheet: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        SheetPage(title: Fx.captureLabel) {
            Text(Fx.mealGroup).labLabel(concept).foregroundStyle(pal.graphite)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Fx.mealChips, id: \.self) { chip in
                    Button { lab.sheet = .outside("\(Fx.mealGroup) · \(chip)") } label: {
                        Text(chip).font(concept.type.title(15)).foregroundStyle(pal.ink)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .overlay(RoundedRectangle(cornerRadius: concept.type.corner).strokeBorder(pal.ink.opacity(0.35), lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(Fx.quickGroup).labLabel(concept).foregroundStyle(pal.graphite).padding(.top, 8)
            VStack(spacing: 0) {
                ForEach(Fx.quickDoors, id: \.title) { door in
                    SheetRule()
                    Button { act(door.title) } label: {
                        HStack(alignment: .firstTextBaseline) {
                            Text(door.title).font(concept.type.title(17)).foregroundStyle(pal.ink)
                            Spacer(minLength: 12)
                            Text(door.sub).font(concept.type.body(14)).foregroundStyle(pal.graphite)
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(pal.faint)
                        }
                        .frame(minHeight: 52).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                SheetRule()
            }
        }
    }
    private func act(_ title: String) {
        switch title {
        case "Víz":
            lab.addWater()
            lab.sheet = nil
            lab.say("Víz: \(lab.waterText)")
        case "Edzés indítása":
            lab.sheet = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { lab.startWorkout() }
        case "Check-in": lab.sheet = .checkin(1)
        case "Napló":
            lab.tab = .naplo
            lab.sheet = nil
        default: lab.sheet = .outside(title)
        }
    }
}

/// The conversation page. Boop's mark shows what it is doing: present, listening, thinking, answering.
/// The replies are the app's own fixture lines; the prototype does not touch Boop's intelligence.
private struct BoopChatSheet: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept
    @State private var state: BoopState = .jelen
    @State private var lines: [(me: Bool, text: String)] = []
    @State private var draft = ""
    @FocusState private var typing: Bool

    private let prompts: [(q: String, a: String)] = [
        ("Milyen napom lesz?", Fx.boopBody),
        ("Mi volt tegnap?", Fx.yesterdayNarrative[0]),
        ("Mikor feküdjek le?", "Ma 22:30 körül érdemes lefeküdni, hogy a holnapi edzés előtt kipihent legyél."),
    ]

    var body: some View {
        SheetPage(eyebrow: Fx.boopEyebrow, title: Fx.askBoop) {
            HStack(spacing: 18) {
                BoopMark(state: state, color: pal.ink).frame(width: 112, height: 112)
                VStack(alignment: .leading, spacing: 6) {
                    Text(state.title).labLabel(concept).foregroundStyle(pal.graphite)
                    Text(Fx.boopHeadline).font(concept.type.voice(22)).foregroundStyle(pal.ink)
                }
            }
            .accessibilityElement(children: .combine)
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line.text)
                    .font(line.me ? concept.type.body(16) : concept.type.voice(18))
                    .foregroundStyle(line.me ? pal.graphite : pal.ink)
                    .frame(maxWidth: .infinity, alignment: line.me ? .trailing : .leading)
                    .multilineTextAlignment(line.me ? .trailing : .leading)
            }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(prompts, id: \.q) { prompt in
                    LabQuietButton(title: prompt.q) { ask(prompt.q, prompt.a) }
                }
            }
            HStack(spacing: 10) {
                TextField("Írj Boopnak…", text: $draft)
                    .font(concept.type.body(16))
                    .focused($typing)
                    .submitLabel(.send)
                    .onSubmit(send)
                    .padding(.horizontal, 14).frame(minHeight: 48)
                    .overlay(RoundedRectangle(cornerRadius: concept.type.corner).strokeBorder(pal.ink.opacity(0.35), lineWidth: 1))
                Button(action: send) {
                    Image(systemName: "arrow.up").font(.system(size: 16, weight: .semibold)).foregroundStyle(pal.onInverse)
                        .frame(width: 48, height: 48).background(pal.inverse, in: RoundedRectangle(cornerRadius: concept.type.corner))
                }
                .accessibilityLabel("Küldés")
            }
        }
        .onChange(of: typing) { _, now in if state == .jelen || state == .figyel { state = now ? .figyel : .jelen } }
        .onAppear { if let s = lab.launchBoop { state = s } }
    }
    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        typing = false
        ask(text, "Ez a próbafelület csak a kinézetet mutatja; a valódi beszélgetés a mostani alkalmazásban változatlan.")
    }
    private func ask(_ q: String, _ a: String) {
        lines.append((true, q))
        state = .gondolkodik
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            state = .valaszol
            lines.append((false, a))
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { if state == .valaszol { state = .jelen } }
        }
    }
}

private struct CalendarSheet: View {
    let tab: LabTab
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        SheetPage(eyebrow: Fx.calendarLabel, title: "2026. december") {
            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Fx.weekLetters, id: \.self) { Text($0).labLabel(concept, size: 10).foregroundStyle(pal.graphite) }
                Color.clear.frame(height: 1)   // 1 December 2026 is a Tuesday
                ForEach(1...31, id: \.self) { d in
                    Button { pick(d) } label: {
                        VStack(spacing: 4) {
                            Text("\(d)")
                                .font(concept.type.title(16))
                                .foregroundStyle(d > 12 ? pal.faint : pal.ink)
                            Circle().fill(marked(d) ? color : .clear).frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(d == Fx.weekNumbers[lab.selectedDay(tab)] ? pal.ink.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: concept.type.corner))
                        .overlay(alignment: .bottom) { if d == 12 { Rectangle().fill(pal.ink).frame(width: 18, height: 1.5) } }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("december \(d).\(marked(d) ? ", van bejegyzés" : "")")
                }
            }
            LabQuietButton(title: Fx.backToToday) { lab.day[tab] = nil; lab.sheet = nil }
        }
    }
    private var color: Color { tab == .test ? pal.recovery : tab == .edzes ? pal.load : pal.ink }
    private func marked(_ d: Int) -> Bool {
        guard d <= 12 else { return false }
        if let i = Fx.weekNumbers.firstIndex(of: d) {
            switch tab {
            case .ma, .naplo: return Fx.naploMarks[i]
            case .edzes: return Fx.gymWeek[i] == .done || Fx.sportWeek[i] == .done
            case .test: return Fx.weighIns[i]
            }
        }
        return d % 3 != 0
    }
    private func pick(_ d: Int) {
        if let i = Fx.weekNumbers.firstIndex(of: d), i <= Fx.todayIndex || tab == .edzes {
            lab.select(day: i, on: tab)
            lab.sheet = nil
        } else {
            lab.say("Ezt a napot a mostani alkalmazás naptára mutatja.")
        }
    }
}

private struct AccountSheet: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        SheetPage(eyebrow: Fx.accountEyebrow, title: Fx.accountTitle) {
            Button { lab.sheet = .outside(Fx.accountKnowledge) } label: {
                HStack {
                    Text(Fx.accountKnowledge).font(concept.type.title(17)).foregroundStyle(pal.ink)
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(pal.faint)
                }
                .frame(minHeight: 52).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            SheetRule()
            Text(Fx.appearanceTitle).labLabel(concept).foregroundStyle(pal.graphite)
            HStack(spacing: 8) {
                ForEach(Array(Fx.appearanceOptions.enumerated()), id: \.offset) { i, option in
                    let on = (i == 0) == lab.dark && i != 2
                    Button { lab.dark = i == 0 } label: {
                        Text(option).font(concept.type.title(14))
                            .foregroundStyle(on ? pal.onInverse : pal.ink)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(on ? pal.inverse : .clear, in: RoundedRectangle(cornerRadius: concept.type.corner))
                            .overlay(RoundedRectangle(cornerRadius: concept.type.corner).strokeBorder(pal.ink.opacity(0.35), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            SheetRule()
            LabQuietButton(title: Fx.signOut) { lab.say("A próbafelületen nincs fiók.") }
        }
    }
}

private struct ScoreSheet: View {
    let id: String
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        let score = Fx.scores.first { $0.id == id } ?? Fx.scores[0]
        let color = score.sense == .load ? pal.load : score.sense == .recovery ? pal.recovery : pal.ink
        SheetPage(eyebrow: score.name, title: score.headline) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("\(score.value)").font(concept.type.number(76)).foregroundStyle(pal.ink)
                Text(score.caption).font(concept.type.body(16)).foregroundStyle(pal.graphite)
            }
            .accessibilityElement(children: .combine)
            if let band = score.band {
                RangeBar(value: Double(score.value), band: Double(band.lowerBound)...Double(band.upperBound), top: 100,
                         color: color, track: pal.hair, bandColor: pal.loadTint)
            } else if score.id == "alvas" {
                Text(Fx.sleepTimes).font(concept.type.title(17)).foregroundStyle(pal.ink)
                SleepStrata(stages: Fx.sleepStages, color: pal.ink).frame(height: 28)
                VStack(spacing: 0) {
                    ForEach(Fx.sleepStages, id: \.name) { stage in
                        HStack {
                            Text(stage.name).font(concept.type.body(15)).foregroundStyle(pal.graphite)
                            Spacer()
                            Text(Self.length(stage.minutes)).font(concept.type.title(15)).foregroundStyle(pal.ink)
                        }
                        .frame(minHeight: 36)
                    }
                }
            } else {
                InkArt(name: "ink-state-balanced", color: color, fill: true).frame(height: 120)
            }
            Text(score.sentence).font(concept.type.voice(18)).foregroundStyle(pal.ink)
        }
    }
    static func length(_ minutes: Int) -> String { minutes >= 60 ? "\(minutes / 60) ó \(minutes % 60) p" : "\(minutes) p" }
}

private struct YesterdaySheet: View {
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        SheetPage(eyebrow: Fx.boopEyebrow, title: Fx.yesterdayTitle) {
            ForEach(Fx.yesterdayNarrative, id: \.self) { Text($0).font(concept.type.voice(18)).foregroundStyle(pal.ink) }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Fx.yesterdayChips, id: \.text) { chip in
                    HStack(spacing: 10) {
                        Image(systemName: chip.win ? "checkmark" : "minus").font(.system(size: 12, weight: .bold))
                            .foregroundStyle(chip.win ? pal.recovery : pal.graphite)
                        Text(chip.text).font(concept.type.title(15)).foregroundStyle(pal.ink)
                    }
                }
            }
        }
    }
}

private struct ExpertsSheet: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        SheetPage(eyebrow: Fx.expertsTitle, title: Fx.expertsSheet) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Fx.experts, id: \.name) { expert in
                    SheetRule()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(expert.name).labLabel(concept).foregroundStyle(pal.graphite)
                        Text(expert.claim).font(concept.type.voice(17)).foregroundStyle(pal.ink)
                        Button(Fx.expertAnswer) { lab.sheet = .outside("\(expert.name) · \(Fx.expertAnswer)") }
                            .font(concept.type.title(14)).foregroundStyle(pal.ink).underline()
                            .frame(minHeight: 44)
                    }
                    .padding(.top, 14)
                }
            }
        }
    }
}

private struct CheckinSheet: View {
    let slot: Int
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept
    @State private var values = [5, 5, 5, 5]

    var body: some View {
        let title = Fx.slots[min(slot, 3)].title
        SheetPage(eyebrow: Fx.fourNew, title: title) {
            if let saved = lab.answers[slot] {
                ForEach(0..<4, id: \.self) { q in
                    HStack {
                        Text(Fx.questions[q]).font(concept.type.title(17)).foregroundStyle(pal.ink)
                        Spacer()
                        Text("\(saved[q]) / 10").font(concept.type.number(22)).foregroundStyle(pal.ink)
                    }
                    SheetRule()
                }
                Text(Fx.watchThen).labLabel(concept).foregroundStyle(pal.graphite)
                HStack(alignment: .top) {
                    ForEach(Fx.watchCells, id: \.label) { cell in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(cell.value).font(concept.type.number(20)).foregroundStyle(pal.ink)
                            Text(cell.label).font(concept.type.body(13)).foregroundStyle(pal.graphite)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                ForEach(0..<4, id: \.self) { q in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(Fx.questions[q]).font(concept.type.title(17)).foregroundStyle(pal.ink)
                            Spacer()
                            Text("\(values[q])").font(concept.type.number(24)).foregroundStyle(pal.ink)
                        }
                        HStack(spacing: 4) {
                            ForEach(1...10, id: \.self) { n in
                                Button { values[q] = n } label: {
                                    Rectangle()
                                        .fill(n <= values[q] ? pal.ink : pal.ink.opacity(0.10))
                                        .frame(height: 10)
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(Fx.questions[q]) \(n)")
                            }
                        }
                    }
                }
                LabPrimaryButton(title: Fx.journalSave) { lab.saveCheckin(slot, values) }
            }
        }
    }
}

private struct OtherDaySheet: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept
    private let days = [("kedd", "Láb", "később"), ("csütörtök", "Mell és kar", "később"), ("péntek", "Hát és bicepsz", "később")]

    var body: some View {
        SheetPage(eyebrow: Fx.posterEyebrow, title: Fx.otherDay) {
            Text(Fx.otherDayNote).font(concept.type.body(15)).foregroundStyle(pal.graphite)
            VStack(spacing: 0) {
                ForEach(days, id: \.0) { day in
                    SheetRule()
                    Button { lab.sheet = nil; lab.say("\(day.1): a választott nap terve indul.") } label: {
                        HStack {
                            Text(day.1).font(concept.type.title(17)).foregroundStyle(pal.ink)
                            Spacer()
                            Text("\(day.0) · \(day.2)").font(concept.type.body(14)).foregroundStyle(pal.graphite)
                        }
                        .frame(minHeight: 52).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                SheetRule()
            }
        }
    }
}

private struct OutsideSheet: View {
    let title: String
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        SheetPage(title: title) {
            InkArt(name: "ink-empty", fill: true, alignment: .trailing).frame(height: 110)
            Text(Fx.outside).font(concept.type.body(16)).foregroundStyle(pal.graphite)
        }
    }
}

// MARK: - Workout flow

/// Eligazítás → Ignition → the player → Completion. A compact stand-in for the shipped player: the same content
/// (exercises, sets, last and target weight, the reason), the two new motion moments around it.
struct WorkoutFlow: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        ZStack {
            pal.paper.ignoresSafeArea()
            switch lab.workout {
            case .briefing: briefing
            case .ignition: ignition
            case .running: player
            case .completion: completion
            default: Color.clear
            }
        }
        .animation(.easeInOut(duration: 0.3), value: lab.workout)
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Fx.posterBadge).labLabel(concept).foregroundStyle(pal.graphite)
            Text(Fx.sessionTitle).font(concept.type.display(34)).textCase(concept == .c ? .uppercase : nil).foregroundStyle(pal.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var briefing: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Fx.briefingTitle).labLabel(concept).foregroundStyle(pal.load)
                        head
                    }
                    Spacer()
                    Button { lab.workout = .idle } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .medium)).foregroundStyle(pal.ink).tapTarget()
                    }
                    .accessibilityLabel("Bezárás")
                }
                HStack(alignment: .top) {
                    ForEach(Fx.posterFacts, id: \.label) { fact in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(fact.value).font(concept.type.number(30)).foregroundStyle(pal.ink)
                            Text(fact.label).font(concept.type.body(13)).foregroundStyle(pal.graphite)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Text(Fx.briefingList).labLabel(concept).foregroundStyle(pal.graphite).padding(.top, 6)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Fx.exercises) { ex in
                        SheetRule()
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(ex.name).font(concept.type.title(17)).foregroundStyle(pal.ink)
                                Spacer(minLength: 8)
                                Text("\(ex.sets) × \(ex.reps)").font(concept.type.body(15)).foregroundStyle(pal.graphite)
                            }
                            Text("\(ex.last) → \(ex.target)").font(concept.type.title(15)).foregroundStyle(pal.load)
                            Text(ex.why).font(concept.type.body(14)).foregroundStyle(pal.graphite)
                        }
                        .padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                    }
                    SheetRule()
                }
                LabPrimaryButton(title: Fx.start, sense: .load) { lab.workout = .ignition }
            }
            .padding(24)
        }
        .scrollIndicators(.hidden)
    }

    private var ignition: some View {
        ZStack(alignment: .bottomLeading) {
            InkMotion(name: "ignition", fill: true) { lab.workout = .running }
                .ignoresSafeArea()
            head.padding(24).padding(.bottom, 40)
        }
        .contentShape(Rectangle())
        .onTapGesture { lab.workout = .running }
        .accessibilityAction(named: "Tovább") { lab.workout = .running }
    }

    private var player: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    head
                    Spacer()
                    Button { lab.playerHidden = true } label: {
                        Image(systemName: "chevron.down").font(.system(size: 15, weight: .medium)).foregroundStyle(pal.ink).tapTarget()
                    }
                    .accessibilityLabel("Lecsukom, az edzés fut tovább")
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(Int((lab.workoutProgress * 100).rounded())) % megvan").font(concept.type.number(28)).foregroundStyle(pal.ink)
                    RangeBar(value: lab.workoutProgress, top: 1, color: pal.load, track: pal.hair, bandColor: .clear)
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Fx.exercises) { ex in
                        let before = Fx.exercises.prefix(ex.id).reduce(0) { $0 + $1.sets }
                        let done = max(0, min(ex.sets, lab.setsDone - before))
                        SheetRule()
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(ex.name).font(concept.type.title(17)).foregroundStyle(done == ex.sets ? pal.graphite : pal.ink)
                                Text(ex.target).font(concept.type.body(14)).foregroundStyle(pal.graphite)
                            }
                            Spacer(minLength: 8)
                            StepDots(total: ex.sets, done: done, color: pal.load, track: pal.ink.opacity(0.14), size: 10, spacing: 6)
                        }
                        .padding(.vertical, 12)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(ex.name), \(done) / \(ex.sets) sorozat kész")
                    }
                    SheetRule()
                }
                if lab.setsDone < Fx.totalSets {
                    LabPrimaryButton(title: "Sorozat kész", sense: .load) { lab.tickSet() }
                }
                LabQuietButton(title: "Befejezem az edzést") { lab.workout = .completion }
            }
            .padding(24)
        }
        .scrollIndicators(.hidden)
    }

    private var completion: some View {
        VStack(spacing: 22) {
            Spacer()
            InkMotion(name: "completion").aspectRatio(1, contentMode: .fit).padding(.horizontal, 36)
            Text(Fx.workoutDone).font(concept.type.display(34)).textCase(concept == .c ? .uppercase : nil).foregroundStyle(pal.ink)
                .accessibilityAddTraits(.isHeader)
            Text("\(Fx.sessionTitle) · \(lab.setsDone) / \(Fx.totalSets) sorozat").font(concept.type.body(16)).foregroundStyle(pal.graphite)
            Spacer()
            LabPrimaryButton(title: Fx.done, sense: .recovery) { lab.workout = .done }.padding(.horizontal, 24).padding(.bottom, 24)
        }
    }
}
