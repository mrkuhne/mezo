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

// MARK: - Glance: the day's four check-ins as graphic steps

/// The first panel: „Bejelentkezések" with a small gauge (done of four) on the right and the four moments as steps that
/// say their state by drawing alone (done = filled with a check, open = a sage ring that breathes, missed = hollow
/// dashed and dimmed). The steps are the controls: a done step opens its answers right under the panel (the host's
/// `VKCheckInDetail`), the open step starts the check-in, a catch-up-able missed step is the old *Pótlom*. Atlas's
/// line about a closed day sits behind one small bubble; *Új bejelentkezés* and *Írok egy sort* stay as icon buttons.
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
    @State private var atlasOpen = false
    @Environment(\.accessibilityReduceMotion) private var still

    static let adjectives: [String: String] = ["06:30": "reggeli", "10:00": "déli", "14:00": "délutáni", "20:00": "esti"]

    /// „a déli" / „az esti" — the moment with its article, for hints.
    static func named(_ m: DayFour.Moment) -> String {
        let adj = adjectives[m.slot] ?? m.title.lowercased()
        let vowel = adj.first.map { "aáeéiíoóöőuúüű".contains($0) } ?? false
        return (vowel ? "az " : "a ") + adj
    }

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }
    private var hasCatchUp: Bool { moments.contains { $0.state == .missed(catchUp: true) } }
    private var shownCheckIn: LedgerCheckIn? {
        guard let selected else { return nil }
        return checkIns.filter { $0.slot == selected }.max { $0.capturedAt < $1.capturedAt }
    }
    /// The quiet "write a line" shortcut is only offered when no step leads somewhere more useful (as before).
    private var showsWrite: Bool { open == nil && !hasCatchUp && onWrite != nil }
    private var showsNew: Bool { open == nil && onNew != nil }
    private var hasTools: Bool { atlasLine != nil || showsWrite || showsNew }

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSPanel {
                VStack(alignment: .leading, spacing: TS.stack) {
                    head
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(moments.enumerated()), id: \.element.slot) { i, m in
                            step(m, index: i)
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    if hasTools { tools }
                    if atlasOpen, let atlasLine {
                        TSAtlasNote(atlasLine, large: true)
                            .transition(still ? .opacity : .opacity.combined(with: .offset(y: -6)))
                    }
                }
            }
            if let c = shownCheckIn {
                detail(c).transition(still ? .opacity : .opacity.combined(with: .offset(y: -8)))
            }
        }
        .animation(still ? nil : TSMotion.component, value: selected)
        .animation(still ? nil : TSMotion.component, value: atlasOpen)
    }

    // MARK: head

    private var head: some View {
        HStack(alignment: .center, spacing: 8) {
            Label {
                Text("Check-in").tsPanelTitle()
            } icon: {
                Image(systemName: "checklist").font(.footnote.weight(.semibold)).foregroundStyle(TS.sageText)
            }
            .accessibilityHidden(true)
            Spacer(minLength: 8)
            TSGauge(value: Double(done), range: 0...4, size: 44, figure: "\(done)", unit: "/4")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Bejelentkezések: négyből \(done) kész")
                .accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: steps

    private func tappable(_ m: DayFour.Moment) -> Bool {
        switch m.state {
        case .done, .now, .missed(catchUp: true): true
        default: false
        }
    }

    private func tapped(_ m: DayFour.Moment) {
        switch m.state {
        case .done: selected = selected == m.slot ? nil : m.slot
        case .now: onNow(m.slot)
        case .missed(catchUp: true): onCatchUp(m.slot)
        default: break
        }
    }

    private func spoken(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            var s = "\(m.title), kész, \(naploTime(time, calendar: calendar))"
            if let energy { s += ", energia \(energy)" }
            return s + ", koppints a válaszokhoz"
        case .now: return "\(m.title), most nyitva, koppints a kitöltéshez"
        case .missed(catchUp: true): return "\(m.title), kimaradt, koppints a pótláshoz"
        case .missed: return "\(m.title), kimaradt"
        case .upcoming(let when): return when.isEmpty ? "\(m.title), később" : "\(m.title), később, \(when)"
        }
    }

    private func line(_ m: DayFour.Moment) -> Color {
        if case .done = m.state { return TS.sage.opacity(0.7) }
        return TS.ink3.opacity(0.22)
    }

    private func step(_ m: DayFour.Moment, index i: Int) -> some View {
        VStack(spacing: 6) {
            ZStack {
                HStack(spacing: 0) {
                    Rectangle().fill(i == 0 ? Color.clear : line(moments[i - 1])).frame(height: 2)
                    Rectangle().fill(i == moments.count - 1 ? Color.clear : line(m)).frame(height: 2)
                }
                Button { tapped(m) } label: {
                    dot(m, number: i + 1).frame(width: TS.touch, height: TS.touch).contentShape(Circle())
                }
                .buttonStyle(TSPressStyle())
                .disabled(!tappable(m))
            }
            Text(m.title).font(TSType.small.weight(m.state == .now ? .semibold : .regular))
                .foregroundStyle(m.state == .now ? TS.ink : TS.ink2)
                .lineLimit(1).minimumScaleFactor(0.8)
            // The energy line and the „most" / „pótold" mark share one reserved block, so every column's title sits on
            // the same baseline whichever of them a step carries.
            VStack(spacing: 4) {
                energy(m)
                stateMark(m)
            }
            .frame(minHeight: 26, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(m))
        .accessibilityAddTraits(tappable(m) ? .isButton : [])
        .accessibilityAction { if tappable(m) { tapped(m) } }
    }

    /// The open moment says „most" in a small sage pill, a missed one that can still be caught up says „pótold".
    @ViewBuilder private func stateMark(_ m: DayFour.Moment) -> some View {
        switch m.state {
        case .now:
            TSBadge("most", filled: true)
        case .missed(catchUp: true):
            Text("pótold").font(TSType.small.weight(.semibold)).foregroundStyle(TS.ochreText)
        default:
            EmptyView()
        }
    }

    /// The energy a done moment answered: a bolt and the number (the old „Energia: …" line).
    @ViewBuilder private func energy(_ m: DayFour.Moment) -> some View {
        if case .done(_, let e) = m.state, let e {
            HStack(spacing: 2) {
                Image(systemName: "bolt.fill").font(.system(size: 9)).foregroundStyle(TS.ochreText)
                Text("\(e)").font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
            }
        }
    }

    @ViewBuilder private func dot(_ m: DayFour.Moment, number: Int) -> some View {
        let size: CGFloat = 40
        switch m.state {
        case .done:
            Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(TS.onSage)
                .frame(width: size, height: size).background { Circle().fill(TS.sage) }
        case .now:
            Text("\(number)").font(.callout.weight(.semibold)).foregroundStyle(TS.sageText)
                .frame(width: size, height: size)
                .tsGlass(in: Circle(), .inner)
                .overlay { Circle().strokeBorder(TS.sage, lineWidth: 2) }
                .overlay { TSNaploBreath(size: size) }
                .shadow(color: TS.sage.opacity(0.35), radius: 8)
        case .upcoming:
            Text("\(number)").font(.callout).foregroundStyle(TS.ink3)
                .frame(width: size, height: size).tsGlass(in: Circle(), .inner)
        case .missed:
            Text("\(number)").font(.callout).foregroundStyle(TS.ink3)
                .frame(width: size, height: size)
                .overlay { Circle().strokeBorder(TS.ink3.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])) }
                .opacity(0.75)
        }
    }

    // MARK: tools: Atlas's line, a fresh check-in, a line in the journal

    private var tools: some View {
        HStack(spacing: 10) {
            if atlasLine != nil {
                TSIconButton("text.bubble", label: atlasOpen ? "Atlas mondata, elrejtés" : "Atlas mondata a napról",
                             onPlate: false) { atlasOpen.toggle() }
            }
            Spacer(minLength: 0)
            if showsWrite, let onWrite {
                TSIconButton("square.and.pencil", label: "Írok egy sort", onPlate: false) {
                    withAnimation(still ? nil : TSMotion.nav) { onWrite() }
                }
            }
            if showsNew, let onNew {
                TSIconButton("plus", label: "Új bejelentkezés", onPlate: false, action: onNew)
            }
        }
    }
}

/// The open step's breath: a faint sage ring that swells and fades; still under Reduce Motion.
private struct TSNaploBreath: View {
    let size: CGFloat
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        Circle().strokeBorder(TS.sage.opacity(0.5), lineWidth: 2)
            .frame(width: size, height: size)
            .scaleEffect(breathe ? 1.3 : 1).opacity(breathe ? 0 : 0.8)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                guard !still else { return }
                withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { breathe = true }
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
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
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
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "sunrise").font(.body).foregroundStyle(TS.ink2)
                            .frame(width: 22).accessibilityHidden(true)
                        Text(next).font(TSType.voice).foregroundStyle(TS.ink)
                            .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Másnapra: \(next)")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Atlas a napról")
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
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                if isToday { writer }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.circle")
                        .font(TSType.small).foregroundStyle(TS.blushText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if shown.isEmpty {
                    if !isToday { empty }
                } else {
                    if !isToday {
                        HStack {
                            Spacer(minLength: 0)
                            TSIconButton("square.and.pencil", label: "Hozzáírás", onPlate: false, action: onLonger)
                        }
                    }
                    ForEach(shown) { line in row(line) }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Bejegyzések")
    }

    /// The reference's quiet modal moment: a painted picture and one line.
    private var empty: some View {
        VStack(spacing: 10) {
            TSIllustration(.reeds, radius: 18).frame(width: 72, height: 72)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.")
            if !isToday {
                TSIconButton("square.and.pencil", label: "Hozzáírás", onPlate: false, action: onLonger)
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
            .padding(TS.pad)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .tsGlass(in: innerShape, .inner)
            .accessibilityLabel("Napló sor")
        HStack(spacing: 16) { buttons }
    }

    @ViewBuilder private var buttons: some View {
        // round 6: the three icons are one centred row (Spacer on both sides)
        Spacer(minLength: 0)
        // round 5c (owner: „egységesítsük három ikonra egy sorban"): one family of round glass icons
        TSIconButton(saving ? "hourglass" : "checkmark", label: saving ? "Mentés folyamatban" : "Mentés",
                     onPlate: false, action: onSave)
            .disabled(words.isEmpty || saving)
            .opacity(words.isEmpty ? 0.45 : 1)
            .accessibilityHint("Elmenti a sort a mai naplóba")
        TSIconButton("square.and.pencil", label: "Hosszabban írok", onPlate: false, action: onLonger)
            .accessibilityHint("Megnyitja a teljes napló-írást")
        TSIconButton("calendar", label: "Másik napra", onPlate: false, action: onLonger)
            .accessibilityHint("Megnyitja a napló-írást, ahol a napot is választhatod")
        Spacer(minLength: 0)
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
