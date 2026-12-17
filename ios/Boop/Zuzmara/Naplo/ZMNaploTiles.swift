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
    /// False: the glyph and the unit say what the tile is — the name stays for VoiceOver (the tiles' own labels).
    let named: Bool
    init(_ glyph: ZMGlyph, _ title: String, named: Bool = true) { self.glyph = glyph; self.title = title; self.named = named }
    var body: some View {
        HStack(spacing: 6) {
            ZMGlyphView(glyph, size: 15, weight: 1.6).zmInk(.accent)
            if named { ZMLabel(title) }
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
                let cells = Array(repeating: GridItem(.flexible(), alignment: .top), count: type.isAccessibilitySize ? 2 : 4)
                LazyVGrid(columns: cells, spacing: 12) {
                    cell(.heart, snapshot.hr.map(String.init) ?? "—", "pulzus")
                    cell(.pulse, snapshot.hrv.map { String(Int($0.rounded())) } ?? "—", hrvLabel, lower: hrvLower)
                    cell(.steps, snapshot.steps ?? "—", "lépés")
                    cell(.sleep, sleep, "alvás")
                }
            }
        }
    }

    /// „HRV · lejjebb" under the owner's usual (as the kit's detail).
    private var hrvLower: Bool {
        if let hrv = snapshot.hrv, let usual = snapshot.hrvUsual, hrv < usual { return true }
        return false
    }
    private var hrvLabel: String { hrvLower ? "HRV · lejjebb" : "HRV" }

    private var sleep: String {
        guard let m = snapshot.sleepMinutes else { return "—" }
        return "\(m / 60)ó \(m % 60)p"
    }

    /// The glyph names the figure; the word stays for VoiceOver. The HRV under your usual carries a small down arrow.
    private func cell(_ g: ZMGlyph, _ value: String, _ label: String, lower: Bool = false) -> some View {
        VStack(spacing: 4) {
            ZMGlyphView(g, size: 15).foregroundStyle(ZM.glacier)
            HStack(spacing: 3) {
                Text(value).font(.body.weight(.medium)).monospacedDigit().foregroundStyle(ZM.ink).lineLimit(1).minimumScaleFactor(0.7)
                if lower { ZMTestArrow(up: false, size: 11).foregroundStyle(ZM.watch) }
            }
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
                if type.isAccessibilitySize {
                    ForEach(items) { tile($0, toggle: false) }   // no switching at the largest sizes: all of them, stacked
                } else {
                    tile(current, toggle: items.count > 1)
                }
            }
            .zmSilentTitle("A napod átlaga")
        } else if today {
            ZMEmptyTile(glyph: .wave, title: "Még nincs átlag", text: "")
                .zmSilentTitle("A napod átlaga")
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
                        ZMNumeral(a.day.map(naploOneDecimal) ?? "–", unit: "/ 10", size: 48)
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
                HStack(alignment: .center, spacing: 10) {
                    ZMNaploHead(info.glyph, info.title, named: false)
                    ZMNumeral(count.map(String.init) ?? "–", unit: nil, size: 30)
                        .opacity(count == nil ? 0.55 : 1)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(info.title): \(c) \(info.unit)")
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
    let hint: String
    /// Half-width (in a pair): the coin sits above the title, so the words never break mid-word.
    var stacked = false
    let action: () -> Void

    var body: some View {
        ZMTapTile(.milk, padding: 14, label: title, hint: hint, action: action) {
            if stacked {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        coin
                        Spacer(minLength: 0)
                    }
                    words
                }
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity, alignment: .topLeading)
            } else {
                HStack(spacing: 12) {
                    coin
                    words
                    Spacer(minLength: 0)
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
        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
            .fixedSize(horizontal: false, vertical: true)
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
                ZMNaploHead(.steps, "Lépés", named: false)
                ZMNumeral(steps.map(naploGrouped) ?? "–", unit: steps == nil ? nil : "/ \(naploGrouped(goal))", size: 30)
                    .opacity(steps == nil ? 0.55 : 1)
                if let steps {
                    ZMTicks(Double(steps) / Double(max(goal, 1)), count: 16)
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
                ZMNaploHead(.edzes, "Edzés", named: false)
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
                    // against your usual: the dot's colour and the arrow's direction say it (the words are for VoiceOver)
                    if s.tone != .neutral {
                        HStack(spacing: 6) {
                            Circle().fill(dot(s.tone)).frame(width: 7, height: 7)
                            ZMTestArrow(up: s.tone == .worse, size: 11).foregroundStyle(ZM.ink2)
                        }
                    }
                } else {
                    ZMNumeral("–", size: 30).opacity(0.55)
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
                    // the dial carries the number; the words only say why there is none
                    if score == nil {
                        Text(state ?? "–").font(.system(.title3, weight: .light)).foregroundStyle(ZM.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score.map { "Kaja-pontszám: \($0) a százból" } ?? "Kaja-pontszám: \(state ?? "nincs még")")
    }
}
