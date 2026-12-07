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
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class KajaContributorEngineTest {

    private static final KajaProperties PROPS = new KajaProperties(0.40,
        Map.of("fiber", 14, "plants", 10, "legumes", 5, "unprocessed", 14, "protein", 14, "protein-spread", 8,
            "post-workout", 6, "macro-balance", 12, "water", 9, "regularity", 8),
        Map.of("sugar", 10, "salt", 8, "satfat", 8, "upf", 12, "glucose-spike", 8, "late-eating", 6, "alcohol", 8,
            "sensitivity", 10),
        25, 4, List.of("vegetables", "fruits", "grains", "legumes", "nuts_seeds"));
    private static final KajaContributorEngine ENGINE = new KajaContributorEngine(PROPS);

    private static final Map<String, Double> TARGETS = Map.of("kcal", 2600.0, "protein", 160.0, "carbs", 300.0,
        "fat", 85.0, "fiber", 35.0, "water", 2500.0, "sugar", 65.0, "salt", 5.0, "satfat", 29.0);

    private static final UUID M1 = UUID.randomUUID(), M2 = UUID.randomUUID(), M3 = UUID.randomUUID();

    /** A full-coverage pantry line: every fact known, a category, NOVA 1. */
    private static Line line(UUID meal, double kcal, double p, double c, double f, double fiber, double salt,
                             String category) {
        return new Line(meal, kcal, p, c, f, fiber, 5.0, salt, 3.0, (short) 1, category);
    }

    private static Line estimate(UUID meal, double kcal, double p, double c, double f) {
        return new Line(meal, kcal, p, c, f, null, null, null, null, null, null);
    }

    private static Meal meal(UUID id, String time, List<Line> lines) {
        double kcal = 0, p = 0, c = 0, f = 0, fiber = 0, sugar = 0;
        for (Line l : lines) {
            if (!l.mealId().equals(id)) continue;
            kcal += l.kcal(); p += l.p(); c += l.c(); f += l.f();
            fiber += l.fiberG() == null ? 0 : l.fiberG(); sugar += l.sugarG() == null ? 0 : l.sugarG();
        }
        return new Meal(id, LocalTime.parse(time), kcal, p, c, f, sugar, fiber);
    }

    private static KajaDayInput day(List<Line> lines, Integer waterMl, List<LocalTime> workoutEnds,
                                    LocalTime bedtime, Boolean alcohol) {
        List<Meal> meals = new ArrayList<>();
        for (UUID id : List.of(M1, M2, M3)) {
            if (lines.stream().anyMatch(l -> l.mealId().equals(id))) {
                meals.add(meal(id, id == M1 ? "08:00" : id == M2 ? "13:00" : "19:00", lines));
            }
        }
        return new KajaDayInput(lines, meals, TARGETS, waterMl, workoutEnds, bedtime, 3, List.of(), null, alcohol,
            null);
    }

    private static List<Line> fullDay() {
        return List.of(
            line(M1, 600, 40, 70, 15, 8, 0.5, "grains"),
            line(M2, 800, 50, 90, 25, 12, 1.5, "vegetables"),
            line(M3, 800, 55, 80, 30, 10, 1.5, "legumes"));
    }

    private static Contributor c(KajaResult r, String key) {
        return r.contributors().stream().filter(x -> x.key().equals(key)).findFirst().orElse(null);
    }

    @Test
    void lockedBelowFortyPercent() {
        List<Line> lines = List.of(line(M1, 1000, 50, 100, 30, 8, 1, "grains"));
        KajaResult r = ENGINE.score(day(lines, 1500, List.of(), null, null));
        assertThat(r.locked()).isTrue();
        assertThat(r.kcalToUnlock()).isEqualTo(40);
        assertThat(r.score()).isNull();
    }

    @Test
    void estimateOnlyDayHidesPlantsAndLegumes() {
        List<Line> lines = List.of(estimate(M1, 700, 40, 80, 20), estimate(M2, 900, 50, 90, 30),
            estimate(M3, 600, 40, 50, 25));
        KajaResult r = ENGINE.score(day(lines, 2000, List.of(), null, null));
        assertThat(r.locked()).isFalse();
        assertThat(r.score()).isNotNull();
        assertThat(c(r, "plants")).isNull();
        assertThat(c(r, "legumes")).isNull();
        assertThat(c(r, "fiber")).isNull();
        assertThat(c(r, "unprocessed")).isNull();
        assertThat(c(r, "protein")).isNotNull();
    }

    @Test
    void noWearableHidesPostWorkoutAndLateEating() {
        KajaResult r = ENGINE.score(day(fullDay(), 2000, List.of(), null, null));
        assertThat(c(r, "post-workout")).isNull();
        assertThat(c(r, "late-eating")).isNull();
        KajaResult trained = ENGINE.score(day(fullDay(), 2000, List.of(LocalTime.parse("18:00")),
            LocalTime.parse("21:30"), null));
        assertThat(c(trained, "post-workout").points()).isGreaterThan(0);
        assertThat(c(trained, "late-eating")).isNotNull();
        assertThat(c(trained, "late-eating").points()).isEqualTo(6.0); // 800 kcal at 19:00, bed 21:30
    }

    @Test
    void missingPositiveIsRenormalisedNotZero() {
        // Water unknown: the score equals the same day scored with the water weight removed from the table.
        KajaResult noWater = ENGINE.score(day(fullDay(), null, List.of(), null, null));
        Map<String, Integer> pos = new java.util.HashMap<>(PROPS.positive());
        pos.remove("water");
        KajaContributorEngine withoutWater = new KajaContributorEngine(new KajaProperties(0.40, pos, PROPS.negative(),
            25, 4, PROPS.plantCategories()));
        KajaResult reference = withoutWater.score(day(fullDay(), null, List.of(), null, null));
        assertThat(c(noWater, "water")).isNull();
        assertThat(noWater.score()).isEqualTo(reference.score());
        // and a missing measure is never a penalty against a perfect water day
        KajaResult perfectWater = ENGINE.score(day(fullDay(), 2500, List.of(), null, null));
        assertThat(Math.abs(perfectWater.score() - noWater.score())).isLessThanOrEqualTo(3);
    }

    @Test
    void saltSixGramsCostsEightTenths() {
        List<Line> lines = List.of(
            line(M1, 600, 40, 70, 15, 8, 1.0, "grains"),
            line(M2, 800, 50, 90, 25, 12, 2.5, "vegetables"),
            line(M3, 800, 55, 80, 30, 10, 2.5, "legumes"));
        Contributor salt = c(ENGINE.score(day(lines, 2000, List.of(), null, null)), "salt");
        assertThat(salt.sign()).isEqualTo(-1);
        assertThat(salt.points()).isCloseTo(1.6, within(0.001));
        assertThat(salt.max()).isEqualTo(8.0);
    }

    @Test
    void highBandMealCountsSpike() {
        // 150 g carbs, 90 g sugar, no fibre, little protein → high band
        List<Line> lines = new ArrayList<>(fullDay());
        lines.set(0, new Line(M1, 700, 5, 150, 2, 0.0, 90.0, 0.2, 1.0, (short) 4, "fruits"));
        KajaResult r = ENGINE.score(day(lines, 2000, List.of(), null, null));
        Contributor spike = c(r, "glucose-spike");
        assertThat(spike.points()).isEqualTo(4.0); // 1 high meal / 2 × 8
        assertThat(spike.mealIds()).containsExactly(M1);
        assertThat(r.glucoseBands()).containsEntry(M1, "high");
    }

    @Test
    void scoreClampedToZeroAndHundred() {
        List<Line> junk = List.of(
            new Line(M1, 1200, 10, 200, 60, 0.0, 150.0, 6.0, 30.0, (short) 4, "sweets"),
            new Line(M2, 1200, 10, 200, 60, 0.0, 150.0, 6.0, 30.0, (short) 4, "sweets"));
        KajaResult bad = ENGINE.score(new KajaDayInput(junk,
            List.of(meal(M1, "21:00", junk), meal(M2, "22:00", junk)), TARGETS, 0, List.of(),
            LocalTime.parse("23:00"), 3, List.of(), null, true, 3));
        assertThat(bad.score()).isEqualTo(0);
        KajaResult good = ENGINE.score(day(fullDay(), 2500, List.of(), null, null));
        assertThat(good.score()).isBetween(0, 100);
    }

    @Test
    void contributorsCarryMealIds() {
        Contributor fiber = c(ENGINE.score(day(fullDay(), 2000, List.of(), null, null)), "fiber");
        assertThat(fiber.mealIds()).containsExactly(M2, M3, M1); // 12 g, 10 g, 8 g
        assertThat(fiber.valueText()).isEqualTo("30 g a 35 g-os célból");
    }
}
