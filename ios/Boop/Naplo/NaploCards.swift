import SwiftUI
import BoopCore
import BoopDesign

// The Napló tab's cards (`mezo-r36n9.288.5`), all from the S1 kit (spec §11).

// MARK: - Check-in

/// Today's latest check-in as the card shows it: the five core answers (1–10) and its time; nil = none today.
struct NaploCheckinSummary: Equatable {
    struct Item: Equatable, Identifiable { let id: String; let title: String; let value: Int?; let higherIsWorse: Bool }
    let time: Date
    let items: [Item]
    let count: Int

    static let order: [(key: String, title: String, worse: Bool)] = [
        ("energy", "Energia", false), ("mood", "Hangulat", false), ("stress", "Stressz", true),
        ("body", "Test", false), ("mental", "Fej", false),
    ]

    init?(_ checkIns: [LedgerCheckIn]) {
        // the newest answer of each item, so a short evening check-in does not blank the morning's other answers
        let sorted = checkIns.sorted { $0.capturedAt > $1.capturedAt }
        guard let latest = sorted.first(where: { c in Self.order.contains { c.values[$0.key] != nil } }) else { return nil }
        time = latest.capturedAt
        count = checkIns.count
        items = Self.order.map { o in
            Item(id: o.key, title: o.title, value: sorted.lazy.compactMap { $0.values[o.key] }.first, higherIsWorse: o.worse)
        }
    }
}

struct NaploCheckinCard: View {
    let checkIn: NaploCheckinSummary?
    let calendar: Calendar
    let evening: Bool
    let onCheckIn: () -> Void
    let onClose: () -> Void

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 14) {
                VKCardHead(icon: "checkmark.bubble.fill", title: "Bejelentkezés",
                           trailing: checkIn.map { "\(naploTime($0.time, calendar: calendar))" }, arrow: false)
                if let checkIn {
                    VStack(spacing: 10) {
                        ForEach(checkIn.items) { item in bar(item) }
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    Text("Még nincs mai bejelentkezés. Fél perc, és Boop jobban érti a napodat.")
                        .font(.body).foregroundStyle(VK.ink.opacity(0.88)).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { buttons }
                    VStack(alignment: .leading, spacing: 10) { buttons }
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        NaploPillButton(title: checkIn == nil ? "Bejelentkezés" : "Új bejelentkezés", icon: "plus", prominent: checkIn == nil,
                        action: onCheckIn)
        if evening {
            NaploPillButton(title: "Napzárás", icon: "moon.stars.fill", prominent: false, action: onClose)
        }
    }

    private func bar(_ item: NaploCheckinSummary.Item) -> some View {
        HStack(spacing: 10) {
            Text(item.title).font(.subheadline).foregroundStyle(VK.ink2)
                .frame(minWidth: 78, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    if let v = item.value {
                        Capsule().fill(color(item, v)).frame(width: geo.size.width * CGFloat(v) / 10)
                    }
                }
            }
            .frame(height: 6)
            Text(item.value.map(String.init) ?? "–").font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(item.value == nil ? VK.ink3 : VK.ink).frame(minWidth: 22, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.value.map { "\(item.title): \($0) a tízből" } ?? "\(item.title): nincs válasz")
    }

    private func color(_ item: NaploCheckinSummary.Item, _ v: Int) -> Color {
        let good = item.higherIsWorse ? v <= 4 : v >= 7
        let bad = item.higherIsWorse ? v >= 7 : v <= 3
        return good ? VK.regen : (bad ? VK.worse : Color.white.opacity(0.55))
    }
}

struct NaploPillButton: View {
    let title: String
    let icon: String
    let prominent: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(prominent ? Color.black : VK.ink)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(prominent ? AnyShapeStyle(VK.terheles2) : AnyShapeStyle(Color.white.opacity(0.10)), in: .capsule)
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Quick marks

struct NaploMarksGrid: View {
    let water: (ml: Int, target: Int)?
    let waterProblem: Bool
    let caffeine: Int?
    let alcohol: Int?
    let onWater: () -> Void
    let onMark: (DayMarkKind, Int) -> Void
    let onSupplements: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let w = water
        let tiles: [AnyView] = [
            AnyView(tile(icon: "drop.fill", hue: VK.fat, title: "Víz",
                 value: w.map { waterLabel($0.ml) } ?? "–",
                 sub: w.map { $0.target > 0 ? "cél: \(waterLabel($0.target))" : "ma" } ?? (waterProblem ? "most nem elérhető" : "betöltés…"),
                 plus: "+2 dl", a11y: w.map { "Víz, ma \(waterLabel($0.ml)). Koppints: két deci hozzáadása." } ?? "Víz, most nem elérhető.",
                 action: onWater, undo: nil)
                .disabled(w == nil)),
            AnyView(tile(icon: "cup.and.saucer.fill", hue: VK.terheles2, title: "Koffein",
                 value: caffeine.map(String.init) ?? "–", sub: "csésze ma", plus: "+1",
                 a11y: "Koffein, ma \(caffeine ?? 0) csésze. Koppints: egy csésze hozzáadása.",
                 action: { onMark(.caffeine, 1) }, undo: (caffeine ?? 0) > 0 ? { onMark(.caffeine, -1) } : nil)),
            AnyView(tile(icon: "wineglass.fill", hue: VK.protein, title: "Alkohol",
                 value: alcohol.map(String.init) ?? "–", sub: "ital ma", plus: "+1",
                 a11y: "Alkohol, ma \(alcohol ?? 0) ital. Koppints: egy ital hozzáadása.",
                 action: { onMark(.alcohol, 1) }, undo: (alcohol ?? 0) > 0 ? { onMark(.alcohol, -1) } : nil)),
            AnyView(tile(icon: "pills.fill", hue: VK.regen2, title: "Kiegészítők", value: "Adagok", sub: "a mai bevétel", plus: nil,
                 a11y: "Kiegészítők. Megnyitja a mai adagokat.", action: onSupplements, undo: nil)),
        ]
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) { ForEach(0..<tiles.count, id: \.self) { tiles[$0] } }
        } else {
            // a Grid row takes its tallest tile's height, so the four tiles line up
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow { tiles[0]; tiles[1] }
                GridRow { tiles[2]; tiles[3] }
            }
        }
    }

    private func tile(icon: String, hue: Color, title: String, value: String?, sub: String, plus: String?, a11y: String,
                      action: @escaping () -> Void, undo: (() -> Void)?) -> some View {
        Button(action: action) {
            VKCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 7) {
                        Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(hue)
                            .frame(width: 30, height: 30)
                            .background(hue.opacity(0.18), in: .circle)
                            .shadow(color: hue.opacity(0.45), radius: 8)
                        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).lineLimit(2)
                        Spacer(minLength: 4)
                        if let plus {
                            Text(plus).font(.footnote.weight(.bold)).foregroundStyle(VK.ink)
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .background(Color.white.opacity(0.12), in: .capsule)
                        } else {
                            Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3)
                        }
                    }
                    if let value {
                        Text(value).font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                            .foregroundStyle(value == "–" ? VK.ink3 : VK.ink).lineLimit(1).minimumScaleFactor(0.6)
                            .contentTransition(.numericText())
                    }
                    Text(sub).font(.caption).foregroundStyle(VK.ink3).lineLimit(2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .buttonStyle(PressStyle())
        .frame(maxHeight: .infinity)
        .contextMenu {
            if let undo { Button("Egy levonása", systemImage: "minus.circle", action: undo) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
        .accessibilityAddTraits(.isButton)
        .accessibilityActions {
            if let undo { Button("Egy levonása", action: undo) }
        }
    }
}

// MARK: - Journal

struct NaploJournalCard: View {
    let lines: [LedgerJournal]
    let calendar: Calendar
    @Binding var draft: String
    var typing: FocusState<Bool>.Binding
    let saving: Bool
    let problem: String?
    let onSave: () -> Void
    let onLonger: () -> Void

    private var shown: [LedgerJournal] {
        lines.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
    }
    private var words: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 14) {
                TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(VK.ink3), axis: .vertical)
                    .lineLimit(2...6)
                    .font(.body).foregroundStyle(VK.ink)
                    .focused(typing)
                    .padding(14)
                    .background(Color.white.opacity(0.06), in: .rect(cornerRadius: 16, style: .continuous))
                    .accessibilityLabel("Napló sor")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions }
                    VStack(alignment: .leading, spacing: 10) { actions }
                }
                if let problem { Text(problem).font(.footnote).foregroundStyle(VK.worse) }
                if shown.isEmpty {
                    Text("Ma még nincs napló-sor.").font(.footnote).foregroundStyle(VK.ink3)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(shown) { line in row(line) }
                    }
                }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        NaploPillButton(title: saving ? "Mentés…" : "Mentés", icon: "checkmark", prominent: !words.isEmpty, action: onSave)
            .disabled(words.isEmpty || saving)
        NaploPillButton(title: "Másik napra", icon: "calendar", prominent: false, action: onLonger)
    }

    private func row(_ line: LedgerJournal) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(naploTime(line.capturedAt, calendar: calendar)).font(.footnote.weight(.semibold)).monospacedDigit()
                .foregroundStyle(VK.ink3)
            Text(line.text ?? "").font(.body).foregroundStyle(VK.ink.opacity(0.9)).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if line.pending {
                Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(VK.ink3)
                    .accessibilityLabel("Még nincs elküldve")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Activities

struct NaploActivitiesCard: View {
    let session: Brief.Session?
    let sport: [Brief.Sport]
    let loaded: Bool
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 4) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 4) {
                        VKCardHead(icon: "figure.run", title: "Mai mozgás").padding(.bottom, 8)
                        if let session {
                            VKTimelineRow(time: session.time ?? session.plannedTime ?? "–", title: session.title,
                                          detail: detail(done: session.done, minutes: session.doneMinutes ?? session.minutes, planned: "tervezett edzés"),
                                          color: VK.terheles, icon: "dumbbell.fill", planned: !session.done, last: sport.isEmpty)
                        }
                        ForEach(Array(sport.enumerated()), id: \.offset) { i, s in
                            VKTimelineRow(time: s.time, title: SportKind(wire: s.sport).name,
                                          detail: detail(done: s.done, minutes: s.doneMinutes ?? s.minutes, planned: "tervezett"),
                                          color: VK.regen, icon: "figure.run", planned: !s.done, last: i == sport.count - 1)
                        }
                        if session == nil && sport.isEmpty {
                            Text(loaded ? "Ma még nincs edzés vagy sport." : "A mai mozgás betöltése…")
                                .font(.body).foregroundStyle(VK.ink2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Megnyitja az Edzés fület")
                NaploPillButton(title: "Sport rögzítése", icon: "plus", prominent: false, action: onLog).padding(.top, 12)
            }
        }
    }

    private func detail(done: Bool, minutes: Int?, planned: String) -> String {
        let m = minutes.map { "\($0) perc" }
        return done ? (["kész", m].compactMap { $0 }.joined(separator: " · ")) : ([planned, m].compactMap { $0 }.joined(separator: " · "))
    }
}

// MARK: - Mai számok

struct NaploNumbersGrid: View {
    let numbers: NaploNumbers
    let foodLoaded: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2)
        VStack(spacing: 12) {
            LazyVGrid(columns: columns, spacing: 12) {
                VKValueCard(icon: "fork.knife", title: "Kaja-pontszám", value: numbers.kaja.map(String.init), unit: "/100",
                            delta: nil, deltaColor: VK.ink2,
                            note: numbers.kaja == nil ? (foodLoaded ? "Még nincs pontozott étkezés" : "Betöltés…") : "a mai étkezések átlaga")
                stressCard
                VKValueCard(icon: "dumbbell.fill", title: "Edzés", value: numbers.edzes.map(String.init), unit: "perc",
                            delta: nil, deltaColor: VK.ink2, note: numbers.edzes == nil ? "Ma még nincs kész edzés" : "a mai edzés")
                VKValueCard(icon: "heart.fill", title: "Kardió", value: numbers.kardio.map(String.init), unit: "perc",
                            delta: nil, deltaColor: VK.ink2, note: numbers.kardio == nil ? "Ma még nincs sport" : "a mai sport együtt")
            }
            stepsCard
        }
    }

    private var stressCard: some View {
        let s = numbers.stress
        let delta: String? = s.flatMap { s in
            switch s.tone {
            case .worse: "a szokottnál magasabb"
            case .better: "a szokottnál alacsonyabb"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let color: Color = switch s?.tone { case .worse: VK.worse; case .better: VK.better; default: VK.ink2 }
        let note = s == nil ? "Nincs mai bejelentkezés" :
            (s?.baseline.map { String(format: "átlagod: %.1f", $0).replacingOccurrences(of: ".", with: ",") } ?? "a bejelentkezésből, 1–10")
        return VKValueCard(icon: "waveform.path.ecg", title: "Stressz", value: s.map { String($0.value) }, unit: "/10",
                           delta: delta, deltaColor: color, note: note)
    }

    private var stepsCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                VKCardHead(icon: "figure.walk", title: "Lépés", trailing: "cél: \(numbers.stepsGoal.formatted(.number.locale(Locale(identifier: "hu_HU"))))", arrow: false)
                if let steps = numbers.steps {
                    VKNumber(steps.formatted(.number.locale(Locale(identifier: "hu_HU"))), unit: "lépés")
                    VKTickBar(fraction: min(Double(steps) / Double(max(numbers.stepsGoal, 1)), 1), hue: VK.terheles)
                        .frame(height: 30)
                } else {
                    VKNumber("–", unit: "lépés", muted: true)
                    Text("Nincs mai lépésadat").font(.caption).foregroundStyle(VK.ink3)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(numbers.steps.map { "Lépés: \($0), a cél \(numbers.stepsGoal)" } ?? "Lépés: nincs mai adat")
    }
}

// MARK: - Earlier days

/// The 13 days before today, newest first — an empty day is a row too; a tap opens the day detail.
struct NaploPastDays: View {
    let env: RitmusEnvironment
    let open: (String) -> Void

    var body: some View {
        let range = NaploDays.range(endingOn: env.today)
        let (closes, checkIns) = NaploDays.sources(from: NaploDays.days(from: range.from, to: range.to).map { env.ledger.ledger(for: $0) })
        let rows = NaploDays.rows(closes: closes, checkIns: checkIns, from: range.from, to: range.to)
        let entries = NaploDays.weekEntries(rows: rows, today: env.today, count: NaploDays.span).filter { $0.id != env.today }
        VKCard(padding: 0) {
            VStack(spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { i, entry in
                    Button { open(entry.id) } label: { row(entry) }
                        .buttonStyle(.plain)
                    if i < entries.count - 1 { Rectangle().fill(VK.hairline).frame(height: 1).padding(.leading, 18) }
                }
            }
        }
    }

    private func row(_ entry: NaploListEntry) -> some View {
        let label = NaploDate.label(entry.id, today: env.today, calendar: env.calendar)
        let marks = env.dayMarks.counts(day: entry.id)
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(summary(entry, marks: marks)).font(.footnote).foregroundStyle(VK.ink3).lineLimit(2)
            }
            Spacer(minLength: 8)
            if case .day(let row) = entry, row.pending {
                Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(VK.ink3).accessibilityLabel("Még nincs elküldve")
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).accessibilityHidden(true)
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a nap részleteit")
    }

    private func summary(_ entry: NaploListEntry, marks: [DayMarkKind: Int]) -> String {
        var parts: [String] = []
        if case .day(let row) = entry {
            if let w = row.ratingWord { parts.append(w) }
            if !row.points.isEmpty { parts.append("\(row.points.count) bejelentkezés") }
            if let j = row.journalLine { parts.append("„\(j)”") }
        }
        if let c = marks[.caffeine], c > 0 { parts.append("\(c) kávé") }
        if let a = marks[.alcohol], a > 0 { parts.append("\(a) ital") }
        return parts.isEmpty ? "Üres nap" : parts.joined(separator: " · ")
    }
}

// MARK: - Placeholder

struct NaploPlaceholderCards: View {
    var body: some View {
        VStack(spacing: VK.gap) {
            ForEach(0..<3, id: \.self) { _ in
                VKCardBackground().frame(height: 140)
            }
        }
        .redacted(reason: .placeholder)
        .accessibilityLabel("Betöltés")
    }
}
