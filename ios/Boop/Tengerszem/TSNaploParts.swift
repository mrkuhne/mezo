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

// MARK: - Glance: the day as a strip of moments

/// The one mist pane over the lake: how many of the day's four check-ins are done, Atlas's line about the day (or
/// what is open now), the four moments as pebbles on a line, and the one thing still open as the sage action. A done
/// pebble opens its answers right under the pane (the host's `VKCheckInDetail`, on the open ground, never in the
/// pane). Past days read only, with *Pótlom* inside the host's 7-day window.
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still

    static let adjectives: [String: String] = ["06:30": "reggeli", "10:00": "déli", "14:00": "délutáni", "20:00": "esti"]
    static let symbols: [String: String] = ["06:30": "sunrise", "10:00": "sun.max", "14:00": "sun.haze", "20:00": "moon"]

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
    private var shownCheckIn: LedgerCheckIn? {
        guard let selected else { return nil }
        return checkIns.filter { $0.slot == selected }.max { $0.capturedAt < $1.capturedAt }
    }
    private var hasAction: Bool { open != nil || catchUp != nil || onWrite != nil || onNew != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSMistPane(padding: 20) {
                VStack(alignment: .leading, spacing: 18) {
                    head
                    sentence
                    strip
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

    // MARK: head and sentence

    private var head: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                eyebrow
                Spacer(minLength: 8)
                count
            }
            VStack(alignment: .leading, spacing: 6) {
                eyebrow
                count
            }
        }
    }

    private var eyebrow: some View {
        Text("A nap négy bejelentkezése").tsEyebrow(TS.ink2)
            .accessibilityAddTraits(.isHeader)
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

    // MARK: the strip of moments

    private var strip: some View {
        let columns = typeSize.isAccessibilitySize ? 2 : 4
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: columns),
                         alignment: .center, spacing: 16) {
            ForEach(Array(moments.enumerated()), id: \.element.id) { i, m in tile(m, seed: i) }
        }
        .background(alignment: .top) {
            // the day's line the four pebbles sit on
            if !typeSize.isAccessibilitySize {
                Rectangle().fill(TS.hairline).frame(height: 1)
                    .padding(.top, 27).padding(.horizontal, 28)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder private func tile(_ m: DayFour.Moment, seed: Int) -> some View {
        let face = VStack(spacing: 6) {
            pebble(m, seed: seed)
            Text(m.title).font(TSType.labelStrong).foregroundStyle(TS.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
            caption(m)
        }
        .frame(maxWidth: .infinity, minHeight: TS.touch, alignment: .top)
        .contentShape(Rectangle())

        switch m.state {
        case .done:
            Button { selected = selected == m.slot ? nil : m.slot } label: { face }
                .buttonStyle(TSPressStyle())
                .accessibilityLabel(spoken(m))
                .accessibilityHint(selected == m.slot ? "Elrejti a válaszaidat" : "Megmutatja a válaszaidat")
                .accessibilityAddTraits(selected == m.slot ? .isSelected : [])
        case .now:
            Button { onNow(m.slot) } label: { face }
                .buttonStyle(TSPressStyle())
                .accessibilityLabel(spoken(m))
                .accessibilityHint("Elindítja \(Self.named(m)) bejelentkezést")
        case .missed(catchUp: true):
            Button { onCatchUp(m.slot) } label: { face }
                .buttonStyle(TSPressStyle())
                .accessibilityLabel(spoken(m))
                .accessibilityHint("Utólag kitöltöd \(Self.named(m)) bejelentkezést")
        default:
            face
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(m))
        }
    }

    private func pebble(_ m: DayFour.Moment, seed: Int) -> some View {
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        let isMissed: Bool = { if case .missed = m.state { true } else { false } }()
        let isNow = m.state == .now
        let fill: AnyShapeStyle = isDone ? AnyShapeStyle(TS.dusk.opacity(0.30))
            : isNow ? AnyShapeStyle(TS.sageSoft) : AnyShapeStyle(TS.shore.opacity(0.85))
        return ZStack {
            TSPebble(seed: seed).fill(fill)
            if isNow {
                TSPebble(seed: seed).stroke(TS.sage, lineWidth: 2)
                    .shadow(color: TS.sage.opacity(still ? 0 : 0.45), radius: 8)
            } else if isMissed {
                TSPebble(seed: seed).stroke(TS.ink3, style: StrokeStyle(lineWidth: 1.4, dash: [3, 4]))
            } else if isDone {
                TSPebble(seed: seed).stroke(TS.duskText.opacity(0.45), lineWidth: 1)
            } else {
                TSPebble(seed: seed).stroke(TS.hairline, lineWidth: 1)
            }
            if selected == m.slot {
                TSPebble(seed: seed).stroke(TS.ink, lineWidth: 1.4).padding(-5)
            }
            Image(systemName: Self.symbols[m.slot] ?? "circle")
                .font(.title3.weight(.light))
                .foregroundStyle(isDone ? TS.duskText : (isNow ? TS.sageText : TS.ink2))
                .opacity(isDone || isNow ? 1 : 0.75)
            if isDone {
                Image(systemName: "checkmark").font(TSType.eyebrow.weight(.bold)).foregroundStyle(TS.onSage)
                    .frame(width: 18, height: 18)
                    .background { Circle().fill(TS.sage) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .offset(x: 3, y: 3)
            }
        }
        .frame(width: 54, height: 54)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func caption(_ m: DayFour.Moment) -> some View {
        switch m.state {
        case .done(let time, let energy):
            VStack(spacing: 1) {
                Text(naploTime(time, calendar: calendar)).font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
                if let energy {
                    Text("energia \(energy)").font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
                }
            }
        case .now:
            Text("most").font(TSType.small.weight(.semibold)).foregroundStyle(TS.sageText)
        case .missed(let canCatch):
            VStack(spacing: 4) {
                Text("kimaradt").font(TSType.small).foregroundStyle(TS.ink2)
                if canCatch {
                    Text("Pótlom").font(TSType.small.weight(.semibold)).foregroundStyle(TS.sageText)
                        .padding(.horizontal, 10).frame(minHeight: 26)
                        .background { Capsule().strokeBorder(TS.sageText.opacity(0.55), lineWidth: 1) }
                }
            }
        case .upcoming(let when):
            Text(when).font(TSType.small).foregroundStyle(TS.ink2).multilineTextAlignment(.center)
        }
    }

    private func spoken(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
        case .missed(let canCatch): "\(m.title): kimaradt" + (canCatch ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): when.isEmpty ? "\(m.title): még nem nyílt meg" : "\(m.title): \(when)"
        }
    }

    // MARK: the one thing still open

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
        VStack(alignment: .leading, spacing: 14) {
            TSSectionHead("Atlas a napról")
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
                .padding(.leading, 30)   // under the note's text, past Atlas's mark
                .accessibilityElement(children: .combine)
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

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSSectionHead(isToday ? "Mai bejegyzések" : "Bejegyzések")
            if isToday { writer }
            if let problem {
                Label(problem, systemImage: "exclamationmark.circle")
                    .font(TSType.small).foregroundStyle(TS.blushText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if shown.isEmpty {
                if isToday {
                    Text("Ma még nincs napló-sor.").font(TSType.label).foregroundStyle(TS.ink2)
                } else {
                    TSEmpty("Erre a napra nincs napló-sor.", actionTitle: "Hozzáírás", action: onLonger)
                }
            } else {
                if !isToday {
                    TSButton("Hozzáírás", kind: .secondary, icon: "square.and.pencil", wide: false, action: onLonger)
                        .accessibilityHint("Megnyitja a napló-írást, ahol a napot is választhatod")
                }
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, line in
                        if i > 0 { TSWaterline() }
                        row(line)
                    }
                }
            }
        }
    }

    @ViewBuilder private var writer: some View {
        TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(TS.ink2), axis: .vertical)
            .lineLimit(2...6)
            .font(TSType.body)
            .foregroundStyle(TS.ink)
            .focused(typing)
            .padding(14)
            .background(TS.well, in: .rect(cornerRadius: TS.rInner, style: .continuous))
            .accessibilityLabel("Napló sor")
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { buttons }
            VStack(alignment: .leading, spacing: 10) { buttons }
        }
    }

    @ViewBuilder private var buttons: some View {
        TSButton(saving ? "Mentés…" : "Mentés", kind: words.isEmpty ? .secondary : .primary, icon: "checkmark",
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func pending(_ line: LedgerJournal) -> some View {
        if line.pending {
            Image(systemName: "icloud.slash").font(TSType.small).foregroundStyle(TS.ink2)
                .accessibilityLabel("Még nincs elküldve")
        }
    }
}
