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
    static let nextRange = "január 7–11."
    static let nextRangeWide = "január 6–12."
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
        case .food: "fork.knife"
        case .chore: "checklist"
        case .quiet: "cup.and.saucer.fill"
        case .together: "heart.fill"
        case .words: "bubble.left.fill"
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
        PSTip(stage: .menstruation, kind: .chore, text: "Vedd át ma a bevásárlást és a mosogatást, hogy \(PSFix.name)nak ne kelljen kérnie."),
        PSTip(stage: .menstruation, kind: .food, text: "Főzz ma valami meleget, amit \(PSFix.name) szeret, és vidd oda neki."),
        PSTip(stage: .after, kind: .together, text: "Szervezz a hétre egy közös programot, amit \(PSFix.name) régóta emleget."),
        PSTip(stage: .after, kind: .words, text: "Kérdezd meg \(PSFix.name)t, mit tervez a hétre, és miben számít rád."),
        PSTip(stage: .middle, kind: .together, text: "Hívd el \(PSFix.name)t ma este kettesben, akár csak egy sétára."),
        PSTip(stage: .middle, kind: .words, text: "Mondj ma \(PSFix.name)nak egy konkrét dolgot, amit a héten jól csinált."),
        PSTip(stage: .before, kind: .quiet, text: "Hagyj \(PSFix.name)nak ma estére egy szabad órát: a vacsorát és a rendrakást vidd te."),
        PSTip(stage: .before, kind: .food, text: "Múltkor ilyenkor jólesett \(PSFix.name)nak, hogy te főztél. Főzz ma is.", learned: true),
        PSTip(stage: .before, kind: .words, text: "Ha \(PSFix.name) ma elmesél valamit, ami bántja, először csak hallgasd végig."),
        PSTip(stage: nil, kind: .chore, text: "Kérdezd meg \(PSFix.name)t, mi az az egy dolog, amit ma levehetsz a válláról."),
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
        case .setup: PSAccountSheetStill(step: nil, onDone: { path = [.page(.full)] })
        case .tips: PSTipsGallery(onBack: back)
        case .ma: PSMaStill(onOpen: { path.append(.page(.full)) })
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
