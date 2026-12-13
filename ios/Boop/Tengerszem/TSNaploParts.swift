import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Tengerszem — the Napló face's own parts (design experiment `mezo-r36n9.432`). Pure drawing fed by the host
// (`NaploPage`): every value, builder and action comes in from `TSNaploFace.swift`; the only state here is
// presentation (which moment's answers are open, whether a fold is open, the first rise).

// MARK: - First appearance

/// Hands its content a `shown` flag that turns on once, so the sections can rise in with `.tsRise`.
struct TSNaploReveal<Content: View>: View {
    private let content: (Bool) -> Content
    @State private var shown = false

    init(@ViewBuilder content: @escaping (Bool) -> Content) { self.content = content }

    var body: some View {
        content(shown).onAppear { shown = true }
    }
}

// MARK: - Glance: the day's four check-ins as numbered steps

/// The first panel: „A nap négy bejelentkezése" with its „N / 4 kész" on the right, the four moments as the
/// reference's numbered steps (done = check, open = sage ring „most", missed = blush dashed „kimaradt"), Atlas's line
/// about the day in the serif voice and the one thing still open as the sage button. A done step opens its answers
/// right under the panel (the host's `VKCheckInDetail`); the open step starts the check-in; a catch-up-able missed
/// step is *Pótlom*. Past days read only, with *Pótlom* inside the host's 7-day window.
struct TSNaploGlance: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let isToday: Bool
    /// Atlas's sentence about the closed day, when there is one.
    let atlasLine: String?
    let detail: (LedgerCheckIn) -> AnyView
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    /// Today with no open moment: a fresh check-in (nil on other days).
    let onNew: (() -> Void)?
    /// Today: take the owner to the day's journal field (nil on other days).
    let onWrite: (() -> Void)?

    @State private var selected: String?
    @Environment(\.accessibilityReduceMotion) private var still

    static let adjectives: [String: String] = ["06:30": "reggeli", "10:00": "déli", "14:00": "délutáni", "20:00": "esti"]

    /// „a déli" / „az esti" — the moment with its article, for sentences and hints.
    static func named(_ m: DayFour.Moment) -> String {
        let adj = adjectives[m.slot] ?? m.title.lowercased()
        let vowel = adj.first.map { "aáeéiíoóöőuúüű".contains($0) } ?? false
        return (vowel ? "az " : "a ") + adj
    }

    private static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }
    /// The latest missed moment that can still be caught up (on a past day: the evening close first).
    private var catchUp: DayFour.Moment? { moments.last { $0.state == .missed(catchUp: true) } }
    /// Every other catch-up-able moment: a small ghost button each, so no *Pótlom* is lost.
    private var otherCatchUps: [DayFour.Moment] {
        moments.filter { $0.state == .missed(catchUp: true) && $0.slot != (open == nil ? catchUp?.slot : nil) }
    }
    private var shownCheckIn: LedgerCheckIn? {
        guard let selected else { return nil }
        return checkIns.filter { $0.slot == selected }.max { $0.capturedAt < $1.capturedAt }
    }
    private var hasAction: Bool { open != nil || catchUp != nil || onWrite != nil || onNew != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSPanel {
                VStack(alignment: .leading, spacing: 16) {
                    head
                    TSSteps(steps, onTap: tapped)
                    energies
                    sentence
                    if shownCheckIn == nil, done > 0 {
                        Text("Koppints egy kész bejelentkezésre a válaszaidért.")
                            .font(TSType.small).foregroundStyle(TS.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if hasAction { actions }
                }
            }
            if let c = shownCheckIn {
                detail(c).transition(still ? .opacity : .opacity.combined(with: .offset(y: -8)))
            }
        }
        .animation(still ? nil : TSMotion.component, value: selected)
    }

    // MARK: head, steps

    private var head: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                title
                Spacer(minLength: 8)
                count
            }
            VStack(alignment: .leading, spacing: 6) {
                title
                count
            }
        }
    }

    private var title: some View {
        Text("A nap négy bejelentkezése").tsPanelTitle().accessibilityAddTraits(.isHeader)
    }

    private var count: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("\(done)").font(TSType.numberS).foregroundStyle(TS.ink)
                .contentTransition(.numericText())
            Text("/ 4 kész").font(TSType.label).foregroundStyle(TS.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Négyből \(done) kész")
    }

    private var steps: [TSStep] {
        moments.map { m in
            switch m.state {
            case .done(let time, _):
                TSStep(id: m.slot, label: m.title, note: naploTime(time, calendar: calendar), state: .done)
            case .now:
                TSStep(id: m.slot, label: m.title, note: "most", state: .current)
            case .missed:
                TSStep(id: m.slot, label: m.title, note: "kimaradt", state: .missed)
            case .upcoming(let when):
                TSStep(id: m.slot, label: m.title, note: when.isEmpty ? nil : when, state: .todo)
            }
        }
    }

    private func tapped(_ step: TSStep) {
        guard let m = moments.first(where: { $0.slot == step.id }) else { return }
        switch m.state {
        case .done: selected = selected == m.slot ? nil : m.slot
        case .now: onNow(m.slot)
        case .missed(catchUp: true): onCatchUp(m.slot)
        default: break
        }
    }

    /// The energy each done moment answered (the old pebble captions), kept as one quiet line.
    @ViewBuilder private var energies: some View {
        let parts: [String] = moments.compactMap { m in
            if case .done(_, let energy) = m.state, let energy { return "\(m.title) \(energy)" }
            return nil
        }
        if !parts.isEmpty {
            Text("Energia: " + parts.joined(separator: " · "))
                .font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Energia a bejelentkezéseknél: " + parts.joined(separator: ", "))
        }
    }

    /// What the day says in one line: Atlas's sentence about the closed day, else the state of the moments.
    private var stateLine: String? {
        if let open { return Self.capitalized(Self.named(open)) + " bejelentkezés most nyitva." }
        if !moments.isEmpty, done == moments.count {
            return isToday ? "Ma mind a négy megvan." : "Ezen a napon mind a négy megvolt."
        }
        if catchUp != nil { return isToday ? "A mai napból még pótolhatsz." : "Erről a napról még pótolhatsz." }
        return isToday ? nil : "Ezt a napot már csak visszanézed."
    }

    @ViewBuilder private var sentence: some View {
        if let atlasLine {
            TSAtlasNote(atlasLine, large: true)
            // a past day always says that it is one, even under Atlas's sentence
            if !isToday, let line = stateLine {
                Text(line).font(TSType.label).foregroundStyle(TS.ink2).fixedSize(horizontal: false, vertical: true)
            }
        } else if let line = stateLine {
            Text(line).font(TSType.voiceL).foregroundStyle(TS.ink)
                .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: the one thing still open

    private var catchUpLead: some View {
        Label("Pótlom", systemImage: "arrow.uturn.backward").font(TSType.small.weight(.semibold))
            .foregroundStyle(TS.ink2).accessibilityHidden(true)
    }

    @ViewBuilder private var catchUpChips: some View {
        ForEach(otherCatchUps) { m in
            TSChip(m.title, on: false) { onCatchUp(m.slot) }
                .accessibilityLabel("Pótlom · \(m.title)")
                .accessibilityHint("Utólag kitöltöd \(Self.named(m)) bejelentkezést")
        }
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: 10) {
            if let open {
                TSButton("Most kitöltöm · \(open.title)", icon: "arrow.right") { onNow(open.slot) }
                    .accessibilityHint("Elindítja \(Self.named(open)) bejelentkezést")
            } else if let catchUp {
                TSButton("Pótlom · \(catchUp.title)", icon: "arrow.uturn.backward") { onCatchUp(catchUp.slot) }
                    .accessibilityHint("Utólag kitöltöd \(Self.named(catchUp)) bejelentkezést")
            } else if let onWrite {
                TSButton("Írok egy sort", icon: "square.and.pencil") {
                    withAnimation(still ? nil : TSMotion.nav) { onWrite() }
                }
                .accessibilityHint("A mai bejegyzések mezőjére visz")
            }
            // the other catch-ups as the reference's chips, in one quiet row (the steps above are tappable too)
            if !otherCatchUps.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { catchUpLead; catchUpChips }
                    VStack(alignment: .leading, spacing: 6) { catchUpLead; HStack(spacing: 8) { catchUpChips } }
                    VStack(alignment: .leading, spacing: 6) { catchUpLead; catchUpChips }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if open == nil, let onNew {
                TSButton("Új bejelentkezés", kind: .secondary, icon: "plus", action: onNew)
                    .accessibilityHint("Új bejelentkezést indít; ha ez a pillanat már kész, felülírhatod")
            }
        }
    }
}

// MARK: - Atlas a napról (past days)

/// The host's day review on a past day, in Atlas's voice: the chips, what went well, the one thing for the next day.
/// Inline, as the host shows it (no sheet on this page).
struct TSNaploReview: View {
    let review: DayReview

    static func tint(_ tone: DayReview.Tone) -> Color {
        switch tone {
        case .good: TS.sageText
        case .watch: TS.blushText
        case .neutral: TS.ink2
        }
    }

    var body: some View {
        TSPanel("Atlas a napról") {
            VStack(alignment: .leading, spacing: 14) {
                if !review.chips.isEmpty {
                    NapErtekelesFlow(spacing: 8) {
                        ForEach(review.chips, id: \.self) { chip in
                            TSBadge(chip.label, tint: Self.tint(chip.tone))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(review.chips.map(\.label).joined(separator: ", "))
                }
                TSAtlasNote(review.good)
                if let next = review.next {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Másnapra").tsEyebrow(TS.ink2)
                        Text(next).font(TSType.voice).foregroundStyle(TS.ink)
                            .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - Bejegyzések

/// The day's journal: today the one-line field with *Mentés* / *Másik napra*, a past day *Hozzáírás*; then the
/// lines, newest first, on open ground with a waterline between them.
struct TSNaploJournal: View {
    let lines: [LedgerJournal]
    let calendar: Calendar
    @Binding var draft: String
    var typing: FocusState<Bool>.Binding
    let saving: Bool
    let problem: String?
    let isToday: Bool
    let onSave: () -> Void
    let onLonger: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var shown: [LedgerJournal] {
        lines.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
    }
    private var words: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var innerShape: RoundedRectangle { RoundedRectangle(cornerRadius: TS.rInner, style: .continuous) }

    var body: some View {
        TSPanel(isToday ? "Mai bejegyzések" : "Bejegyzések") {
            VStack(alignment: .leading, spacing: 12) {
                if isToday { writer }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.circle")
                        .font(TSType.small).foregroundStyle(TS.blushText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if shown.isEmpty {
                    empty
                } else {
                    if !isToday {
                        TSButton("Hozzáírás", kind: .secondary, icon: "square.and.pencil", wide: false, action: onLonger)
                            .accessibilityHint("Megnyitja a napló-írást, ahol a napot is választhatod")
                    }
                    ForEach(shown) { line in row(line) }
                }
            }
        }
    }

    /// The reference's quiet modal moment: a painted picture and one line.
    private var empty: some View {
        VStack(spacing: 10) {
            TSIllustration(.reeds, radius: 18).frame(width: 72, height: 72)
            Text(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.")
                .font(TSType.label).foregroundStyle(TS.ink2).multilineTextAlignment(.center)
            if !isToday {
                TSButton("Hozzáírás", kind: .ghost, icon: "square.and.pencil", wide: false, action: onLonger)
                    .accessibilityHint("Megnyitja a napló-írást, ahol a napot is választhatod")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    @ViewBuilder private var writer: some View {
        TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(TS.ink2), axis: .vertical)
            .lineLimit(3...8)
            .font(TSType.body)
            .foregroundStyle(TS.ink)
            .focused(typing)
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .tsGlass(in: innerShape, .inner)
            .accessibilityLabel("Napló sor")
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { buttons }
            VStack(alignment: .leading, spacing: 10) { buttons }
        }
    }

    @ViewBuilder private var buttons: some View {
        TSButton(saving ? "Mentés…" : "Mentés", kind: .secondary, icon: "checkmark",
                 wide: false, action: onSave)
            .disabled(words.isEmpty || saving)
            .accessibilityHint("Elmenti a sort a mai naplóba")
        TSButton("Másik napra", kind: .ghost, icon: "calendar", wide: false, action: onLonger)
            .accessibilityHint("Megnyitja a napló-írást, ahol a napot is választhatod")
    }

    @ViewBuilder private func row(_ line: LedgerJournal) -> some View {
        let time = Text(naploTime(line.capturedAt, calendar: calendar))
            .font(TSType.small.weight(.semibold)).monospacedDigit().foregroundStyle(TS.ink2)
        let text = Text(line.text ?? "").font(TSType.body).foregroundStyle(TS.ink)
            .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) { time; Spacer(minLength: 0); pending(line) }
                    text
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    time.frame(minWidth: 44, alignment: .leading)
                    text
                    Spacer(minLength: 0)
                    pending(line)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: innerShape, .inner)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func pending(_ line: LedgerJournal) -> some View {
        if line.pending {
            Image(systemName: "icloud.slash").font(TSType.small).foregroundStyle(TS.ink2)
                .accessibilityLabel("Még nincs elküldve")
        }
    }
}
