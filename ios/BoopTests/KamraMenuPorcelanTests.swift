import Foundation
import Testing
import BoopCore
@testable import Boop

/// Átépítés 15 · Kamra, menü, lista (`mezo-r36n9.421.64`): the new pages share the old ones' stores and models; these
/// pin what the new face decides itself.
@MainActor struct KamraMenuPorcelanTests {
    private func row(_ name: String = "Görög joghurt", kcal: Double? = 73, nova: Int? = 1, allergens: [String: AllergenState] = [:],
                     brand: String? = nil, unit: String = "g", source: String? = nil, onShelf: Bool = true) -> PantryRow {
        var r = PantryRow(id: onShelf ? UUID() : nil, catalogId: UUID(), name: name, per: 100, unit: unit, kcal: kcal,
                          proteinG: kcal == nil ? nil : 10, carbsG: kcal == nil ? nil : 4, fatG: kcal == nil ? nil : 2,
                          nova: nova, allergens: allergens, onShelf: onShelf, category: "dairy")
        r.brand = brand; r.source = source
        return r
    }
    private let milk = SensitivityProfile(items: [SensitivityItem(key: "milk", level: .intolerance, note: nil)],
                                          novaRule: NovaRule(enabled: true, maxLevel: 2))

    private func week(_ status: String, days: String = "[]", allowed: Int = 6, recipes: Int = 12) throws -> EvadMenuWeek {
        let json = #"{"id":"w","weekStart":"2026-12-21","status":"\#(status)","allowedCount":\#(allowed),"recipeCount":\#(recipes),"days":\#(days)}"#
        return try JSONDecoder().decode(EvadMenuWeek.self, from: Data(json.utf8))
    }

    // MARK: the pantry

    /// The mark on the card is plain Hungarian; the level stays in the tone and in the food's own page.
    @Test func anAllergenMarkIsAPlainSentence() throws {
        guard case .flagged(let contains) = pantrySensitivity(row(allergens: ["milk": .contains]), profile: milk) else { Issue.record("not flagged"); return }
        #expect(contains.map { pkmPlainMark($0).text } == ["Tej van benne"])
        #expect(pkmPlainMark(contains[0]).tone == contains[0].tone)
        guard case .flagged(let traces) = pantrySensitivity(row(allergens: ["milk": .traces]), profile: milk) else { Issue.record("not flagged"); return }
        #expect(traces.map { pkmPlainMark($0).text } == ["Tej nyomokban lehet benne"])
        let other = DraftBadge(text: "valami más", tone: .notice)
        #expect(pkmPlainMark(other) == other)
    }

    /// Some allergens are named in the plural; the sentence follows.
    @Test func aPluralAllergenKeepsItsGrammar() throws {
        let nuts = SensitivityProfile(items: [SensitivityItem(key: "nuts", level: .allergy, note: nil)], novaRule: NovaRule(enabled: false, maxLevel: 4))
        func mark(_ s: AllergenState) throws -> [String] {
            guard case .flagged(let b) = pantrySensitivity(row(allergens: ["nuts": s]), profile: nuts) else { Issue.record("not flagged"); return [] }
            return b.map { pkmPlainMark($0).text }
        }
        #expect(try mark(.contains) == ["Diófélék vannak benne"])
        #expect(try mark(.traces) == ["Diófélék nyomokban lehetnek benne"])
    }

    /// The overview never says a food is safe: „no mark" may also mean no rules, no answer, or no data.
    @Test func theOverviewSaysWhatItDoesNotKnow() {
        let known = row(allergens: ["milk": .contains]), silent = row("Zab")
        let nothingWatched = SensitivityProfile(items: [], novaRule: NovaRule(enabled: false, maxLevel: 4))
        #expect(pkmShelfWord([known, silent], profile: nil).contains("most nem érem el"))
        #expect(pkmShelfWord([known, silent], profile: nothingWatched).contains("Nem adtál meg allergént"))
        let both = pkmShelfWord([known, silent], profile: milk)
        #expect(both.contains("1 olyan") && both.contains("1 ételnél nincs allergénadat") && both.contains("nem azt jelenti, hogy nincs benne"))
        for p in [nil, nothingWatched, milk] { #expect(!pkmShelfWord([silent], profile: p).contains("egyik sem")) }
    }

    @Test func theAllergenDoorSaysWhyItIsSilent() {
        #expect(pkmAllergenWord(row(), profile: nil) == "a szabályaidat most nem érem el")
        #expect(pkmAllergenWord(row(), profile: milk) == "nincs adat")
        #expect(pkmAllergenWord(row(), profile: SensitivityProfile(items: [], novaRule: NovaRule(enabled: false, maxLevel: 4))) == "nincs mit jeleznem")
        #expect(pkmAllergenWord(row(allergens: ["milk": .contains]), profile: nil) == "Tej: tartalmazza")
    }

    @Test func theReviewNamesItsOwnBasis() {
        #expect(pkmPerHeading(per: 100, unit: "g") == "100 grammban")
        #expect(pkmPerHeading(per: 100, unit: "ml") == "100 milliliterben")
        #expect(pkmPerHeading(per: 1, unit: "db") == "1 darabban")
        #expect(pkmPerHeading(per: 30, unit: "adag") == "30 adag értékei")
    }

    /// What the card no longer draws (the group, NOVA, the missing allergen data) is still said by VoiceOver.
    @Test func theCardSaysEverythingTheOldRowDid() {
        let said = PKMFoodCard.spoken(row(brand: "Kék tál", onShelf: false), points: 82, profile: milk)
        for part in ["Görög joghurt", "Kék tál", "Tejtermék", "a közös katalógusból", "100 g", "NOVA 1", "allergén: nincs adat", "pontszám 82"] {
            #expect(said.contains(part), "\(part) is missing from: \(said)")
        }
        #expect(PKMFoodCard.spoken(row(kcal: nil), points: nil, profile: nil).contains("nincs tápérték-adat"))
    }

    @Test func theSourceIsSaidInAtlassName() {
        let lines = pkmProvenance(row(source: "ai_estimate"))
        #expect(lines.contains("Forrás: Atlas becslése"))
        #expect(!lines.joined().contains("Boop"))
        #expect(pkmBasis(row()) == "100 g-ra")
        #expect(pkmBasis(row(unit: "ml")) == "100 ml-re")
    }

    // MARK: adding a food

    private func adding(_ found: NewPantryFood?) -> PantryAddModel {
        PantryAddModel(route: .link, scraper: { _ in found }, labeler: { _ in found }, saver: { _ in PantryRow(name: "x") })
    }

    /// The untouched form asks for nothing; once he has begun, the foot says what is missing.
    @Test func theFootSaysWhatHoldsTheSave() {
        let m = PantryAddModel(route: .manual, scraper: { _ in nil }, labeler: { _ in nil }, saver: { _ in PantryRow(name: "x") })
        #expect(PKMConfirm.hint(m) == nil && !m.canSave)
        m.food.name = "Túró"
        #expect(PKMConfirm.hint(m)?.contains("energia") == true)
        m.food.kcal = 120
        #expect(PKMConfirm.hint(m) == nil && m.canSave)
        m.food.fatG = -1
        #expect(PKMConfirm.hint(m) == "Valamelyik szám nem lehet negatív.")
        m.food.name = " "
        #expect(PKMConfirm.hint(m) == "Add meg a nevét.")
    }

    /// An unsure reading cannot be saved unseen, and the card says where it was read from.
    @Test func anUnsureReadingWaitsForHisTick() async {
        let m = adding(NewPantryFood(name: "Zabkeksz", kcal: 410, origin: .link("https://bolt.example/keksz"), confidence: 0.4, needsReview: true))
        await m.readLink("https://bolt.example/keksz")
        #expect(m.stage == .confirm && m.needsLook && !m.canSave)
        #expect(PKMConfirm.hint(m)?.hasPrefix("Nézd át") == true)
        #expect(PKMConfirm.source(m.food.origin).contains("a termék oldaláról"))
        #expect(PKMConfirm.source(.labelPhoto).contains("a csomagolásról"))
        m.looked = true
        #expect(m.canSave && PKMConfirm.hint(m) == nil)
    }

    // MARK: the weekly menu

    /// Each state of the week has its one action; nothing is offered twice.
    @Test func theMenusHeadOffersWhatTheWeekWaitsFor() throws {
        let when = (day: 6, time: "18:00")
        let seeding = try PKMMenuHead(week("seeding", allowed: 0), nextWeek: true, when: when)
        #expect(seeding.main == .choose && seeding.second == nil && seeding.text.contains("12 recepted van"))
        let none = try PKMMenuHead(week("none"), nextWeek: true, when: when)
        #expect(none.main == .build && none.text.contains("Vasárnap 18:00-kor"))
        #expect(try PKMMenuHead(week("none"), nextWeek: true, when: nil).text.contains("Magától nem készül el"))
        let proposed = try PKMMenuHead(week("proposed"), nextWeek: true, when: when)
        #expect(proposed.main == .approve && proposed.second == .again && proposed.title.hasPrefix("Jövő hét"))
        let thisWeek = try PKMMenuHead(week("approved"), nextWeek: false, when: when)
        #expect(thisWeek.main == nil && thisWeek.second == .next && thisWeek.title.hasPrefix("E hét"))
        #expect(try PKMMenuHead(week("approved"), nextWeek: true, when: when).second == nil)
    }

    @Test func theMenuOpensOnTheFirstDayThatIsNotOver() throws {
        let w = try week("approved", days: #"[{"date":"2026-12-21"},{"date":"2026-12-22"},{"date":"2026-12-23"}]"#)
        #expect(pkmFirstDay(w.days) { $0 < "2026-12-22" }?.date == "2026-12-22")
        #expect(pkmFirstDay(w.days) { _ in false }?.date == "2026-12-21")
        #expect(pkmFirstDay(w.days) { _ in true }?.date == "2026-12-23")
        #expect(pkmFirstDay([]) == nil)
    }

    /// The old row's rule: a day that is over cannot be swapped; a tip can once there is a recipe to put there.
    @Test func whatCanBeSwapped() throws {
        let w = try week("approved", days: #"[{"date":"2026-12-21","meals":[{"id":"a","recipeId":"r","name":"Rakott krumpli"},{"id":"b","name":"Túró, alma"}]}]"#)
        let dish = w.days[0].meals[0], tip = w.days[0].meals[1]
        #expect(pkmCanSwap(dish, allowed: 0, past: false))
        #expect(!pkmCanSwap(dish, allowed: 5, past: true))
        #expect(pkmCanSwap(tip, allowed: 5, past: false))
        #expect(!pkmCanSwap(tip, allowed: 0, past: false))
    }

    // MARK: the shopping list

    /// What the re-fit made unnecessary does not count.
    @Test func theBasketCountsOnlyWhatIsStillNeeded() throws {
        var l = try JSONDecoder().decode(EvadShoppingList.self, from: Data(#"{"id":"l","weekStart":"2026-12-21"}"#.utf8))
        l.items = [EvadShoppingItem(id: "1", name: "Alma", amountText: "1 kg", shelf: "zoldseg", checked: true),
                   EvadShoppingItem(id: "2", name: "Rizs", amountText: "500 g", shelf: "kamra"),
                   EvadShoppingItem(id: "3", name: "Lazac", amountText: nil, shelf: "hus", checked: true, removed: true)]
        let b = pkmBasket(l)
        #expect(b.done == 1 && b.all == 2)
        #expect(pkmBasketLine(done: 1, all: 2) == "1 tétel van még hátra.")
        #expect(pkmBasketLine(done: 2, all: 2) == "Minden a kosárban van.")
        #expect(pkmBasketLine(done: 0, all: 0) == "A lista most üres.")
    }

    /// The dish an item is for is hidden behind the head's button, but always said.
    @Test func anItemSaysWhatItIsFor() {
        let i = EvadShoppingItem(id: "1", name: "Csirkemell", amountText: "600 g", shelf: "hus", forRecipes: ["Csirkés rizstál"], changed: true)
        #expect(PKMListRow.spoken(i) == "Csirkemell, 600 g, változott, ehhez kell: Csirkés rizstál")
    }

    @Test func aStapleJoinsOnceAndNamed() {
        #expect(pkmStaple("  tojás ", in: ["Kávé"]) == "tojás")
        #expect(pkmStaple("KÁVÉ", in: ["Kávé"]) == nil)
        #expect(pkmStaple("   ", in: []) == nil)
        #expect(pkmStaple(String(repeating: "a", count: 81), in: []) == nil)
    }
}
