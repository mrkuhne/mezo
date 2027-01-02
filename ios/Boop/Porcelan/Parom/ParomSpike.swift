#if DEBUG
import SwiftUI
import UserNotifications
import BoopDesign

// ATLAS · Párom — THROWAWAY look spike of step 1 (mezo-r36n9.607.1, spec 2026-12-30-atlas-parom-design.md).
// Invented data, no server, no store. Nothing here is the final code: the build starts after the owner's OK.
// `-previewParom hub|oldal|beallitas|tippek|ma` · `-parom full|keves|nincs|nemtudom|rendszertelen|betolt|hiba|offline`
// · `-paromOpen info|settings|delete|when|answered|bejott|napok|tud|ures`.

/// The invented partner of the spike.
enum PSFix {
    static let name = "Panni"
    /// The invented cycle follows the real day: the last start was 19 days ago, the next is a week away.
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian); c.locale = Locale(identifier: "hu_HU"); c.firstWeekday = 2; return c
    }
    static func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: .now))! }
    static let next = 7...11, nextWide = 6...12
    private static func words(_ d: Date, _ format: String) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = format; return f.string(from: d)
    }
    static func range(_ r: ClosedRange<Int>) -> String {
        let a = day(r.lowerBound), b = day(r.upperBound)
        return calendar.isDate(a, equalTo: b, toGranularity: .month)
            ? "\(words(a, "MMMM d"))–\(words(b, "d"))." : "\(words(a, "MMMM d.")) – \(words(b, "MMMM d."))"
    }
    /// The short name of a day's month, as the calendar marks a new month.
    static func month(_ offset: Int) -> String { words(day(offset), "MMM") }
    static var nextRange: String { range(next) }
    static var nextRangeWide: String { range(nextWide) }
    static var starts: [String] { [-19, -47, -75, -104].map { words(day($0), "MMMM d.") } }
}

enum PSStage: Int, CaseIterable, Identifiable {
    case menstruation, after, middle, before
    var id: Int { rawValue }
    /// The stage in everyday words, as the card says it.
    var words: String {
        switch self {
        case .menstruation: "Menstruáció"
        case .after: "A menstruáció utáni napok"
        case .middle: "A ciklus közepe"
        case .before: "A menstruáció előtti napok"
        }
    }
    /// Where the stage lies on a 28-day turn (the spike's fixed drawing).
    var span: ClosedRange<Double> {
        switch self {
        case .menstruation: 0...(5.0 / 28)
        case .after: (5.0 / 28)...(13.0 / 28)
        case .middle: (13.0 / 28)...(17.0 / 28)
        case .before: (17.0 / 28)...1
        }
    }
}

enum PSKind: String, CaseIterable {
    case food, chore, quiet, together, words
    var name: String {
        switch self {
        case .food: "Étel"
        case .chore: "Teendő"
        case .quiet: "Nyugalom"
        case .together: "Együtt"
        case .words: "Szavak"
        }
    }
    var symbol: String {
        switch self {
        case .food: "fork.knife.circle.fill"
        case .chore: "list.clipboard"
        case .quiet: "cup.and.saucer"
        case .together: "heart.circle.fill"
        case .words: "bubble.left.circle.fill"
        }
    }
}

struct PSTip: Identifiable {
    let id = UUID()
    /// nil = works without a stage (no regular cycle, or nothing known).
    let stage: PSStage?
    let kind: PSKind
    let text: String
    var learned = false
}

/// The sample tips the owner judges the tone by: all four stages, all five kinds, one learned, one without a cycle.
enum PSTips {
    static let all: [PSTip] = [
        PSTip(stage: .menstruation, kind: .chore, text: "Intézd el ma te a bevásárlást és a mosogatást, még mielőtt szóba kerülne."),
        PSTip(stage: .menstruation, kind: .food, text: "Főzz ma valami meleget, amit \(PSFix.name) szeret."),
        PSTip(stage: .after, kind: .together, text: "Szervezz a hétre egy programot, amiről \(PSFix.name) már régóta beszél."),
        PSTip(stage: .after, kind: .words, text: "Kérdezd meg, mit tervez \(PSFix.name) a hétre, és miben segíthetsz."),
        PSTip(stage: .middle, kind: .together, text: "Töltsétek a ma estét kettesben, akár csak egy séta erejéig."),
        PSTip(stage: .middle, kind: .words, text: "Mondd el ma \(PSFix.name)nak, mit köszönsz neki ezen a héten."),
        PSTip(stage: .before, kind: .quiet, text: "Szerezz \(PSFix.name)nak ma estére egy szabad órát: a vacsorát és a rendrakást intézd te."),
        PSTip(stage: .before, kind: .food, text: "Múltkor ilyenkor jólesett \(PSFix.name)nak, hogy te főztél. Főzz ma is.", learned: true),
        PSTip(stage: .before, kind: .words, text: "Ha \(PSFix.name) ma elmesél valami bosszantót, hallgasd végig, mielőtt tanácsot adnál."),
        PSTip(stage: nil, kind: .chore, text: "Kérdezd meg, mit vehetsz le ma \(PSFix.name) válláról."),
    ]
    static var today: PSTip { all[6] }
    static var another: PSTip { all[8] }
    static var noCycle: PSTip { all[9] }
}

/// What the page knows, as the spike's states.
enum PSState: String, CaseIterable, Identifiable {
    case full, keves, nincs, nemtudom, rendszertelen, betolt, hiba, offline
    var id: String { rawValue }
    var hubName: String {
        switch self {
        case .full: "Minden megvan"
        case .keves: "Még kevés az adat"
        case .nincs: "Még nincs kezdőnap"
        case .nemtudom: "Most nem tudom, hol tart"
        case .rendszertelen: "Nincs rendszeres ciklus"
        case .betolt: "Betöltés"
        case .hiba: "Hiba"
        case .offline: "Nincs internet"
        }
    }
}

enum PSRoute: Hashable {
    case page(PSState), worked(empty: Bool), startDays, known, setup, tips, ma
}

/// The spike inside the real app: Ma's card opens it over the page, with its own navigation for the doors. (A push
/// on Ma's own stack hung the spike: the shell drives that stack by its own path. The build registers a real route.)
struct PSInApp: View {
    let onBack: () -> Void
    @State private var path: [PSRoute] = []
    private var state: PSState { PSState(rawValue: UserDefaults.standard.string(forKey: "parom") ?? "") ?? .full }
    var body: some View {
        NavigationStack(path: $path) {
            ParomSpikePage(state: state, open: nil, onBack: onBack, go: { path.append($0) })
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: PSRoute.self) { r in
                    let back = { if !path.isEmpty { path.removeLast() } }
                    Group {
                        switch r {
                        case .worked(let empty): PSWorkedPage(empty: empty, onBack: back)
                        case .startDays: PSStartDaysPage(onBack: back)
                        default: PSKnownPage(onBack: back)
                        }
                    }
                    .vkPage()
                }
        }
        .pcWidePage()
        .preferredColorScheme(.dark)
    }
}

/// The spike's root: a menu of every screen and state, or one of them opened straight for a still.
struct ParomSpikeRoot: View {
    let what: String
    @State private var path: [PSRoute] = []
    private var state: PSState { PSState(rawValue: UserDefaults.standard.string(forKey: "parom") ?? "") ?? .full }
    private var open: String? { UserDefaults.standard.string(forKey: "paromOpen") }

    var body: some View {
        NavigationStack(path: $path) {
            start
                .navigationDestination(for: PSRoute.self) { route in
                    destination(route).vkPage()
                }
        }
        .pcWidePage()
        .preferredColorScheme(.dark)
        .task {
            // `-paromNotify YES`: the stage notification as the Lock Screen shows it (neutral: no name, no cycle word)
            guard UserDefaults.standard.bool(forKey: "paromNotify") else { return }
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.body = "Van egy ötletem mára."
            let request = UNNotificationRequest(identifier: "parom-spike", content: content,
                                                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 12, repeats: false))
            try? await center.add(request)
        }
    }

    @ViewBuilder private var start: some View {
        switch what {
        case "oldal":
            switch open {
            case "bejott": PSWorkedPage(empty: false, onBack: {})
            case "ures": PSWorkedPage(empty: true, onBack: {})
            case "napok": PSStartDaysPage(onBack: {})
            case "tud": PSKnownPage(onBack: {})
            default: ParomSpikePage(state: state, open: open, onBack: {}, go: { path.append($0) })
            }
        case "beallitas": PSAccountSheetStill(step: UserDefaults.standard.string(forKey: "paromStep").flatMap { Int($0) })
        case "tippek": PSTipsGallery(onBack: {})
        case "ma": PSMaStill()
        default: hub
        }
    }

    @ViewBuilder private func destination(_ route: PSRoute) -> some View {
        let back = { if !path.isEmpty { path.removeLast() } }
        switch route {
        case .page(let s): ParomSpikePage(state: s, open: nil, onBack: back, go: { path.append($0) })
        case .worked(let empty): PSWorkedPage(empty: empty, onBack: back)
        case .startDays: PSStartDaysPage(onBack: back)
        case .known: PSKnownPage(onBack: back)
        case .setup: PSAccountSheetStill(step: nil, onClose: back, onDone: { path = [.page(.full)] })
        case .tips: PSTipsGallery(onBack: back)
        case .ma: PSMaStill(onBack: back, onOpen: { path.append(.page(.full)) })
        }
    }

    /// Not a product screen: the door to every screen of the spike.
    private var hub: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                Text("Párom · próbaváltozat").font(PCFont.page).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                PCTray {
                    hubRow("A Párom oldal", .page(.full))
                    PCRule()
                    hubRow("Beállítás a fiók lapjáról", .setup)
                    PCRule()
                    hubRow("A kártya a Ma oldalon", .ma)
                    PCRule()
                    hubRow("Mintatippek", .tips)
                }
                PCGroupHead("Állapotok")
                PCTray {
                    ForEach(Array(PSState.allCases.dropFirst())) { s in
                        hubRow(s.hubName, .page(s))
                        if s != PSState.allCases.last { PCRule() }
                    }
                }
            }
            .padding(.horizontal, PC.margin).padding(.vertical, 24)
        }
        .pcNarrow()
        .background { PCGround(lean: .pale) }
    }

    private func hubRow(_ title: String, _ route: PSRoute) -> some View {
        Button { path.append(route) } label: { PCShelfRow(title: title, opens: true) }.buttonStyle(PCPress())
    }
}

/// The head of a pushed spike page: back, the page's name, its round doors.
struct PSHead<Trailing: View>: View {
    let title: String
    let onBack: () -> Void
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(spacing: 8) {
            PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
            Text(title).font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing
        }
        .frame(height: 48)
    }
}

extension PSHead where Trailing == EmptyView {
    init(title: String, onBack: @escaping () -> Void) { self.init(title: title, onBack: onBack) { EmptyView() } }
}
#endif
