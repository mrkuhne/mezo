import SwiftUI
import BoopCore
import BoopDesign

// The small shared parts of the Porcelán pantry, weekly menu and shopping list (Átépítés 15, `mezo-r36n9.421.64`).
// Everything they show comes from the old screens' own builders (`EtelKamra.swift`, `EvadMenu…`); these only draw.

/// The search field of the pantry: the canon's pressed-in well with the clear button (row 12's `PEtelSearchPage`).
struct PKMSearch: View {
    let prompt: String
    @Binding var query: String
    var focus: FocusState<Bool>.Binding

    var body: some View {
        PCWell(padding: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.subheadline.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                TextField("", text: $query, prompt: Text(prompt).foregroundStyle(PC.ink3))
                    .font(PCFont.body).foregroundStyle(PC.ink).focused(focus).submitLabel(.search)
                    .accessibilityLabel("Keresés a kamrában és a katalógusban")
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(PC.ink3).frame(width: 44, height: 44)
                    }
                    .buttonStyle(PCPlain()).accessibilityLabel("Keresés törlése")
                }
            }
            .padding(.leading, 16).padding(.trailing, 4).frame(minHeight: 50)
        }
        .pcNarrow()   // a field is a control: it keeps the margin (`PCWide`)
    }
}

/// One plain sentence in a pressed-in well: an empty list, a state, a problem; with its one action when it has one.
struct PKMNote: View {
    let text: String
    var action: String? = nil
    var symbol: String? = nil
    var onAction: () -> Void = {}

    var body: some View {
        PCWell {
            VStack(alignment: .leading, spacing: 12) {
                Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                if let action { PCSecondaryButton(action, symbol: symbol, action: onAction) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Raised cards still loading: the bones of a food card, a meal card or a list.
struct PKMBones: View {
    var count = 4
    var tiles = true
    var body: some View {
        VStack(spacing: 14) {
            ForEach(0..<count, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        PCBone(width: 52, height: 52, radius: 26)
                        VStack(alignment: .leading, spacing: 8) { PCBone(width: 170); PCBone(width: 60, height: 10) }
                    }
                    if tiles { HStack(spacing: 6) { ForEach(0..<4, id: \.self) { _ in PCBone(width: 70, height: 36, radius: 12) } } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .pcCard(padding: 14) { PCRaised(radius: PC.tileRadius) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Betöltés folyamatban")
    }
}

/// The round tick of a list row: an empty pressed ring, or the food hue filled with a drawn tick.
struct PKMTick: View {
    let on: Bool
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 28
    var body: some View {
        ZStack {
            if on {
                Circle().fill(PCHue.recovery.strong)
                Image(systemName: "checkmark").font(.system(size: side * 0.46, weight: .heavy, design: .rounded)).foregroundStyle(PC.onAction)
            } else {
                Circle().strokeBorder(PC.ink3.opacity(0.55), lineWidth: 2)
            }
        }
        .frame(width: min(side, 40), height: min(side, 40))
        .accessibilityHidden(true)
    }
}

/// How processed a food is: four steps, lit up to its own, and the word; over his own limit it says so.
struct PKMNova: View {
    let nova: Int?
    let limit: Int?
    static func word(_ nova: Int?) -> String {
        nova.flatMap { [1: "Feldolgozatlan", 2: "Kevéssé feldolgozott", 3: "Feldolgozott", 4: "Ultra-feldolgozott"][$0] } ?? "Nincs besorolás"
    }
    private var over: Bool { nova.flatMap { n in limit.map { n > $0 } } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(1...4, id: \.self) { level in
                    Capsule().fill((nova ?? 0) >= level ? (over ? PCHue.load.strong : PCHue.food.strong) : PC.ink3.opacity(0.2)).frame(height: 8)
                }
            }
            NKFlowRow(spacing: 8, rowSpacing: 6) {
                Text(Self.word(nova) + (nova.map { ", NOVA \($0)" } ?? "")).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                if over { PCStatusPill("a határod fölött", hue: .load) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((nova.map { "NOVA \($0), " } ?? "") + Self.word(nova) + (over ? ", a határod fölött" : ""))
    }
}

/// Where a food's facts came from, in Atlas's name (the shared line still carries the old one).
func pkmProvenance(_ row: PantryRow) -> [String] {
    provenanceLines(row).map { $0.replacingOccurrences(of: "Boop becslése", with: "Atlas becslése") }
}

/// „100 g-ra", „1 db-ra", „100 ml-re": what a food's numbers belong to.
func pkmBasis(_ row: PantryRow) -> String { factsHeading(row).lowercased() }

// MARK: - The weekly menu, as pure decisions

/// The day the menu opens on: the first one that is not over (today in this week, Monday in the next one).
func pkmFirstDay(_ days: [EvadMenuDay], past: (String) -> Bool = { evadIsPast($0) }) -> EvadMenuDay? {
    days.first { !past($0.date) } ?? days.last
}

/// A meal can be swapped when its day is not over and there is something to swap (the old row's rule).
func pkmCanSwap(_ meal: EvadMenuMeal, allowed: Int, past: Bool) -> Bool {
    !past && (meal.recipeId != nil || allowed > 0)
}

/// What the menu's head says and offers, from its status.
struct PKMMenuHead: Equatable {
    enum Act: Equatable { case choose, build, approve, again, next }
    let title: String
    let text: String
    let main: Act?
    let second: Act?

    init(_ w: EvadMenuWeek, nextWeek: Bool, when: (day: Int, time: String)?) {
        let range = (nextWeek ? "Jövő hét" : "E hét") + ", " + evadWeekRange(w.weekStart)
        switch w.status {
        case "seeding":
            title = "Válaszd ki, melyik receptjeidből álljon a menü."
            text = "\(w.recipeCount) recepted van. A menü csak a kiválasztottakból áll össze, az edzésnapjaidhoz igazítva."
            main = .choose; second = nil
        case "none":
            title = range
            if let when {
                let names = ["Hétfőn", "Kedden", "Szerdán", "Csütörtökön", "Pénteken", "Szombaton", "Vasárnap"]
                text = "Erre a hétre még nincs menü. \(names[min(6, max(0, when.day))]) \(when.time)-kor magamtól is összeállítom, de most is megcsinálhatom."
            } else {
                text = "Erre a hétre még nincs menü. Magától nem készül el, de most összeállíthatom."
            }
            main = .build; second = nil
        case "proposed":
            title = range
            text = "Elkészült a menüd. Edzésnapon többet eszel, pihenőnapon kevesebbet. Bármelyik ételt lecserélheted. Ha jóváhagyod, bekerül a napi tervedbe, és elkészül a bevásárlólista."
            main = .approve; second = .again
        default:
            title = range
            text = "Ezt a menüt jóváhagytad, ezek az ételek jönnek a napi tervedben."
            main = nil; second = nextWeek ? nil : .next
        }
    }
}

// MARK: - The shopping list, as pure decisions

/// How far the shopping is: what is in the basket of what is still needed.
func pkmBasket(_ l: EvadShoppingList) -> (done: Int, all: Int) {
    let live = l.items.filter { !$0.removed }
    return (live.count(where: \.checked), live.count)
}

/// „24 tételből 9 van a kosárban." / „Minden a kosárban van."
func pkmBasketLine(done: Int, all: Int) -> String {
    all == 0 ? "A lista most üres." : done == all ? "Minden a kosárban van." : "\(all - done) tétel van még hátra."
}

/// A new staple's name when it may join the list: trimmed, at most 80 characters, not there yet (whatever the case).
func pkmStaple(_ draft: String, in names: [String]) -> String? {
    let n = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !n.isEmpty, n.count <= 80, !names.contains(where: { $0.lowercased() == n.lowercased() }) else { return nil }
    return n
}

/// An allergen mark in plain words for the card: „Tej van benne", „Tej nyomokban lehet benne". The level (allergy,
/// intolerance, avoided) is the mark's colour here and stays in VoiceOver's sentence (`pantrySensitivity`'s own text).
func pkmPlainMark(_ b: DraftBadge) -> DraftBadge {
    guard let name = b.text.components(separatedBy: " · ").first, name != b.text else { return b }
    let many = ["crustaceans", "nuts", "sulphites", "molluscs"].map(allergenName).contains(name)
    if b.text.hasSuffix(": tartalmazza") { return DraftBadge(text: "\(name) \(many ? "vannak" : "van") benne", tone: b.tone) }
    if b.text.hasSuffix(": nyomokban") { return DraftBadge(text: "\(name) nyomokban \(many ? "lehetnek" : "lehet") benne", tone: b.tone) }
    return b
}

/// What the overview says about his allergens. Never „all fine": no mark may also mean no rules, no answer or no data.
func pkmShelfWord(_ rows: [PantryRow], profile: SensitivityProfile?) -> String {
    let count = "A kamrádban \(rows.count) étel van."
    guard let profile else { return count + " Az allergénszabályaidat most nem érem el, ezért ezekről nem tudok szólni." }
    guard profile.items.contains(where: \.isStructured) else { return count + " Nem adtál meg allergént, amire figyeljek." }
    let states = rows.map { pantrySensitivity($0, profile: profile) }
    let flagged = states.count { if case .flagged = $0 { true } else { false } }
    let silent = states.count { if case .noData = $0 { true } else { false } }
    return count + (flagged > 0 ? " Ebből \(flagged) olyan, amiről az allergénjeid miatt szólok." : " Egyikről sem tudok olyat, ami miatt szólnom kellene.")
        + (silent > 0 ? " \(silent) ételnél nincs allergénadat. Ez nem azt jelenti, hogy nincs benne." : "")
}

/// What the food page's allergen door says to VoiceOver.
func pkmAllergenWord(_ row: PantryRow, profile: SensitivityProfile?) -> String {
    switch pantrySensitivity(row, profile: profile) {
    case .flagged(let b): return b.map(\.text).joined(separator: ", ")
    case .noData: return "nincs adat"
    case .nothing:
        let declared = declaredAllergens(row)
        return declared.isEmpty ? (profile == nil ? "a szabályaidat most nem érem el" : "nincs mit jeleznem") : declared.joined(separator: ", ")
    }
}

/// What the numbers of the review form belong to: „100 grammban", „100 milliliterben", „1 darabban".
func pkmPerHeading(per: Double, unit: String) -> String {
    let n = huNumber(per)
    switch unit.lowercased() {
    case "g": return "\(n) grammban"
    case "ml": return "\(n) milliliterben"
    case "db": return "\(n) darabban"
    default: return "\(n) \(unit) értékei"
    }
}
