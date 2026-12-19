import SwiftUI
import BoopCore
import BoopDesign

// The Súly page's blocks in Porcelán (row 24, `mezo-r36n9.421.16`). Owner, 2026-12-19: one calm page, no inner tabs
// („nagyon sok a bloat info … ezeket inkább szépen el kéne szórni az oldalon"): the trend, the goal's road, and three
// doors — the week page, the 12 weeks, the body. The same store and builders as the old room; values and direction
// are drawn, the words that left the screen are spoken.

// MARK: - Shared pieces

/// The tab's state when there is no snapshot: bones while loading, a one-line failure with a retry.
struct PSulyBlockState: View {
    let store: SulyStore?

    var body: some View {
        if let store, let problem = store.problem {
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(problem == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.")
                        .font(PText.quiet).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await store.load(force: true) } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            PCWell(padding: 18, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 10) {
                    PCBone(width: 160, height: 28); PCBone(height: 120, radius: 14)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Betöltés")
        }
    }
}

/// A quiet line where there is nothing to draw: never an invented number.
struct PSulyQuiet: View {
    let text: String
    var body: some View {
        PCWell(padding: 16, radius: PC.tileRadius) {
            Text(text).font(PText.quiet).foregroundStyle(PC.ink2).frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// „Nincs net — a 5 órás adatot látod." under a cached snapshot.
struct PSulyAgeLine: View {
    let store: SulyStore
    var body: some View {
        if let age = store.ageText {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                PCSymbol("wifi.slash").accessibilityHidden(true)
                Text("Nincs net — a \(age) elmentett adatot látod.").fixedSize(horizontal: false, vertical: true)
            }
            .font(PText.small).foregroundStyle(PC.worseText)
        }
    }
}

/// A weigh-in on a shelf: the weekday and date, the source or his note, the kilograms.
struct PSulyLogRow: View {
    let log: SulyLog
    let hue: PCHue
    let calendar: Calendar

    var body: some View {
        let title = "\(sulyLogTitle(log, calendar: calendar)) · \(sulyShortDate(log.date))"
        PCShelfRow(symbol: log.note == nil ? "scalemass.fill" : "pencil", hue: hue, title: title, line: log.note ?? "mérés") {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(sulyKg(log.kg)).font(PCFont.number(19, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                Text("kg").font(PText.small).foregroundStyle(PC.ink3)
            }
            .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(log.note ?? "mérés"): \(sulyKg(log.kg)) kilogramm")
    }
}

/// Ask Atlas about this tab's subject (the old room's „Kérdezd meg Boopot …" row).
struct PSulyAsk: View {
    let title: String
    let ask: () -> Void
    var body: some View {
        PCSecondaryButton(title, symbol: "bubble.left.and.text.bubble.right.fill", action: ask)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}


// MARK: - One type family

/// The Súly and Alvás pages speak in one type family, the numbers' own (owner 2026-12-19: „miért vannak eltérő betűk
/// mindenhol?"): titles, rows, quiet words and small marks all in it, each scaling with Dynamic Type.
enum PText {
    static let title = PCFont.number(19, .semibold, relativeTo: .headline)
    static let row = PCFont.number(18, .medium, relativeTo: .body)
    static let strong = PCFont.number(17, .semibold, relativeTo: .subheadline)
    static let quiet = PCFont.number(16, .regular, relativeTo: .subheadline)
    static let small = PCFont.number(14, .regular, relativeTo: .footnote)
    static let label = PCFont.number(13, .semibold, relativeTo: .caption)
}

// MARK: - One fact, one row

/// One fact as one self-explaining line: its icon and the words with the number inside them. No caption under it and
/// no aside beside it (owner 2026-12-19: „nem kell subtitle", „a terv tök béna ott mellette").
struct PFactRow<Value: View>: View {
    let symbol: String
    let hue: PCHue
    @ViewBuilder let value: Value

    var body: some View {
        HStack(spacing: 12) {
            PCGlyphSeat(symbol, hue: hue, size: 34)
            value.font(PText.row).foregroundStyle(PC.ink)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .frame(minHeight: 56)
    }
}

// MARK: - The doors

/// The three doors under the goal: the week (with its seven days as dots), the 12 weeks (a small line of the trend)
/// and the body (the fat % if the scale sent one). Raised because they open.
struct PSulyDoors: View {
    let s: SulySnapshot
    let hue: PCHue
    let openWeek: () -> Void
    let openCurve: () -> Void
    let openBody: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    private let calendar = sulyCalendar()

    var body: some View {
        VStack(spacing: PC.gap) {
            weekDoor
            if typeSize.isAccessibilitySize {
                curveDoor; bodyDoor
            } else {
                // the two tiles share one height
                HStack(alignment: .top, spacing: PC.gap) { curveDoor; bodyDoor }.fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var weekDoor: some View {
        let today = sulyTodayString(calendar)
        let week = sulyThisWeek(s.logs, today: today, calendar: calendar)
        let todays = sulyToday(s.logs, today: today)
        let line = todays.map { "Ma \(sulyKg($0.kg)) kg" } ?? (week.isEmpty ? "A héten még nem mértél" : "Ma még nem mértél")
        let start = PSulyWeekBuild.weekStarts(today: today, calendar: calendar, count: 1).first ?? today
        let weighed = (0..<7).map { k -> (Bool, Bool, Bool) in
            let d = PSulyWeekBuild.add(k, to: start, calendar: calendar)
            return (s.logs.contains { $0.date == d }, d == today, d > today)
        }
        return Button(action: openWeek) {
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("A hét").font(PText.title).foregroundStyle(PC.ink)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { k in
                            let (on, isToday, future) = weighed[k]
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle().fill(on ? hue.strong : PC.shade(future ? 0.04 : 0.09)).frame(width: 18, height: 18)
                                    if isToday { Circle().stroke(hue.strong, lineWidth: 2).frame(width: 26, height: 26) }
                                }
                                .frame(height: 26)
                                Text(PSulyWeekBuild.shortDays[k]).font(isToday ? PText.label : PText.small)
                                    .foregroundStyle(isToday ? PC.ink : PC.ink3).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A hét: \(line), \(week.count) mérés a héten. Megnyitja a heti súlyt és kalóriát.")
        .accessibilityAddTraits(.isButton)
    }

    private var curveDoor: some View {
        let pts = PSulyCurveBuild.trend(s.trend, today: sulyTodayString(calendar), calendar: calendar)
        let first = pts.first?.kg, last = pts.last?.kg
        return Button(action: openCurve) {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("12 hét").font(PText.title).foregroundStyle(PC.ink)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    if pts.count >= 2 {
                        PCSpark(values: pts.map { Optional($0.kg) }, hue: hue).frame(height: 54)
                    } else {
                        Color.clear.frame(height: 54)
                    }
                    // the change, signed, beside nothing else: the line already shows from where to where
                    Text(first.flatMap { f in last.map { ($0 - f < 0 ? "−" : "+") + sulyKg(abs($0 - f)) + " kg" } } ?? "–")
                        .font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("12 hét: " + (first.flatMap { f in last.map { "\(sulyKg(f)) kilóról \(sulyKg($0)) kilóra" } } ?? "kevés még a mérés")
                            + ". Megnyitja a 12 hetes görbét.")
        .accessibilityAddTraits(.isButton)
    }

    private var bodyDoor: some View {
        let fat = sulyLatest(s.fatPct, now: Date()), lean = sulyLatest(s.leanKg, now: Date())
        return Button(action: openBody) {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Testzsír").font(PText.title).foregroundStyle(PC.ink)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    Spacer(minLength: 0)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(fat.map(sulyKg) ?? "–").font(PCFont.number(40, .semibold, relativeTo: .title))
                            .foregroundStyle(fat == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                        if fat != nil { Text("%").font(PText.strong).foregroundStyle(PC.ink3) }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Testösszetétel: " + (fat.map { "testzsír \(sulyKg($0)) százalék" } ?? "nincs friss mérés")
                            + (lean.map { ", izomtömeg \(sulyKg($0)) kilogramm" } ?? "") + ". Megnyitja.")
        .accessibilityAddTraits(.isButton)
    }
}
