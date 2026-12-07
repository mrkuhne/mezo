package io.mrkuhne.mezo.feature.meal.kaja;

import static org.assertj.core.api.Assertions.assertThat;

import tools.jackson.databind.JsonNode;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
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
        ResponseEntity<String> res = exchangeForResponse(HttpMethod.GET, "/api/fuel/kaja/" + date, null,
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
