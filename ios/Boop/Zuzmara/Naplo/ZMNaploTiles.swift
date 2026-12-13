import SwiftUI
import BoopCore
import BoopDesign

// The Napló tiles of Atlas · Zúzmara (mezo-r36n9.439). Each keeps every control, line and rule of the block it
// replaces in `NaploPage` (`NaploFourScene`, `NaploAverageCarousel`, `AHetedNaploRow`, `NaploRow`, `NaploJournalCard`,
// `NapErtekelesCard`, `VKCheckInDetail`); only the look is the frost board's.

/// „reggeli · déli · délutáni · esti": the moment as an adjective (the old scene appended an „i" to the title, which
/// read „délbeni" and „estei").
func zmNaploAdjective(_ title: String) -> String {
    switch title {
    case "Reggel": "reggeli"
    case "Délben": "déli"
    case "Délután": "délutáni"
    case "Este": "esti"
    default: title.lowercased() + "i"
    }
}

/// A tile's small head: the glyph in glacier and the micro label.
struct ZMNaploHead: View {
    let glyph: ZMGlyph
    let title: String
    init(_ glyph: ZMGlyph, _ title: String) { self.glyph = glyph; self.title = title }
    var body: some View {
        HStack(spacing: 6) {
            ZMGlyphView(glyph, size: 15, weight: 1.6).zmInk(.accent)
            ZMLabel(title)
        }
    }
}

// MARK: - the focus tile: the day's four check-ins as four coins

struct ZMNaploFocus: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    @Binding var selected: String?
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    /// Today with no open moment: a fresh check-in (nil on other days).
    var onNew: (() -> Void)? = nil
    /// Round 2: each done moment's own weather (slot → kind), a small mark on its coin; empty = none.
    var weather: [String: ZMWeatherKind] = [:]
    @Environment(\.dynamicTypeSize) private var type

    private static func isDone(_ m: DayFour.Moment) -> Bool { if case .done = m.state { true } else { false } }
    private var done: Int { moments.filter(Self.isDone).count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    var body: some View {
        ZMTile(.slate, padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                // the spaced eyebrow is one line: at the largest sizes the long one would be cut
                ZMLabel(type.isAccessibilitySize ? "Bejelentkezések" : "A nap négy bejelentkezése")
                    .accessibilityLabel("A nap négy bejelentkezése").accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 6) {
                    ZMNumeral("\(done)", unit: "/ 4 kész", size: 56)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(done) a négyből kész")
                    if let open {
                        Text("A \(zmNaploAdjective(open.title)) bejelentkezés most nyitva")
                            .font(.system(.title3, design: .serif).weight(.medium)).zmInk(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                let columns = Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top),
                                    count: type.isAccessibilitySize ? 2 : 4)
                LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                    ForEach(moments) { coin($0) }
                }
                if done > 0, selected == nil {
                    Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(.footnote).zmInk(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                action
            }
        }
    }

    @ViewBuilder private var action: some View {
        if let open {
            // the lantern: the action as a glowing, slowly breathing round button on the slate (its label is the action's text)
            VStack(spacing: 0) {
                ZMLantern("Most kitöltöm · \(open.title)") { onNow(open.slot) }
                    .accessibilityHint("Elindítja a \(zmNaploAdjective(open.title)) bejelentkezést")
                Text("Most kitöltöm · \(open.title)").font(.subheadline.weight(.semibold)).zmInk(.primary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
        } else if let onNew {
            ZMButton("Új bejelentkezés", glyph: .plus, kind: .quiet, action: onNew)
                .accessibilityHint("Új bejelentkezést indít; a mostani pillanat korábbi válaszait felülírhatod")
        }
    }

    @ViewBuilder private func coin(_ m: DayFour.Moment) -> some View {
        VStack(spacing: 4) {
            if Self.isDone(m) {
                Button { selected = selected == m.slot ? nil : m.slot } label: { face(m) }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(a11y(m))
                    .accessibilityHint(selected == m.slot ? "Elrejti a válaszaidat" : "Megmutatja a válaszaidat")
                    .accessibilityAddTraits(selected == m.slot ? [.isButton, .isSelected] : .isButton)
            } else {
                face(m)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(a11y(m))
            }
            if case .missed(true) = m.state { pill(m) }
        }
    }

    private func face(_ m: DayFour.Moment) -> some View {
        VStack(spacing: 6) {
            ZStack {
                ZMCoin(value(m), progress: Self.isDone(m) ? 1 : nil, style: style(m), size: 58)
                switch m.state {
                case .missed:
                    Circle().strokeBorder(ZM.onSlate2, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                        .frame(width: 58, height: 58)
                case .upcoming:
                    ZMGlyphView(.clock, size: 20, weight: 1.4).zmInk(.secondary)
                case .now:
                    Circle().strokeBorder(ZM.onSlate.opacity(0.85), lineWidth: 1.6).frame(width: 66, height: 66)
                case .done:
                    if let kind = weather[m.slot] {
                        ZMWeatherGlyph(kind, size: 14, weight: 1.4).foregroundStyle(ZM.slateA)
                            .frame(width: 24, height: 24).background(Circle().fill(ZM.onSlate))
                            .offset(x: 22, y: -22)
                    }
                }
                if selected == m.slot, Self.isDone(m) {
                    Circle().strokeBorder(ZM.onSlate, lineWidth: 1.6).frame(width: 68, height: 68)
                }
            }
            .frame(width: 70, height: 70)
            Text(m.title).font(.subheadline.weight(.semibold)).zmInk(.primary).lineLimit(1).minimumScaleFactor(0.8)
            Text(caption(m)).font(.caption).zmInk(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .opacity(dimmed(m) ? 0.62 : 1)
    }

    private func pill(_ m: DayFour.Moment) -> some View {
        Button { onCatchUp(m.slot) } label: {
            Text("Pótlom").font(.caption.weight(.bold)).foregroundStyle(ZM.slateA)
                .padding(.horizontal, 12).frame(minHeight: 30)
                .background(Capsule().fill(ZM.onSlate))
                .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityLabel("\(m.title) pótlása")
        .accessibilityHint("Elindítja a kimaradt \(zmNaploAdjective(m.title)) bejelentkezést")
    }

    private func value(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, _): naploTime(time, calendar: calendar)
        case .now: "most"
        case .missed: "–"
        case .upcoming: ""
        }
    }

    private func caption(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(_, let energy): energy.map { "energia \($0)" } ?? "kész"
        case .now: "nyitva"
        case .missed: "kimaradt"
        case .upcoming(let when): when.isEmpty ? "később" : when
        }
    }

    private func style(_ m: DayFour.Moment) -> ZMCoin.Style {
        switch m.state {
        case .done: .filled
        case .now: .accent
        default: .outline
        }
    }

    private func dimmed(_ m: DayFour.Moment) -> Bool { if case .upcoming = m.state { true } else { false } }

    private func a11y(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
                + (weather[m.slot].map { ", \($0.word.lowercased())" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when.isEmpty ? "később" : when)"
        }
    }
}

// MARK: - one check-in's answers

/// The answers of a done check-in (as `VKCheckInDetail`): the answers in three columns, the optional sentence, then
/// what the watch said at that moment.
struct ZMNaploCheckInDetail: View {
    let heading: String
    let pending: Bool
    let answers: [CheckInDetailAnswer]
    let note: String?
    let snapshot: CheckInSnapshotFigures
    let onClose: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    ZMLabel(heading, ink: .secondary)
                    if pending { ZMChip("még a telefonon", dot: ZM.watch).accessibilityLabel("Még a telefonon, nincs elküldve") }
                    Spacer(minLength: 4)
                    Button(action: onClose) {
                        ZMGlyphView(.close, size: 13, weight: 1.8).foregroundStyle(ZM.ink3)
                            .frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Elrejtem a válaszokat")
                }
                .padding(.vertical, -10)
                let columns = Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: type.isAccessibilitySize ? 2 : 3)
                LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                    ForEach(answers.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(answers[i].value ?? "—").font(.system(.title2, weight: .light)).monospacedDigit()
                                .foregroundStyle(ZM.ink)
                            Text(answers[i].label).font(.footnote).foregroundStyle(ZM.ink2).lineLimit(2).minimumScaleFactor(0.8)
                            if let detail = answers[i].detail {
                                Text(detail).font(.footnote).foregroundStyle(ZM.ink3).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let note, !note.isEmpty {
                    Text("„\(note)”").font(.body).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
                }
                Rectangle().fill(ZM.hairline).frame(height: 1)
                ZMLabel("Az órád ekkor")
                let cells = Array(repeating: GridItem(.flexible(), alignment: .top), count: type.isAccessibilitySize ? 2 : 4)
                LazyVGrid(columns: cells, spacing: 12) {
                    cell(.heart, snapshot.hr.map(String.init) ?? "—", "pulzus")
                    cell(.pulse, snapshot.hrv.map { String(Int($0.rounded())) } ?? "—", hrvLabel)
                    cell(.steps, snapshot.steps ?? "—", "lépés")
                    cell(.sleep, sleep, "alvás")
                }
            }
        }
    }

    /// „HRV · lejjebb" under the owner's usual (as the kit's detail).
    private var hrvLabel: String {
        if let hrv = snapshot.hrv, let usual = snapshot.hrvUsual, hrv < usual { return "HRV · lejjebb" }
        return "HRV"
    }

    private var sleep: String {
        guard let m = snapshot.sleepMinutes else { return "—" }
        return "\(m / 60)ó \(m % 60)p"
    }

    private func cell(_ g: ZMGlyph, _ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            ZMGlyphView(g, size: 15).foregroundStyle(ZM.glacier)
            Text(value).font(.body.weight(.medium)).monospacedDigit().foregroundStyle(ZM.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(ZM.ink2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value == "—" ? "nincs adat" : value)")
    }
}

// MARK: - A napod átlaga: one tile, the answer switched by a pill toggle

struct ZMNaploAverages: View {
    let items: [NaploDayAverage]
    @Binding var chosen: String?
    let today: Bool
    @Environment(\.dynamicTypeSize) private var type

    private static let moments = ["Reggel", "Délben", "Délután", "Este"]

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: ZM.gap) {
                ZMSectionHead("A napod átlaga")
                if type.isAccessibilitySize {
                    ForEach(items) { tile($0, toggle: false) }   // no switching at the largest sizes: all of them, stacked
                } else {
                    tile(current, toggle: items.count > 1)
                }
            }
        } else if today {
            VStack(alignment: .leading, spacing: ZM.gap) {
                ZMSectionHead("A napod átlaga")
                ZMEmptyTile(glyph: .wave, title: "Még nincs átlag",
                            text: "Az első bejelentkezés után itt látod, hogyan alakul a napod.")
            }
        }
    }

    private var current: NaploDayAverage { items.first { $0.id == chosen } ?? items[0] }

    private var index: Binding<Int> {
        Binding(get: { items.firstIndex { $0.id == chosen } ?? 0 },
                set: { i in if items.indices.contains(i) { chosen = items[i].id } })
    }

    private func tile(_ a: NaploDayAverage, toggle: Bool) -> some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                if toggle {
                    ViewThatFits(in: .horizontal) {
                        ZMPillToggle(items.map(\.title), selection: index)
                        ScrollView(.horizontal) { ZMPillToggle(items.map(\.title), selection: index) }.scrollIndicators(.hidden)
                    }
                } else {
                    ZMLabel(a.title)
                }
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        ZMNumeral(a.day.map(naploOneDecimal) ?? "–", unit: "/ 10 · napi átlag", size: 48)
                        if let v = a.versusWeek {
                            HStack(spacing: 7) {
                                Circle().fill(v.good ? ZM.good : ZM.watch).frame(width: 7, height: 7)
                                Text(v.text).font(.subheadline.weight(.medium)).foregroundStyle(ZM.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(Array(Self.moments.enumerated()), id: \.offset) { i, title in
                            let v = a.moments.indices.contains(i) ? a.moments[i] : nil
                            ZMCoin(v.map(String.init) ?? "–", label: title, progress: v.map { Double($0) / 10 }, size: 50)
                                .frame(maxWidth: .infinity)
                                .opacity(v == nil ? 0.55 : 1)
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(a11y(a))
            }
        }
    }

    private func a11y(_ a: NaploDayAverage) -> String {
        var parts = ["\(a.title): napi átlag \(a.day.map(naploOneDecimal) ?? "nincs")"]
        if let v = a.versusWeek { parts.append(v.text) }
        for (i, m) in Self.moments.enumerated() {
            let v = a.moments.indices.contains(i) ? a.moments[i] : nil
            parts.append("\(m) \(v.map(String.init) ?? "nincs")")
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - A heted

struct ZMNaploHeted: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        let sub = store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")
        let progress = steps > 0 ? (store.isDone ? ", kész" : ", \(done) a \(steps) lépésből") : ""
        ZMTapTile(.milk, padding: 14, label: "A heted, \(store.range). \(sub)\(progress)", hint: "Megnyitja a heted",
                  action: onOpen) {
            HStack(spacing: 14) {
                if steps > 0 {
                    ZMCoin(store.isDone ? "kész" : "\(done)/\(steps)",
                           progress: Double(store.isDone ? steps : done) / Double(steps), size: 52)
                } else {
                    ZStack {
                        Circle().fill(ZM.glacierSoft)
                        ZMGlyphView(.book, size: 20).foregroundStyle(ZM.glacier)
                    }
                    .frame(width: 52, height: 52)
                }
                VStack(alignment: .leading, spacing: 3) {
                    ZMLabel("A heted · \(store.range)")
                    Text(sub).font(.headline).foregroundStyle(ZM.ink).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                ZMGlyphView(.chevron, size: 14).foregroundStyle(ZM.ink3)
            }
        }
        .vkZoomSource(ShellPage.aHeted)
    }
}

// MARK: - Atlas a napról (past days)

struct ZMNaploReview: View {
    let review: DayReview

    var body: some View {
        ZMTile(.milk, padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                ZMLabel("Atlas a napról", ink: .accent).accessibilityAddTraits(.isHeader)
                if !review.chips.isEmpty {
                    NapErtekelesFlow(spacing: 8) {
                        ForEach(review.chips, id: \.self) { chip in ZMChip(chip.label, dot: tone(chip.tone)) }
                    }
                    .accessibilityElement(children: .combine)
                }
                ZMVoice(review.good)
                if let next = review.next {
                    VStack(alignment: .leading, spacing: 4) {
                        ZMLabel("Másnapra")
                        Text(next).font(.body).foregroundStyle(ZM.ink).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func tone(_ t: DayReview.Tone) -> Color {
        switch t { case .good: ZM.good; case .watch: ZM.watch; case .neutral: ZM.ink3 }
    }
}

// MARK: - manual marks

struct ZMNaploWater: View {
    let ml: Int?
    let target: Int?
    let unavailable: Bool
    /// „+2 dl" (nil while the day has not been read).
    let onAdd: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                              : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        ZMTile(.milk, padding: 16) {
            layout {
                VStack(alignment: .leading, spacing: 8) {
                    ZMNaploHead(.water, "Víz")
                    if let ml {
                        ZMNumeral(naploWater(ml), unit: (target ?? 0) > 0 ? "/ \(naploWater(target ?? 0))" : nil, size: 34)
                        if let target, target > 0 { ZMMeter(Double(ml) / Double(target)) }
                    } else {
                        ZMNumeral("–", size: 34).opacity(0.55)
                        if unavailable { Text("most nem elérhető").font(.footnote).foregroundStyle(ZM.ink2) }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(a11y)
                if !type.isAccessibilitySize { Spacer(minLength: 8) }
                if let onAdd {
                    ZMButton("+2 dl", kind: .primary, action: onAdd)
                        .accessibilityLabel("Két deci víz hozzáadása")
                }
            }
        }
        .sensoryFeedback(.success, trigger: ml) { old, new in (old ?? 0) > 0 && (new ?? 0) > (old ?? 0) }
    }

    private var a11y: String {
        guard let ml else { return "Víz: nincs adat" }
        return "Víz: \(naploWater(ml))" + ((target ?? 0) > 0 ? ", a cél \(naploWater(target ?? 0))" : "")
    }
}

struct ZMNaploMark: View {
    let kind: DayMarkKind
    let count: Int?
    /// Today and seven days back; older days only show.
    let canWrite: Bool
    let onStep: (Int) -> Void

    private var info: (glyph: ZMGlyph, title: String, unit: String, one: String) {
        switch kind {
        case .caffeine: (.coffee, "Koffein", "csésze", "Egy csésze")
        case .alcohol: (.glass, "Alkohol", "ital", "Egy ital")
        }
    }

    var body: some View {
        let c = count ?? 0
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 8) {
                    ZMNaploHead(info.glyph, info.title)
                    ZMNumeral(count.map(String.init) ?? "–", unit: info.unit, size: 34)
                        .opacity(count == nil ? 0.55 : 1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(info.title): \(c) \(info.unit)")
                Spacer(minLength: 0)
                if canWrite {
                    HStack(spacing: 0) {
                        step(minus: true, enabled: c > 0, label: "\(info.one) levonása") { onStep(-1) }
                        Rectangle().fill(ZM.hairline).frame(width: 1, height: 22)
                        step(minus: false, enabled: true, label: "\(info.one) hozzáadása") { onStep(1) }
                    }
                    .background(Capsule().fill(ZM.sunk))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: count)
    }

    private func step(minus: Bool, enabled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if minus { Capsule().frame(width: 13, height: 1.8) } else { ZMGlyphView(.plus, size: 17, weight: 1.8) }
            }
            .foregroundStyle(enabled ? ZM.ink : ZM.ink3.opacity(0.5))
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(ZMPressStyle())
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

/// A tile that opens one of the shell's quick sheets (Kiegészítők, Sport).
struct ZMNaploDoor: View {
    let glyph: ZMGlyph
    let title: String
    let sub: String?
    let hint: String
    /// Half-width (in a pair): the coin sits above the title, so the words never break mid-word.
    var stacked = false
    let action: () -> Void

    var body: some View {
        ZMTapTile(.milk, padding: 14, label: [title, sub].compactMap { $0 }.joined(separator: ", "), hint: hint, action: action) {
            if stacked {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        coin
                        Spacer(minLength: 0)
                        ZMGlyphView(.chevron, size: 13).foregroundStyle(ZM.ink3)
                    }
                    words
                }
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity, alignment: .topLeading)
            } else {
                HStack(spacing: 12) {
                    coin
                    words
                    Spacer(minLength: 0)
                    ZMGlyphView(.chevron, size: 13).foregroundStyle(ZM.ink3)
                }
                .frame(minHeight: 44)
            }
        }
    }

    private var coin: some View {
        ZStack {
            Circle().fill(ZM.glacierSoft)
            ZMGlyphView(glyph, size: 18).foregroundStyle(ZM.glacier)
        }
        .frame(width: 40, height: 40)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let sub { Text(sub).font(.footnote).foregroundStyle(ZM.ink2) }
        }
    }
}

// MARK: - the journal: the page's window tile, then the field and the day's lines

struct ZMNaploJournal: View {
    let lines: [LedgerJournal]
    let calendar: Calendar
    let day: String
    @Binding var draft: String
    var typing: FocusState<Bool>.Binding
    let saving: Bool
    let problem: String?
    let isToday: Bool
    let onSave: () -> Void
    /// „Másik napra" / „Hozzáírás": the shell's journal sheet.
    let onLonger: () -> Void
    @ScaledMetric(relativeTo: .title3) private var windowHeight: CGFloat = 172

    private var shown: [LedgerJournal] {
        lines.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
    }
    private var words: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: ZM.gap) {
            window
            ZMTile(.milk, padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    if isToday {
                        // the window above already asks „Mi történt ma?" — the field only invites the line
                        TextField("", text: $draft, prompt: Text("Írd ide, egy sor is elég…").foregroundStyle(ZM.ink3), axis: .vertical)
                            .lineLimit(2...6)
                            .font(.body).foregroundStyle(ZM.ink)
                            .focused(typing)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ZM.sunk))
                            .accessibilityLabel("Napló sor: mi történt ma?")
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 10) { actions }
                            VStack(alignment: .leading, spacing: 10) { actions }
                        }
                    } else {
                        ZMButton("Hozzáírás", glyph: .naplo, kind: .quiet, action: onLonger)
                            .accessibilityHint("Megnyitja a napló írását; ott választod a napot is")
                    }
                    if let problem { Text(problem).font(.footnote).foregroundStyle(ZM.watch) }
                    // the empty day is said once, in the window above
                    if !shown.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { i, line in
                                if i > 0 { Rectangle().fill(ZM.hairline).frame(height: 1) }
                                row(line)
                            }
                        }
                    }
                }
            }
        }
    }

    /// The page's one window: the Napló's winter evening, Atlas's question and the day's count of lines.
    private var window: some View {
        let pending = shown.filter(\.pending).count
        var meta: [String] = []
        if let last = shown.first {
            meta.append("\(shown.count) sor · utolsó \(naploTime(last.capturedAt, calendar: calendar))")
        } else {
            meta.append(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.")
        }
        if pending > 0 { meta.append("\(pending) még a telefonon") }
        let voice = isToday ? "Mi történt ma?" : "Mi történt aznap?"
        return ZMWindow(.naplo, height: min(windowHeight, 320)) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    ZMGlyphView(.atlas, size: 14, weight: 1.4)
                    Text("Atlas · \(ZMDay.short(day))").font(.caption.weight(.semibold)).opacity(0.85)
                }
                Text(voice).font(.zmVoiceLarge).fixedSize(horizontal: false, vertical: true)
                Text(meta.joined(separator: " · ")).font(.footnote.weight(.medium)).opacity(0.85)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.25), radius: 6, y: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(voice) \(meta.joined(separator: ", "))")
    }

    @ViewBuilder private var actions: some View {
        ZMButton(saving ? "Mentés…" : "Mentés", glyph: .check, kind: words.isEmpty ? .quiet : .primary, action: onSave)
            .disabled(words.isEmpty || saving)
            .opacity(words.isEmpty ? 0.6 : 1)
        ZMButton("Másik napra", glyph: .calendar, kind: .quiet, action: onLonger)
            .accessibilityHint("Megnyitja a napló írását; ott választod a napot is")
    }

    private func row(_ line: LedgerJournal) -> some View {
        let time = naploTime(line.capturedAt, calendar: calendar)
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(time).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink3)
            Text(line.text ?? "").font(.body).foregroundStyle(ZM.ink).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if line.pending { ZMGlyphView(.wave, size: 14).foregroundStyle(ZM.ink3) }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(time), \(line.text ?? "")" + (line.pending ? ", még nincs elküldve" : ""))
    }
}

// MARK: - automatic numbers

struct ZMNaploSteps: View {
    let steps: Int?
    let goal: Int
    let loading: Bool

    var body: some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                ZMNaploHead(.steps, "Lépés")
                ZMNumeral(steps.map(naploGrouped) ?? "–", unit: steps == nil ? nil : "/ \(naploGrouped(goal))", size: 30)
                    .opacity(steps == nil ? 0.55 : 1)
                if let steps {
                    ZMTicks(Double(steps) / Double(max(goal, 1)), count: 16)
                } else if !loading {
                    Text("nincs adat").font(.footnote).foregroundStyle(ZM.ink2)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(steps.map { "Lépés: \($0), a cél \(goal)" } ?? "Lépés: nincs adat")
    }
}

struct ZMNaploWorkout: View {
    let minutes: Int?
    let planned: Bool
    let onOpen: () -> Void

    var body: some View {
        ZMTapTile(.milk, padding: 14, label: "Edzés: " + (minutes.map { "\($0) perc" } ?? "nincs kész edzés"),
                  hint: "Megnyitja az Edzés oldalt", action: onOpen) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    ZMNaploHead(.edzes, "Edzés")
                    Spacer(minLength: 4)
                    ZMGlyphView(.chevron, size: 13).foregroundStyle(ZM.ink3)
                }
                if let minutes {
                    ZMNumeral("\(minutes)", unit: "perc", size: 30)
                } else {
                    Text(planned ? "tervezett" : "0 perc").font(.system(.title3, weight: .light)).foregroundStyle(ZM.ink3)
                }
            }
        }
    }
}

struct ZMNaploFigure: View {
    let glyph: ZMGlyph
    let title: String
    let value: String
    let unit: String?
    let dim: Bool
    let a11y: String

    var body: some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                ZMNaploHead(glyph, title)
                ZMNumeral(value, unit: unit, size: 30).opacity(dim ? 0.55 : 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
    }
}

struct ZMNaploStress: View {
    let stress: NaploNumbers.Stress?

    private var word: String? {
        stress.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
    }

    var body: some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                ZMNaploHead(.pulse, "Stressz")
                if let s = stress {
                    ZMNumeral("\(s.value)", unit: "/ 10", size: 30)
                    if let word {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Circle().fill(dot(s.tone)).frame(width: 7, height: 7).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                            Text(word).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } else {
                    Text("nincs bejelentkezés").font(.subheadline).foregroundStyle(ZM.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stressz: " + (stress.map { "\($0.value) a tízből" + (word.map { ", \($0)" } ?? "") } ?? "nincs bejelentkezés"))
    }

    private func dot(_ t: NaploNumbers.Tone) -> Color {
        switch t { case .worse: ZM.watch; case .better: ZM.good; case .neutral: ZM.frost }
    }
}

struct ZMNaploKaja: View {
    let score: Int?
    /// „még zárva" / „nincs pontszám" when there is no score; nil while the day is still being read.
    let state: String?

    var body: some View {
        ZMTile(.milk, padding: 16) {
            HStack(spacing: 16) {
                ZMDial(value: score.map(Double.init), max: 100, text: score.map(String.init) ?? "–", size: 84)
                VStack(alignment: .leading, spacing: 4) {
                    ZMNaploHead(.etel, "Kaja-pontszám")
                    // the dial carries the number; the words only say what it counts
                    Text(score != nil ? "pont a 100-ból" : state ?? "–")
                        .font(score != nil ? .subheadline : .system(.title3, weight: .light))
                        .foregroundStyle(score == nil ? ZM.ink3 : ZM.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score.map { "Kaja-pontszám: \($0) a százból" } ?? "Kaja-pontszám: \(state ?? "nincs még")")
    }
}
