package io.mrkuhne.mezo.feature.meal.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.meal.service.FoodAliasService.AliasHit;
import io.mrkuhne.mezo.feature.meal.service.MealHabits.HabitStat;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.Confidence;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.MatchResult;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.ShelfRef;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.AmountSource;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.RecognizedItem;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.service.PantryMatcher;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class MealLineMatcherTest {

    private final List<PantryCatalogEntity> catalog = new ArrayList<>();
    private final List<ShelfRef> shelf = new ArrayList<>();
    private final Map<UUID, HabitStat> habits = new HashMap<>();

    /** A catalog food that is also on the shelf, logged {@code logs} times (3 in the slot). */
    private UUID food(String name, String brand, int logs) {
        PantryCatalogEntity c = new PantryCatalogEntity();
        c.setId(UUID.randomUUID());
        c.setKind("food");
        c.setName(name);
        c.setBrand(brand);
        catalog.add(c);
        UUID shelfId = UUID.randomUUID();
        shelf.add(new ShelfRef(shelfId, c.getId(), name));
        if (logs > 0) {
            habits.put(shelfId, new HabitStat(logs, Instant.now(), Math.min(logs, 3)));
        }
        return shelfId;
    }

    private static RecognizedItem said(String name, String... terms) {
        return new RecognizedItem(name, List.of(terms), new BigDecimal("100"), "g", AmountSource.ESTIMATED,
            null, null, null, null, null, null, null, null);
    }

    private MatchResult run(RecognizedItem item, List<AliasHit> aliases) {
        Set<UUID> shelfCatalogIds = new java.util.HashSet<>();
        shelf.forEach(s -> shelfCatalogIds.add(s.catalogId()));
        PantryMatcher matcher = PantryMatcher.of(catalog, shelfCatalogIds);
        return MealLineMatcher.match(item, aliases, MealLineMatcher.shortlist(matcher, item), habits, List.of(), shelf);
    }

    @Test
    void generic_alma_picksHabitualIdared() {
        UUID idared = food("Idared alma", null, 10);
        food("Almaecet", null, 1);
        food("Sertés comb", null, 4);

        MatchResult r = run(said("alma"), List.of());

        assertThat(r.confidence()).isEqualTo(Confidence.HIGH);
        assertThat(r.pick().pantryItemId()).isEqualTo(idared);
        assertThat(r.alternatives()).isEmpty();
    }

    @Test
    void kenyer_twoBreads_isLowWithAlternatives() {
        // "kenyér" only matches a word that BEGINS with it (PantryMatcher's prefix rule), so the head-last
        // compound "Rozskenyér" is not a lexical hit — the catalog names bread "Kenyér, rozs".
        UUID rye = food("Kenyér rozs", null, 8);
        food("Kenyér fehér", null, 5);
        food("Kenyér magvas", null, 1);

        MatchResult r = run(said("kenyér"), List.of());

        assertThat(r.confidence()).isEqualTo(Confidence.LOW);
        assertThat(r.pick().pantryItemId()).isEqualTo(rye);
        assertThat(r.alternatives()).hasSize(3);
        assertThat(r.alternatives().get(2).isEstimate()).isTrue();
    }

    @Test
    void alias_beatsLexical() {
        food("Rozskenyér", null, 8);
        UUID chosen = food("Magvas kenyér", null, 0);

        MatchResult r = run(said("kenyér"), List.of(new AliasHit(chosen, null, 3, Instant.now())));

        assertThat(r.confidence()).isEqualTo(Confidence.HIGH);
        assertThat(r.pick().pantryItemId()).isEqualTo(chosen);
    }

    @Test
    void brandWordFromPackaging_matchesPaldy() {
        UUID paldy = food("Proteinmüzli", "Paldy", 0);
        food("Zabpehely", null, 6);

        MatchResult r = run(said("fehérje reggeli", "protein müzli", "Paldy"), List.of());

        assertThat(r.pick()).isNotNull();
        assertThat(r.pick().pantryItemId()).isEqualTo(paldy);
        assertThat(r.confidence()).isNotEqualTo(Confidence.NONE);
    }

    @Test
    void nothingClose_isNone() {
        food("Zabpehely", null, 6);

        MatchResult r = run(said("lángos"), List.of());

        assertThat(r.confidence()).isEqualTo(Confidence.NONE);
        assertThat(r.pick()).isNull();
    }

    @Test
    void tieBreak_isDeterministic() {
        // Same score, same logs, same name length: only the final id tie-break can decide — in any catalog order.
        UUID a = food("Kenyér A", null, 3);
        UUID b = food("Kenyér B", null, 3);
        UUID first = run(said("kenyér"), List.of()).pick().pantryItemId();
        for (int i = 0; i < 6; i++) {
            java.util.Collections.shuffle(catalog, new java.util.Random(i));
            java.util.Collections.shuffle(shelf, new java.util.Random(i + 100));
            assertThat(run(said("kenyér"), List.of()).pick().pantryItemId()).isEqualTo(first);
        }
        assertThat(first).isIn(a, b);
    }
}
