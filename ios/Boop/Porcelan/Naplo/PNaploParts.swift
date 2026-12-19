import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the Napló page's parts (experiment mezo-r36n9.438). The shipping `NaploPage` keeps its stores,
// sheets and rules; these are only the new faces: the day's four moments on the plinth, a check-in's answers, the
// averages' pages, one shelf row, the writing well and the journal sheet.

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

    /// The next moment still to come (only when none is open): the one whose time is written out.
    private var nextUp: String? {
        guard open == nil else { return nil }
        return moments.first { if case .upcoming = $0.state { true } else { false } }?.slot
    }

    var body: some View {
        // the lead card wears the page's own hue: the four beads and one row of actions (owner, 2026-12-17: no count, no object)
        PCTile(padding: 16, tint: .sky) {
            VStack(spacing: 16) {
                let columns = typeSize.isAccessibilitySize
                    ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                    : Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 4)
                LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                    ForEach(moments) { moment($0) }
                }
                if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                    detail(c).transition(.opacity)
                }
                if open != nil || onNew != nil || !missed.isEmpty { actions }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("A nap négy bejelentkezéséből \(done) kész")
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: selected)
    }

    /// The missed moments that can still be caught up.
    private var missed: [DayFour.Moment] {
        moments.filter { if case .missed(let catchUp) = $0.state { catchUp } else { false } }
    }

    /// One row: the catch-up arrow on the left, the open moment's check-in beside it.
    private var actions: some View {
        HStack(spacing: 10) {
            if !missed.isEmpty { catchUp }
            if let open {
                PCPrimaryButton("Check-in \(open.title.lowercased())", symbol: "pencil") { onNow(open.slot) }
                    .accessibilityHint("Elindítja a bejelentkezést")
            } else if let onNew {
                PCRoundButton("plus", label: "Új bejelentkezés", size: 52, action: onNew)
                Spacer(minLength: 0)
            }
        }
    }

    /// One missed moment is caught up at once; with more, the arrow asks which.
    @ViewBuilder private var catchUp: some View {
        if missed.count == 1, let m = missed.first {
            Button { onCatchUp(m.slot) } label: { catchUpFace }
                .buttonStyle(PCPress())
                .accessibilityLabel("Pótlom: \(m.title)")
        } else {
            Menu {
                ForEach(missed) { m in
                    Button { onCatchUp(m.slot) } label: { Label(m.title, systemImage: Self.symbol[m.slot] ?? "clock.fill") }
                }
            } label: { catchUpFace }
            .accessibilityLabel("Kimaradt bejelentkezés pótlása")
        }
    }

    /// A round arrow beside another action; alone in the row (a past day) it says its word.
    private var catchUpFace: some View {
        let alone = open == nil && onNew == nil
        return HStack(spacing: 8) {
            Image(systemName: "arrow.uturn.backward").font(.system(size: alone ? 16 : 20, weight: .semibold, design: .rounded))
            if alone { Text("Pótlás").font(.system(.body, design: .rounded).weight(.semibold)) }
        }
        .foregroundStyle(PC.ink)
        .frame(maxWidth: alone ? .infinity : nil)
        .frame(width: alone ? nil : 52, height: 52)
        .background { PCRaised(radius: 26) }
        .contentShape(Capsule())
    }

    @ViewBuilder private func moment(_ m: DayFour.Moment) -> some View {
        let isNow = m.state == .now
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        VStack(spacing: 6) {
            let face = VStack(spacing: 6) {
                disc(m, isNow: isNow, isDone: isDone)
                Text(m.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                status(m)
            }
            .frame(maxWidth: .infinity)
            if isDone {
                Button { selected = selected == m.slot ? nil : m.slot } label: { face.contentShape(Rectangle()) }
                    .buttonStyle(PCPress(tick: false))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(a11y(m))
                    .accessibilityHint("Koppints a válaszaidért")
                    .accessibilityAddTraits(selected == m.slot ? [.isButton, .isSelected] : .isButton)
            } else {
                face.accessibilityElement(children: .ignore).accessibilityLabel(a11y(m))
            }
        }
    }

    /// A bead: done = raised and filled sky with a check; open / still to come = raised; missed = pressed, dashed.
    private func disc(_ m: DayFour.Moment, isNow: Bool, isDone: Bool) -> some View {
        ZStack {
            if case .missed = m.state {
                PCPressed(radius: 30)
            } else {
                PCRaised(radius: 30)
            }
            if isDone {
                Circle().fill(LinearGradient(colors: [PCHue.sky.strong.opacity(0.78), PCHue.sky.strong], startPoint: .top, endPoint: .bottom))
                    .padding(3)
            }
            if isNow {
                Circle().strokeBorder(PC.action, lineWidth: 2.5).shadow(color: PC.actionGlow.opacity(0.7), radius: 8)
            } else if case .missed = m.state {
                Circle().strokeBorder(PC.ink2.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [3.5, 3.5]))
            }
            if selected == m.slot { Circle().strokeBorder(PC.action.opacity(0.55), lineWidth: 1.5).padding(-4) }
            PCSymbol(isDone ? "checkmark" : (Self.symbol[m.slot] ?? "clock.fill"))
                .font(.system(size: isDone ? 20 : 22, weight: isDone ? .heavy : .semibold, design: .rounded))
                .foregroundStyle(isDone ? PC.onAction : (isNow ? PC.actionText : PC.ink2))
                .opacity(isDone || isNow ? 1 : 0.75)
        }
        .frame(width: 60, height: 60)
        .accessibilityHidden(true)
    }

    /// Only the next moment to come writes its time; a done one's time and energy live in the spoken label and the tap-open answers.
    @ViewBuilder private func status(_ m: DayFour.Moment) -> some View {
        if case .upcoming(let when) = m.state, m.slot == nextUp {
            Text(when).font(PCFont.number(13, .medium, relativeTo: .footnote)).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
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
                PCSymbol("applewatch").font(.subheadline.weight(.semibold)).foregroundStyle(PC.ink2)
                    .accessibilityLabel("Az órád ekkor")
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
                PCSymbol(symbol).font(.caption.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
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

/// „A napod átlaga" as a free carousel (owner, 2026-12-17): one pastel card per answer, always open — its icon and name,
/// the day's average with the trend against the week, and the four moments as small dials.
struct PNaploAverageCarousel: View {
    let items: [NaploDayAverage]
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let hues: [String: PCHue] = ["energy": .load, "mood": .recovery, "stress": .protein, "body": .lavender]
    private static let symbols: [String: String] = ["energy": "bolt.fill", "mood": "face.smiling", "stress": "waveform.path.ecg",
                                                    "body": "figure.stand"]
    private static let moments = ["Reggel", "Délben", "Délután", "Este"]
    private static let momentSymbols = ["sunrise.fill", "sun.max.fill", "sun.haze.fill", "moon.stars.fill"]

    var body: some View {
        PCCarousel(items: items, pageWidthFraction: items.count == 1 ? 1 : 0.9) { card($0) }
    }

    private func hue(_ item: NaploDayAverage) -> PCHue { Self.hues[item.id] ?? .recovery }

    /// The trend against the week: nil without a comparison; flat inside the same 0.3 band the sentence uses.
    private func trend(_ item: NaploDayAverage) -> (symbol: String, color: Color)? {
        guard let day = item.day, let week = item.week, let v = item.versusWeek else { return nil }
        let diff = day - week
        if abs(diff) < 0.3 { return ("arrow.right", PC.ink2) }
        return (diff > 0 ? "arrow.up.right" : "arrow.down.right", v.good ? PC.better : PC.worse)
    }

    private func card(_ item: NaploDayAverage) -> some View {
        let h = hue(item)
        return PCTile(padding: 16, tint: h) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    PCSymbol(Self.symbols[item.id] ?? "circle.fill")
                        .font(.system(size: 20, weight: .semibold, design: .rounded)).foregroundStyle(h.text)
                        .frame(width: 36, height: 36).background(Circle().fill(h.soft))
                    Text(item.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Text(item.day.map(naploOneDecimal) ?? "–").font(PCFont.number(32, .semibold, relativeTo: .title))
                        .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                    if let t = trend(item) {
                        PCSymbol(t.symbol).font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(t.color)
                    }
                }
                dials(item)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y(item) + position(item))
    }

    /// The old carousel's „1 / 4" for VoiceOver, now in each card's label.
    private func position(_ item: NaploDayAverage) -> String {
        guard items.count > 1, let i = items.firstIndex(where: { $0.id == item.id }) else { return "" }
        let of = [2: "kettőből", 3: "háromból", 4: "négyből"][items.count] ?? "\(items.count) közül"
        return ". \(i + 1). kártya a \(of)"
    }

    private func dials(_ item: NaploDayAverage) -> some View {
        let h = hue(item)
        let cols = Array(repeating: GridItem(.flexible(), spacing: 4), count: typeSize.isAccessibilitySize ? 2 : 4)
        return LazyVGrid(columns: cols, spacing: 8) {
            ForEach(Array(zip(Self.moments, item.moments).enumerated()), id: \.offset) { i, p in
                VStack(spacing: 4) {
                    PCDial(value: p.1.map(Double.init), max: 10, hue: h, size: 60, valueText: p.1.map(String.init),
                           accessibilityName: p.0)
                    PCSymbol(Self.momentSymbols[i]).font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(h.text)
                }
                .frame(maxWidth: .infinity)
                .opacity(p.1 == nil ? 0.55 : 1)
            }
        }
        .environment(\.pcGroove, PC.shade(0.11))
    }

    private func a11y(_ item: NaploDayAverage) -> String {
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
                    if opens { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink2).accessibilityHidden(true) }
                }
                .padding(.horizontal, 16).padding(.bottom, 10)
            }
        } else {
            PCShelfRow(symbol: symbol, hue: hue, title: title, line: line) {
                HStack(spacing: 8) {
                    valueText; accessory
                    if opens { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink2).accessibilityHidden(true) }
                }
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
            PCSymbol(symbol).font(.system(size: 14, weight: .bold, design: .rounded))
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

    /// While he writes, the figure steps aside and the line gets the whole width.
    private var writing: Bool { typing.wrappedValue || !words.isEmpty }

    var body: some View {
        PCSceneCard(hue: .sky, scene: "iras", object: "pc-obj-naplo", fallback: "book.closed.fill", height: 172, share: 0.43,
                    figureShown: !writing, footShown: !shown.isEmpty || problem != nil) {
            if isToday {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("", text: $draft, prompt: Text("Mi történt?").foregroundStyle(PC.ink2), axis: .vertical)
                        .lineLimit(2...6)
                        .font(.system(.body, design: .rounded)).foregroundStyle(PC.ink)
                        .tint(PC.action)
                        .focused(typing)
                        .frame(minHeight: 44, alignment: .topLeading)
                        .padding(12)
                        .background { PCPressed(radius: 18) }
                        .accessibilityLabel("Napló sor")
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { actions }
                        VStack(alignment: .leading, spacing: 10) { actions }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    if shown.isEmpty { Text("Nincs napló-sor.").font(PCFont.body).foregroundStyle(PC.ink2) }
                    PCRoundButton("pencil", label: "Hozzáírás", size: 56, action: onLonger)
                }
            }
        } foot: {
            VStack(alignment: .leading, spacing: 12) {
                if let problem { Text(problem).font(PCFont.footnote).foregroundStyle(PC.worse) }
                ForEach(shown) { line in row(line) }
            }
        }
        .animation(PCMotion.component, value: writing)
    }

    @ViewBuilder private var actions: some View {
        PCRoundButton("checkmark", label: saving ? "Mentés folyamatban" : "Mentés", filled: true, action: onSave)
            .disabled(cannotSave).opacity(cannotSave ? 0.45 : 1)
        PCRoundButton("calendar", label: "Másik napra", action: onLonger)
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
        let line = store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")
        Button(action: onOpen) {
            PCTile(padding: 0, tint: .sleep) {
                PNaploRow(symbol: "book.pages.fill", hue: .sleep, title: "A heted · " + store.range, value: nil, opens: true) {
                    if steps > 0 {
                        PCDial(value: Double(store.isDone ? steps : done), max: Double(steps), hue: .sleep, size: 44,
                               valueText: store.isDone ? "kész" : "\(done)/\(steps)", accessibilityName: "A heted")
                    }
                }
            }
        }
        .accessibilityLabel("A heted, \(store.range). \(line)")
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
    @Environment(\.pcSkin) private var skin
    @State private var text = ""
    @State private var busy = false
    @State private var problem: String?
    @FocusState private var focused: Bool
    @State private var when: WhenChoice = .previewDefault
    @State private var calendarOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Napló").font(PCFont.page).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    // the old sheet's close button (VKSheetFrame); leaving keeps nothing and shows no toast
                    PCRoundButton("xmark", label: "Bezárás", size: 40) { onDone(nil) }
                }
                PCWell(padding: PC.tilePadding) {
                    TextField("Mi történt?", text: $text, prompt: Text("Egy sor is elég…").foregroundStyle(PC.ink3), axis: .vertical)
                        .lineLimit(3...8)
                        .font(.system(.body, design: .rounded)).foregroundStyle(PC.ink)
                        .tint(PC.action)
                        .focused($focused)
                }
                whenGroup
            }
            .padding(.horizontal, PC.margin).padding(.top, 28).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { PCGround(lean: .pale) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                if let problem { Text(problem).font(PCFont.footnote).foregroundStyle(PC.worse) }
                PCRoundButton("checkmark", label: busy ? "Mentés folyamatban" : "Mentés", filled: true, size: 56) { Task { await save() } }
                    .disabled(words.isEmpty || busy).opacity(words.isEmpty || busy ? 0.45 : 1)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, PC.margin).padding(.top, 10).padding(.bottom, 12)
            .background(skin.ground.opacity(0.92))
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button { focused = false } label: { Image(systemName: "checkmark") }
                    .accessibilityLabel("Kész")
            }
        }
        .onAppear {
            #if DEBUG
            // Simulator review: `-naploJournalCalendar YES` drops the calendar open (and leaves the keyboard down).
            if UserDefaults.standard.bool(forKey: "naploJournalCalendar") { calendarOpen = true; return }
            #endif
            focused = true
        }
        .presentationDetents([.large])
        .presentationBackground(skin.ground)
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
    }

    /// „Most" · „Tegnap" · a small calendar that drops a month open (owner, 2026-12-19: „a másik nap gomb béna, legyen
    /// egy kis naptár ikon helyette és akkor nyíljon le egy naptár"); a picked day stands as the selected chip.
    private var whenGroup: some View {
        let now = BoopClock.now()
        let cal = Calendar.current
        let other: Date? = { if case .other(let d) = when { d } else { nil } }()
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PCChip("Most", selected: when == .now) { when = .now; dropCalendar(false) }
                PCChip("Tegnap", selected: when == .yesterday) { when = .yesterday; dropCalendar(false) }
                if let other {
                    PCChip(whenLabel(.other(other), now: now, withTime: false, calendar: cal), selected: true) {
                        dropCalendar(!calendarOpen)
                    }
                }
                PCRoundButton("calendar", label: "Másik nap", filled: calendarOpen) { dropCalendar(!calendarOpen) }
                    .accessibilityHint(calendarOpen ? "Bezárja a naptárt" : "Naptárt nyit")
            }
            if calendarOpen {
                PCWell(padding: 8) {
                    DatePicker("Melyik nap",
                               selection: Binding(get: { other ?? whenResolved(when, now: now, calendar: cal) },
                                                  set: { when = .other(whenClamp($0, now: BoopClock.now(), calendar: cal)); dropCalendar(false) }),
                               in: whenEarliest(now: now, calendar: cal)...now, displayedComponents: [.date])
                        .datePickerStyle(.graphical).labelsHidden().tint(PCHue.sky.strong)
                        .environment(\.locale, Locale(identifier: "hu_HU"))
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func dropCalendar(_ open: Bool) {
        guard open != calendarOpen else { return }
        if reduceMotion { calendarOpen = open } else { withAnimation(PCMotion.component) { calendarOpen = open } }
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
