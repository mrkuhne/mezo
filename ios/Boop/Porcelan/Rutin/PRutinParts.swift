import SwiftUI
import BoopCore
import BoopDesign

// Row 27 of the Atlas · Porcelán rebuild (`mezo-r36n9.421.32`): the Rutin page and its card. The twenty-step builder is
// row 28: until then every „Építsük fel" / „Rutin módosítása" opens today's `RutinWizardCover`, untouched.

/// **The Rutin door**: every caller opens the Rutin page through here (the Ma card and the running Rutin's scene in
/// both looks, later the weight page's 12-week sheet), so the switch picks the screen in one place.
enum RutinDoor {
    @MainActor @ViewBuilder
    static func page(hub: RutinHub) -> some View {
        if PorcelanLook.on {
            PRutinPage(hub: hub)
        } else {
            RutinPage(hub: hub)
        }
    }
}

/// The area's colours and symbols in Porcelán.
enum PRutin {
    /// The page wears Ma's teal: Rutin has no main page of its own and its card lives on Ma (as Szokások, #282).
    static var tab: PCTab { .ma }
    static var hue: PCHue {
        #if DEBUG
        // look round only: `-pRutinNeutral YES` shows the neutral candidate (#274)
        if UserDefaults.standard.bool(forKey: "pRutinNeutral") { return .neutral }
        #endif
        return .recovery
    }
}

/// The same values and wording the old page builds inline, as pure functions (one source for the new page's text).
@MainActor enum PRutinLines {
    /// „dec. 1. – febr. 23." — the season's two ends, as the old page's head line.
    static func dates(start: String, end: String) -> String { "\(RutinHub.day(start)) – \(RutinHub.day(end))" }

    /// „heti 4 nap + 2 sport" — the block's week.
    static func block(gymDays: Int, sport: Int) -> String {
        "heti \(gymDays) nap" + (sport == 0 ? "" : " + \(sport) sport")
    }

    /// „edzésnapon 2350 kcal · pihenőnapon 2050 · 160 g fehérje" — empty when the season has none of them.
    static func food(train: Int?, rest: Int?, protein: Int?) -> String {
        [train.map { "edzésnapon \($0) kcal" }, rest.map { "pihenőnapon \($0)" }, protein.map { "\($0) g fehérje" }]
            .compactMap { $0 }.joined(separator: " · ")
    }

    /// „7 ó 30 · lefekvés 22:45".
    static func sleep(needMin: Int?, bedtime: String?) -> String {
        [needMin.map { "\($0 / 60) ó \(String(format: "%02d", $0 % 60))" }, bedtime.map { "lefekvés \($0)" }]
            .compactMap { $0 }.joined(separator: " · ")
    }

    /// How much of the sleep need the nights reach, 0…1; nil without both numbers.
    static func sleepFraction(avgMin: Int?, needMin: Int?) -> Double? {
        guard let a = avgMin, let n = needMin else { return nil }
        return min(1, Double(a) / Double(max(n, 1)))
    }

    /// How far the season is, 0…1.
    static func weekFraction(week: Int, weeks: Int) -> Double { Double(week) / Double(max(weeks, 1)) }

    /// „Ma mérve 81,6 kg" / „Tegnap mérve …" / „3 napja mérve …"; nil before the weigh-in is read.
    static func latest(kg: Double?, daysAgo: Int?) -> String? {
        guard let kg, let days = daysAgo else { return nil }
        let when = days <= 0 ? "Ma mérve" : (days == 1 ? "Tegnap mérve" : "\(days) napja mérve")
        return "\(when) \(rtDec(kg)) kg"
    }

    /// „Trend 81,4 kg" or „nincs mérés".
    static func trend(_ kg: Double?) -> String { kg.map { "Trend \(rtDec($0)) kg" } ?? "nincs mérés" }

    /// The planned course as a line: the change from the start, week by week (the old drawing without its wiggle).
    static func course(kgPerWeek: Double, weeks: Int) -> [Double?] {
        (0...max(weeks, 1)).map { Double($0) * kgPerWeek }
    }

    /// The pace word, as the old page says it.
    static func pace(_ status: String) -> String { RutinPage.pace(status) }
}

/// The Rutin's pushed page: the round back and the area's name in one short row, then the content on Ma's ground.
struct PRutinBackPage<Content: View>: View {
    let onClose: () -> Void
    @ViewBuilder var content: Content
    @Environment(PCChromeState.self) private var chrome: PCChromeState?

    var body: some View {
        PCPage(tab: PRutin.tab) {
            HStack(spacing: 10) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose)
                Text("Rutin").font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .frame(height: 48)
        } content: {
            content
        }
        #if DEBUG
        // stills: `-pRutinBottom YES` opens the page scrolled to its foot
        .defaultScrollAnchor(UserDefaults.standard.bool(forKey: "pRutinBottom") ? .bottom : nil)
        #endif
        .navigationBarBackButtonHidden()
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
    }
}
