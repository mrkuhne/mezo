package io.mrkuhne.mezo.feature.meal.kaja;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

import io.mrkuhne.mezo.feature.meal.service.kaja.KajaContributorEngine;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput.Line;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput.Meal;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaProperties;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaResult;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaResult.Contributor;
import java.time.LocalTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Step 2 contributors 19–24 (plan Task 10): veg-fruit, wholegrain, omega-3, micros, processed meat, fried. */
class KajaMicroContributorsTest {

    private static final KajaProperties PROPS = new KajaProperties(0.40,
        Map.of("fiber", 14, "veg-fruit", 10, "wholegrain", 5, "omega3", 5, "micros", 12),
        Map.of("processed-meat", 8, "fried", 6),
        25, 4, List.of("vegetables", "fruits", "grains", "legumes", "nuts_seeds"));
    private static final KajaContributorEngine ENGINE = new KajaContributorEngine(PROPS);
    private static final UUID M1 = UUID.randomUUID();

    private static Map<String, Double> targets() {
        Map<String, Double> t = new HashMap<>(Map.of("kcal", 2000.0, "fiber", 30.0));
        t.putAll(Map.of("potassium", 3500.0, "magnesium", 350.0, "calcium", 950.0, "iron", 11.0, "zinc", 14.0,
            "vitc", 110.0, "vitd", 15.0, "b12", 4.0, "folate", 330.0));
        return t;
    }

    private static Line line(double kcal, double grams, Map<String, Double> micros, Set<String> tags) {
        return new Line(M1, kcal, 30, 50, 10, 5.0, 5.0, 1.0, 2.0, (short) 1, null, grams, micros, tags);
    }

    private static KajaResult score(List<Line> lines, Integer omega3Days) {
        double kcal = lines.stream().mapToDouble(Line::kcal).sum();
        Meal m = new Meal(M1, LocalTime.NOON, kcal, 30, 50, 10, 5, 5);
        return ENGINE.score(new KajaDayInput(lines, List.of(m), targets(), null, List.of(), null, 0, List.of(), null,
            null, null, omega3Days));
    }

    private static Contributor c(KajaResult r, String key) {
        return r.contributors().stream().filter(x -> x.key().equals(key)).findFirst().orElse(null);
    }

    @Test
    void microsMetCountsOnlyKnown() {
        // potassium, vitc met; iron known but short; the other six unknown → 2 of 3 known met, not 2 of 9
        Map<String, Double> m = Map.of("potassium", 3600.0, "vitc", 120.0, "iron", 4.0);
        KajaResult r = score(List.of(line(1600, 800, m, Set.of())), null);
        Contributor micros = c(r, "micros");
        assertThat(micros).isNotNull();
        assertThat(micros.points() / micros.max()).isCloseTo(2.0 / 3, within(1e-6));
    }

    @Test
    void microsHiddenWhenNothingKnown() {
        KajaResult r = score(List.of(line(1600, 800, null, null)), null);
        assertThat(c(r, "micros")).isNull();
        assertThat(c(r, "veg-fruit")).isNull();
    }

    @Test
    void vegFruitFivePortionsFull() {
        KajaResult r = score(List.of(line(600, 400, Map.of(), Set.of("veg")), line(1000, 300, Map.of(), Set.of())),
            null);
        Contributor v = c(r, "veg-fruit");
        assertThat(v.points()).isCloseTo(v.max(), within(1e-6)); // 400 g / 80 g = 5 portions
        KajaResult half = score(List.of(line(600, 200, Map.of(), Set.of("fruit")), line(1000, 300, Map.of(), Set.of())),
            null);
        Contributor h = c(half, "veg-fruit");
        assertThat(h.points() / h.max()).isCloseTo(0.5, within(1e-6));
    }

    @Test
    void omega3LooksBackThreeDays() {
        assertThat(c(score(List.of(line(1600, 500, Map.of(), Set.of())), 1), "omega3").points()).isPositive();
        assertThat(c(score(List.of(line(1600, 500, Map.of(), Set.of())), 0), "omega3").points()).isZero();
        assertThat(c(score(List.of(line(1600, 500, Map.of(), Set.of())), null), "omega3")).isNull();
    }

    @Test
    void processedMeatTagCosts() {
        KajaResult r = score(List.of(line(400, 50, Map.of(), Set.of("processed_meat")),
            line(1200, 500, Map.of(), Set.of())), null);
        Contributor pm = c(r, "processed-meat");
        assertThat(pm.sign()).isNegative();
        assertThat(pm.points()).isCloseTo(8, within(1e-6)); // 50 g of processed meat = the whole cap
        assertThat(c(score(List.of(line(1600, 500, Map.of(), Set.of())), null), "processed-meat").points()).isZero();
    }

    @Test
    void friedTwoItemsFullCost() {
        KajaResult r = score(List.of(line(500, 150, Map.of(), Set.of("fried")), line(500, 100, Map.of(), Set.of("fried")),
            line(600, 300, Map.of(), Set.of())), null);
        assertThat(c(r, "fried").points()).isCloseTo(6, within(1e-6));
    }
}
