package io.mrkuhne.mezo.feature.meal.kaja;

import static org.assertj.core.api.Assertions.assertThat;

import tools.jackson.databind.JsonNode;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpMethod;
import org.springframework.http.ResponseEntity;

class KajaDayApiIT extends ApiIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 12, 2); // a Wednesday in winter (+01:00 in Budapest)

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private PantryItemPopulator pantryPopulator;
    @Autowired private WaterLogPopulator waterPopulator;
    @Autowired private SleepLogPopulator sleepPopulator;

    private UUID ownerId() {
        return databasePopulator.populateUser(ownerProperties.ownerEmail());
    }

    private void postMeal(PantryItemEntity food, String slot, String loggedAt, int grams) {
        ResponseEntity<String> res = exchangeForResponse(HttpMethod.POST, "/api/meal",
            Map.of("slot", slot, "loggedAt", loggedAt, "items",
                List.of(Map.of("source", "pantry", "pantryItemId", food.getId().toString(), "amount", grams,
                    "unit", "g"))), ownerAuthHeaders());
        assertThat(res.getStatusCode().value()).as(res.getBody()).isEqualTo(201);
    }

    private JsonNode day(LocalDate date) throws Exception {
        return day("/api/fuel/kaja/" + date);
    }

    private JsonNode day(String path) throws Exception {
        ResponseEntity<String> res = exchangeForResponse(HttpMethod.GET, path, null,
            ownerAuthHeaders());
        assertThat(res.getStatusCode().value()).as(res.getBody()).isEqualTo(200);
        return objectMapper.readTree(res.getBody());
    }

    @Test
    void testGetKajaDay_shouldScoreTheDay_whenThreeMealsAndWaterAreLogged() throws Exception {
        UUID owner = ownerId();
        PantryItemEntity food = pantryPopulator.createFood(owner, "Csirkemell", DAY.plusMonths(1));
        postMeal(food, "breakfast", DAY + "T08:00:00+01:00", 500);
        postMeal(food, "lunch", DAY + "T13:00:00+01:00", 600);
        postMeal(food, "dinner", DAY + "T19:00:00+01:00", 600);
        waterPopulator.createWaterLog(owner, DAY, 1500);

        JsonNode d = day(DAY);
        assertThat(d.get("locked").asBoolean()).isFalse();
        assertThat(d.get("score").isInt()).isTrue();
        assertThat(d.get("meals")).hasSize(3);
        assertThat(d.get("week")).hasSize(7);
        assertThat(d.get("week").get(0).get("date").asText()).isEqualTo("2026-11-30");
        assertThat(d.get("energy").get("eatenKcal").asInt()).isEqualTo(1870);
        List<Double> points = new ArrayList<>();
        d.get("contributors").forEach(c -> points.add(c.get("points").asDouble()));
        assertThat(points).isNotEmpty().isSortedAccordingTo((a, b) -> Double.compare(b, a));
        List<String> keys = new ArrayList<>();
        d.get("goals").forEach(g -> keys.add(g.get("key").asText()));
        assertThat(keys).contains("kcal", "fiber", "water", "creatine", "salt");
        d.get("goals").forEach(g -> {
            if (g.get("key").asText().equals("water")) {
                assertThat(g.get("value").asInt()).isEqualTo(1500);
            }
        });
    }

    /** Step 2: micro goals come from the food composition table; a day it cannot match says „nincs adat”. */
    @Test
    void testGetKajaDay_shouldFillMicroGoalsFromTheCompositionTable() throws Exception {
        UUID owner = ownerId();
        PantryItemEntity chicken = pantryPopulator.createFood(owner, "Csirkemell", DAY.plusMonths(1));
        postMeal(chicken, "lunch", DAY + "T13:00:00+01:00", 1200);
        PantryItemEntity odd = pantryPopulator.createFood(owner, "Zxqv különlegesség", DAY.plusMonths(1));
        postMeal(odd, "lunch", DAY.plusDays(1) + "T13:00:00+01:00", 1200);

        JsonNode known = day(DAY);
        JsonNode potassium = goal(known, "potassium");
        assertThat(potassium.get("group").asText()).isEqualTo("TARGET");
        assertThat(potassium.get("unit").asText()).isEqualTo("mg");
        assertThat(potassium.get("value").asInt()).isEqualTo(3072); // 1200 g × 256 mg / 100 g
        assertThat(contributorKeys(known)).contains("micros", "veg-fruit", "processed-meat");

        JsonNode unknown = day(DAY.plusDays(1));
        assertThat(goal(unknown, "potassium").get("value").isNull()).isTrue();
        // review I-1: a pantry category alone is no tag knowledge — no zero for veg-fruit / wholegrain
        assertThat(contributorKeys(unknown)).doesNotContain("micros", "veg-fruit", "wholegrain", "processed-meat");
    }

    private static JsonNode goal(JsonNode day, String key) {
        for (JsonNode g : day.get("goals")) {
            if (g.get("key").asText().equals(key)) {
                return g;
            }
        }
        throw new AssertionError("no goal " + key);
    }

    private static List<String> contributorKeys(JsonNode day) {
        List<String> keys = new ArrayList<>();
        day.get("contributors").forEach(c -> keys.add(c.get("key").asText()));
        return keys;
    }

    /** Final review I-1: the week strip's ring for a day is that day's own score, history inputs included. */
    @Test
    void testGetKajaDay_weekRingEqualsTheDaysOwnScore_whenLateEatingApplies() throws Exception {
        UUID owner = ownerId();
        for (int i = 1; i <= 6; i++) {
            sleepPopulator.createTrackerSleepLog(owner, DAY.minusDays(i), "22:00", "06:00", new BigDecimal("8.0"), 4,
                null, null, null, null, null, null, null, "manual", null, null);
        }
        PantryItemEntity food = pantryPopulator.createFood(owner, "Csirkemell", DAY.plusMonths(1));
        postMeal(food, "breakfast", DAY + "T08:00:00+01:00", 300);
        postMeal(food, "dinner", DAY + "T21:30:00+01:00", 900);

        int own = day(DAY).get("score").asInt();
        JsonNode next = day(DAY.plusDays(1));
        JsonNode ring = null;
        for (JsonNode w : next.get("week")) {
            if (w.get("date").asText().equals(DAY.toString())) {
                ring = w;
            }
        }
        assertThat(ring).isNotNull();
        assertThat(ring.get("score").asInt()).isEqualTo(own);
    }

    /** Final review I-3: score-only callers (Ma, Napló) skip the week strip. */
    @Test
    void testGetKajaDay_shouldSkipTheWeek_whenWeekFalse() throws Exception {
        UUID owner = ownerId();
        PantryItemEntity food = pantryPopulator.createFood(owner, "Csirkemell", DAY.plusMonths(1));
        postMeal(food, "lunch", DAY + "T13:00:00+01:00", 900);

        JsonNode d = day("/api/fuel/kaja/" + DAY + "?week=false");
        assertThat(d.get("week")).isEmpty();
        assertThat(d.get("score").asInt()).isEqualTo(day(DAY).get("score").asInt());
    }

    @Test
    void testGetKajaDay_shouldPlaceLateMealOnItsLocalDay_whenLoggedAt2350PlusOne() throws Exception {
        UUID owner = ownerId();
        PantryItemEntity food = pantryPopulator.createFood(owner, "Túró", DAY.plusMonths(1));
        postMeal(food, "snack", DAY + "T23:50:00+01:00", 200);

        assertThat(day(DAY).get("meals")).hasSize(1);
        assertThat(day(DAY.plusDays(1)).get("meals")).isEmpty();
        JsonNode locked = day(DAY);
        assertThat(locked.get("locked").asBoolean()).isTrue();
        assertThat(locked.get("score").isNull()).isTrue();
        assertThat(locked.get("kcalToUnlock").asInt()).isPositive();
    }

    @Test
    void testSetKajaGoal_shouldShowOwnTarget_andResetToAutomatic() throws Exception {
        ownerId();
        ResponseEntity<String> put = exchangeForResponse(HttpMethod.PUT, "/api/fuel/kaja/goals/kcal?date=" + DAY,
            Map.of("value", 2400), ownerAuthHeaders());
        assertThat(put.getStatusCode().value()).as(put.getBody()).isEqualTo(200);
        assertThat(objectMapper.readTree(put.getBody()).get("own").asBoolean()).isTrue();

        JsonNode kcal = null;
        for (JsonNode g : day(DAY).get("goals")) {
            if (g.get("key").asText().equals("kcal")) kcal = g;
        }
        assertThat(kcal.get("own").asBoolean()).isTrue();
        assertThat(kcal.get("target").asInt()).isEqualTo(2400);

        java.util.HashMap<String, Object> reset = new java.util.HashMap<>();
        reset.put("value", null);
        ResponseEntity<String> back = exchangeForResponse(HttpMethod.PUT, "/api/fuel/kaja/goals/kcal?date=" + DAY,
            reset, ownerAuthHeaders());
        assertThat(objectMapper.readTree(back.getBody()).get("own").asBoolean()).isFalse();
    }

    @Test
    void testSetKajaGoal_shouldReject_whenKeyUnknown() {
        ownerId();
        ResponseEntity<String> res = exchangeForResponse(HttpMethod.PUT, "/api/fuel/kaja/goals/vodka",
            Map.of("value", 1), ownerAuthHeaders());
        assertThat(res.getStatusCode().value()).isEqualTo(400);
    }

    @Test
    void testGetKajaDay_shouldNeverShowAnotherUsersMeals() throws Exception {
        ownerId();
        UUID stranger = databasePopulator.populateUser("stranger@test.local");
        PantryItemEntity food = pantryPopulator.createFood(stranger, "Idegen", DAY.plusMonths(1));
        mealPopulator().createPantryMeal(stranger, food, DAY);

        JsonNode d = day(DAY);
        assertThat(d.get("meals")).isEmpty();
        assertThat(d.get("energy").get("eatenKcal").asInt()).isZero();
    }

    @Autowired private io.mrkuhne.mezo.support.populator.MealPopulator mealPopulatorBean;

    private io.mrkuhne.mezo.support.populator.MealPopulator mealPopulator() {
        return mealPopulatorBean;
    }
}
