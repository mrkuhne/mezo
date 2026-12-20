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
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .frame(minHeight: 56)
    }
}


/// A row of numbers side by side that stacks at the accessibility text sizes, so no number is cut („8… kg").
struct PStatRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicType
    @ViewBuilder let content: Content

    var body: some View {
        let layout = dynamicType.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout { content }
    }
}

extension View {
    /// Chart labels sit on tight bars and ticks: they stay at the standard size, so the numbers never run together; the
    /// chart's numbers are spoken and stated in larger text around it.
    func pChartTextCap() -> some View { dynamicTypeSize(...DynamicTypeSize.large) }
}
