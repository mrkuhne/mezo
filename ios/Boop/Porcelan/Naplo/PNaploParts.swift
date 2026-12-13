import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the Napló page's parts (experiment mezo-r36n9.438). The shipping `NaploPage` keeps its stores,
// sheets and rules; these are only the new faces: the day's four moments on the plinth, a check-in's answers, the
// averages' pages, one shelf row, the writing well and the journal sheet.

private extension PCHue {
    static let naploStress = PCHue(strong: PC.worse, soft: PC.worse.opacity(0.14), text: PC.ink)
}

// MARK: - The hero: the day's four moments

/// „A nap négy bejelentkezése": the journal on its plinth, how many of the four are done, and the four moments on one
/// raised tile (a done one opens its answers; a missed one inside the window offers „Pótlom"; the open one is the
/// page's one teal action).
struct PNaploHero: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let detail: (LedgerCheckIn) -> PNaploCheckInDetail
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    /// Today with the open moment already done: a fresh check-in overwrites it (nil on other days).
    var onNew: (() -> Void)? = nil
    @State private var selected: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let symbol: [String: String] = [
        "06:30": "sunrise.fill", "10:00": "sun.max.fill", "14:00": "sun.haze.fill", "20:00": "moon.stars.fill",
    ]

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    var body: some View {
        VStack(spacing: PC.gap) {
            let head = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                                    : AnyLayout(HStackLayout(spacing: 16))
            head {
                PCObject("pc-obj-naplo", fallback: "book.closed.fill", hue: .neutral, size: 116)
                VStack(alignment: .leading, spacing: 4) {
                    Text("A nap négy bejelentkezése").pcLabel().accessibilityAddTraits(.isHeader)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(done)").font(PCFont.number(64, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                            .contentTransition(.numericText())
                        Text("/ 4 kész").font(PCFont.display(20, .medium, relativeTo: .title3)).foregroundStyle(PC.ink2)
                    }
                    .accessibilityElement(children: .combine)
                    if let open {
                        Text("A \(open.title.lowercased())i bejelentkezés most nyitva")
                            .font(PCFont.bodyStrong).foregroundStyle(PC.actionText).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            PCTile(padding: 14) {
                VStack(spacing: 14) {
                    let columns = typeSize.isAccessibilitySize
                        ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                        : Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 4)
                    LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                        ForEach(moments) { moment($0) }
                    }
                    if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                        detail(c).transition(.opacity)
                    } else if done > 0 {
                        Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let open {
                        PCPrimaryButton("Most kitöltöm · \(open.title)", symbol: "arrow.right") { onNow(open.slot) }
                            .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést")
                    } else if let onNew {
                        PCSecondaryButton("Új bejelentkezés", symbol: "plus", action: onNew)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: selected)
    }

    @ViewBuilder private func moment(_ m: DayFour.Moment) -> some View {
        let isNow = m.state == .now
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        VStack(spacing: 6) {
            let face = VStack(spacing: 6) {
                disc(m, isNow: isNow, isDone: isDone)
                Text(m.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                status(m)
            }
            .frame(maxWidth: .infinity)
            if isDone {
                Button { selected = selected == m.slot ? nil : m.slot } label: { face.contentShape(Rectangle()) }
                    .buttonStyle(PCPress(tick: false))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(a11y(m))
                    .accessibilityAddTraits(selected == m.slot ? [.isButton, .isSelected] : .isButton)
            } else {
                face.accessibilityElement(children: .ignore).accessibilityLabel(a11y(m))
            }
            if case .missed(let catchUp) = m.state, catchUp {
                Button { onCatchUp(m.slot) } label: {
                    Text("Pótlom").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(PC.actionText)
                        .padding(.horizontal, 12).frame(minHeight: 32)
                        .background(Capsule().fill(PC.actionSoft))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("Pótlom, \(m.title.lowercased())i bejelentkezés")
            }
        }
    }

    private func disc(_ m: DayFour.Moment, isNow: Bool, isDone: Bool) -> some View {
        ZStack {
            if isDone {
                PCRaised(radius: 30)
            } else {
                PCPressed(radius: 30)
            }
            if isNow {
                Circle().strokeBorder(PC.action, lineWidth: 2.5).shadow(color: PC.actionGlow.opacity(0.7), radius: 8)
            } else if case .missed = m.state {
                Circle().strokeBorder(PC.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [3.5, 3.5]))
            }
            if selected == m.slot { Circle().strokeBorder(PC.action.opacity(0.55), lineWidth: 1.5).padding(-4) }
            Image(systemName: Self.symbol[m.slot] ?? "clock.fill")
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .foregroundStyle(isDone ? PC.coolDeep : (isNow ? PC.actionText : PC.ink3))
                .opacity(isDone || isNow ? 1 : 0.7)
            if isDone {
                Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(PC.onAction)
                    .frame(width: 20, height: 20).background(PC.better, in: .circle)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
        .frame(width: 60, height: 60)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func status(_ m: DayFour.Moment) -> some View {
        switch m.state {
        case .done(let time, let energy):
            VStack(spacing: 0) {
                Text(naploTime(time, calendar: calendar)).font(PCFont.number(13, .medium, relativeTo: .footnote)).foregroundStyle(PC.ink2)
                if let energy { Text("energia \(energy)").font(.caption2).foregroundStyle(PC.ink3) }
            }
        case .missed:
            Text("kimaradt").font(.caption).foregroundStyle(PC.ink3)
        case .now:
            Text("most").font(.caption.weight(.semibold)).foregroundStyle(PC.actionText)
        case .upcoming(let when):
            Text(when).font(.caption).foregroundStyle(PC.ink3).multilineTextAlignment(.center)
        }
    }

    private func a11y(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when)"
        }
    }
}

// MARK: - One check-in's answers

/// A done check-in read back: its answers, the optional sentence, and what the watch said then (pressed-in: only to read).
struct PNaploCheckInDetail: View {
    let heading: String
    let pending: Bool
    let answers: [CheckInDetailAnswer]
    let note: String?
    let snapshot: CheckInSnapshotFigures
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCWell(padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Text(vkSentence(heading)).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                    Spacer(minLength: 0)
                    if pending {
                        Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(PC.ink3).accessibilityHidden(true)
                        Text("még a telefonon").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                }
                let cols = Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: typeSize.isAccessibilitySize ? 1 : 3)
                LazyVGrid(columns: cols, alignment: .leading, spacing: 10) {
                    ForEach(answers.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(answers[i].value ?? "–").font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                            Text(answers[i].label).font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(2)
                            if let detail = answers[i].detail {
                                Text(detail).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let note, !note.isEmpty {
                    Text("„\(note)”").font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                PCRule(inset: 0)
                Text(vkSentence("AZ ÓRÁD EKKOR")).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                let watch = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                                         : AnyLayout(HStackLayout(spacing: 0))
                watch {
                    cell("heart.fill", snapshot.hr.map(String.init) ?? "–", "pulzus")
                    cell("waveform.path.ecg", snapshot.hrv.map { String(Int($0.rounded())) } ?? "–", hrvLabel)
                    cell("figure.walk", snapshot.steps ?? "–", "lépés")
                    cell("moon.zzz.fill", sleepText, "alvás")
                }
            }
        }
    }

    private var hrvLabel: String {
        if let hrv = snapshot.hrv, let usual = snapshot.hrvUsual, hrv < usual { return "HRV · lejjebb" }
        return "HRV"
    }

    private var sleepText: String {
        guard let m = snapshot.sleepMinutes else { return "–" }
        return "\(m / 60)ó \(m % 60)p"
    }

    private func cell(_ symbol: String, _ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.caption.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                Text(value).font(PCFont.number(15, .medium, relativeTo: .body)).foregroundStyle(PC.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Text(label).font(.caption2).foregroundStyle(PC.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The averages

/// One page of „A napod átlaga": the answer, the day's average against the week, the four moments as small dials.
struct PNaploAveragePage: View {
    let item: NaploDayAverage
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let hues: [String: PCHue] = ["energy": .load, "mood": .recovery, "stress": .naploStress, "body": .sleep]
    private static let moments = ["Reggel", "Délben", "Délután", "Este"]

    var body: some View {
        let hue = Self.hues[item.id] ?? .recovery
        VStack(alignment: .leading, spacing: 10) {
            Text(item.title).pcLabel(PC.ink2)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(hue.soft))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(item.day.map(naploOneDecimal) ?? "–").font(PCFont.number(52, .semibold, relativeTo: .largeTitle))
                    .foregroundStyle(PC.ink).minimumScaleFactor(0.7).lineLimit(1)
                Text("/ 10 · napi átlag").font(PCFont.body).foregroundStyle(PC.ink2)
            }
            if let v = item.versusWeek {
                Text(v.text).font(PCFont.bodyStrong).foregroundStyle(v.good ? PC.better : PC.worse)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            let cols = Array(repeating: GridItem(.flexible(), spacing: 4), count: typeSize.isAccessibilitySize ? 2 : 4)
            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(Array(zip(Self.moments, item.moments).enumerated()), id: \.offset) { _, p in
                    VStack(spacing: 4) {
                        PCDial(value: p.1.map(Double.init), max: 10, hue: hue, size: 60, valueText: p.1.map(String.init),
                               accessibilityName: p.0)
                        Text(p.0).font(.system(.caption2, design: .rounded).weight(.semibold))
                            .foregroundStyle(p.1 == nil ? PC.ink3 : PC.ink2).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .opacity(p.1 == nil ? 0.55 : 1)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { PCPressed(radius: PC.tileRadius) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
    }

    private var a11y: String {
        var parts = ["\(item.title): napi átlag \(item.day.map(naploOneDecimal) ?? "nincs")"]
        if let v = item.versusWeek { parts.append(v.text) }
        for (m, v) in zip(Self.moments, item.moments) { parts.append("\(m) \(v.map(String.init) ?? "nincs")") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Rows

/// One row of a shelf: the seat, the title, the value on the right and an optional control after it. At accessibility
/// sizes the value and the control drop under the title.
struct PNaploRow<Accessory: View>: View {
    let symbol: String
    let hue: PCHue
    let title: String
    let value: String?
    var line: String?
    var valueColor: Color
    var opens: Bool
    let accessory: Accessory
    @Environment(\.dynamicTypeSize) private var typeSize

    init(symbol: String, hue: PCHue, title: String, value: String?, line: String? = nil, valueColor: Color = PC.ink2,
         opens: Bool = false, @ViewBuilder accessory: () -> Accessory) {
        self.symbol = symbol; self.hue = hue; self.title = title; self.value = value; self.line = line
        self.valueColor = valueColor; self.opens = opens; self.accessory = accessory()
    }

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                PCShelfRow(symbol: symbol, hue: hue, title: title, line: line)
                HStack(spacing: 10) {
                    valueText
                    Spacer(minLength: 0)
                    accessory
                    if opens { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true) }
                }
                .padding(.horizontal, 16).padding(.bottom, 10)
            }
        } else {
            PCShelfRow(symbol: symbol, hue: hue, title: title, line: line, opens: opens) {
                HStack(spacing: 8) { valueText; accessory }
            }
        }
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value).font(.system(.subheadline, design: .rounded).weight(.medium)).monospacedDigit().foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 168, alignment: .trailing)
                .contentTransition(.numericText())
        }
    }
}

extension PNaploRow where Accessory == EmptyView {
    init(symbol: String, hue: PCHue, title: String, value: String?, line: String? = nil, valueColor: Color = PC.ink2,
         opens: Bool = false) {
        self.init(symbol: symbol, hue: hue, title: title, value: value, line: line, valueColor: valueColor, opens: opens) { EmptyView() }
    }
}

/// The − / + pair of a counted mark: pressed-in capsule, two 44-pt halves (the row carries the VoiceOver actions).
struct PNaploStepper: View {
    let minus: (() -> Void)?
    let plus: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            half("minus", enabled: minus != nil) { minus?() }
            Rectangle().fill(PC.hairline).frame(width: 1, height: 22)
            half("plus", enabled: true, action: plus)
        }
        .background { PCPressed(radius: 22) }
        .accessibilityHidden(true)
    }

    private func half(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(enabled ? PC.actionText : PC.ink3.opacity(0.5))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .disabled(!enabled)
    }
}

/// A pressed-in shelf for read-only rows.
struct PNaploWellList<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background { PCPressed(radius: PC.tileRadius) }
    }
}

// MARK: - The writing well

/// „Mai bejegyzések": today a field to write in, a past day a „Hozzáírás" door; under it the day's lines. The field
/// keeps the page's `@FocusState`, so the keyboard bar's „Mentés" and „Kész" keep working.
struct PNaploJournalWell: View {
    let lines: [LedgerJournal]
    let calendar: Calendar
    @Binding var draft: String
    var typing: FocusState<Bool>.Binding
    let saving: Bool
    let problem: String?
    let onSave: () -> Void
    let onLonger: () -> Void
    var isToday = true

    private var shown: [LedgerJournal] {
        lines.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
    }
    private var words: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var cannotSave: Bool { words.isEmpty || saving }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if isToday {
                TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(PC.ink3), axis: .vertical)
                    .lineLimit(2...6)
                    .font(.system(.body, design: .rounded)).foregroundStyle(PC.ink)
                    .tint(PC.action)
                    .focused(typing)
                    .frame(minHeight: 44, alignment: .topLeading)
                    .accessibilityLabel("Napló sor")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions }
                    VStack(alignment: .leading, spacing: 10) { actions }
                }
            } else {
                PCSecondaryButton("Hozzáírás", symbol: "square.and.pencil", action: onLonger)
            }
            if let problem { Text(problem).font(PCFont.footnote).foregroundStyle(PC.worse) }
            if !isToday || !shown.isEmpty { PCRule(inset: 0) }
            if shown.isEmpty {
                Text(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.").font(PCFont.footnote).foregroundStyle(PC.ink3)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(shown) { line in row(line) }
                }
            }
        }
        .padding(PC.tilePadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCPressed(radius: PC.tileRadius) }
    }

    @ViewBuilder private var actions: some View {
        PCPrimaryButton(saving ? "Mentés…" : "Mentés", symbol: "checkmark", compact: true, action: onSave)
            .disabled(cannotSave).opacity(cannotSave ? 0.45 : 1)
        PCSecondaryButton("Másik napra", symbol: "calendar", action: onLonger)
    }

    private func row(_ line: LedgerJournal) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(naploTime(line.capturedAt, calendar: calendar)).font(PCFont.number(13, .medium, relativeTo: .footnote))
                .foregroundStyle(PC.ink3)
            Text(line.text ?? "").font(.system(.body, design: .rounded)).foregroundStyle(PC.ink).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if line.pending {
                Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(PC.ink3)
                    .accessibilityLabel("Még nincs elküldve")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - „A heted" door

/// The weekly page's door, every day: a raised tile with its progress dial.
struct PNaploHetedDoor: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let hasHeti = ahHasHeti(store, testadatok)
        let steps = store.steps(hasHeti: hasHeti)
        let done = store.done(hasHeti: hasHeti)
        Button(action: onOpen) {
            PCTile(padding: 0) {
                PNaploRow(symbol: "book.pages.fill", hue: .sleep, title: "A heted · " + store.range, value: nil,
                          line: store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen"),
                          opens: true) {
                    if steps > 0 {
                        PCDial(value: Double(store.isDone ? steps : done), max: Double(steps), hue: .sleep, size: 44,
                               valueText: store.isDone ? "kész" : "\(done)/\(steps)", accessibilityName: "A heted")
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityHint("Megnyitja a heted")
    }
}

// MARK: - The journal sheet (Porcelán face of `JournalSheet`)

/// The „Másik napra" / „Hozzáírás" log sheet: the same text, the same „Melyik nap" choice and the same
/// `captureJournal` call as `JournalSheet` — only the face is new. `onDone` gets the toast text (nil = left empty).
struct PNaploJournalSheet: View {
    let onDone: (String?) -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @State private var text = ""
    @State private var busy = false
    @State private var problem: String?
    @FocusState private var focused: Bool
    @State private var when: WhenChoice = .previewDefault

    private var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Gyors rögzítés").pcLabel()
                    Text("Napló").font(PCFont.page).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                }
                PCWell(padding: PC.tilePadding) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Mi történt?").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                        TextField("Mi történt?", text: $text, prompt: Text("Egy sor is elég…").foregroundStyle(PC.ink3), axis: .vertical)
                            .lineLimit(3...8)
                            .font(.system(.body, design: .rounded)).foregroundStyle(PC.ink)
                            .tint(PC.action)
                            .focused($focused)
                    }
                }
                whenGroup
                Text("A Napló oldalon látod a nap sorai között; az esti zárás külön kérdez rá a napra.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, PC.margin).padding(.top, 28).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { PCGround(lean: .pale) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                if let problem { Text(problem).font(PCFont.footnote).foregroundStyle(PC.worse) }
                PCPrimaryButton(busy ? "Mentem…" : "Mentem") { Task { await save() } }
                    .disabled(words.isEmpty || busy).opacity(words.isEmpty || busy ? 0.45 : 1)
            }
            .padding(.horizontal, PC.margin).padding(.top, 10).padding(.bottom, 12)
            .background(PC.ground.opacity(0.92))
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Kész") { focused = false }
            }
        }
        .onAppear { focused = true }
        .presentationDetents([.large])
        .presentationBackground(PC.ground)
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
    }

    private var whenGroup: some View {
        let now = BoopClock.now()
        let cal = Calendar.current
        return VStack(alignment: .leading, spacing: 10) {
            PCGroupHead("Melyik nap", line: whenLabel(when, now: now, withTime: false, calendar: cal))
            HStack(spacing: 8) {
                PCChip("Most", selected: when == .now) { when = .now }
                PCChip("Tegnap", selected: when == .yesterday) { when = .yesterday }
                PCChip("Másik nap", selected: { if case .other = when { true } else { false } }()) {
                    when = .other(whenResolved(when, now: now, calendar: cal))
                }
            }
            if case .other = when {
                DatePicker("Melyik nap",
                           selection: Binding(get: { whenResolved(when, now: now, calendar: cal) },
                                              set: { when = .other(whenClamp($0, now: BoopClock.now(), calendar: cal)) }),
                           in: whenEarliest(now: now, calendar: cal)...now, displayedComponents: [.date])
                    .labelsHidden().tint(PC.action)
                    .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 44)
            }
        }
    }

    private func save() async {
        guard let ritmus, !words.isEmpty else { return }
        busy = true
        defer { busy = false }
        let now = BoopClock.now()
        do {
            try await ritmus.captureJournal(text: words, at: whenResolved(when, now: now, calendar: .current))
            onDone(whenToast("Naplóba írva", choice: when, now: now, calendar: .current))
        } catch {
            problem = "Nem tudtam eltenni a telefonra — próbáld újra."
        }
    }
}
