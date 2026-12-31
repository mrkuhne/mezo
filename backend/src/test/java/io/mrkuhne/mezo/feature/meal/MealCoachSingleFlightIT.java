package io.mrkuhne.mezo.feature.meal;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.api.dto.MealCoachVerdict;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.meal.service.MealCoachLlm;
import io.mrkuhne.mezo.feature.meal.service.MealCoachService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/**
 * mezo-r36n9.486: a second request for a meal whose verdict is being generated joins that call
 * instead of starting its own. Production saw 2.2 coach calls per meal, seconds apart: the eager
 * after-save call was still running when the phone's read asked again.
 */
class MealCoachSingleFlightIT extends AbstractIntegrationTest {

    @MockitoBean private MealCoachLlm llm;
    @Autowired private MealCoachService service;
    @Autowired private MealPopulator mealPopulator;
    @Autowired private PantryItemPopulator pantryItemPopulator;
    @Autowired private MealRepository mealRepository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private WeightLogPopulator weightLogPopulator;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private OwnerProperties ownerProperties;

    @Test
    void testGenerateForMeal_shouldCallTheLlmOnce_whenASecondRequestArrivesWhileTheFirstRuns() throws Exception {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        LocalDate today = LocalDate.now();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Zabpehely", today.plusMonths(6));
        MealEntity meal = mealPopulator.createScoredMeal(owner, item, today, "Zabkása",
            today.atTime(7, 0).toInstant(ZoneOffset.UTC));
        CountDownLatch entered = new CountDownLatch(1);
        CountDownLatch release = new CountDownLatch(1);
        when(llm.complete(anyString(), anyString())).thenAnswer(call -> {
            entered.countDown();
            release.await(10, TimeUnit.SECONDS);
            return """
                {"meals":[{"mealId":"%s","tagline":"Jó reggeli","summary":"Rendben volt.","improve":[]}]}"""
                .formatted(meal.getId());
        });

        CompletableFuture<List<MealCoachVerdict>> first =
            CompletableFuture.supplyAsync(() -> service.generateForMeal(owner, meal.getId()));
        assertThat(entered.await(10, TimeUnit.SECONDS)).isTrue();
        CompletableFuture<List<MealCoachVerdict>> second =
            CompletableFuture.supplyAsync(() -> service.generateForMeal(owner, meal.getId()));
        Thread.sleep(500);   // the second request is now waiting on the first one's call
        release.countDown();

        assertThat(first.get(20, TimeUnit.SECONDS)).extracting(MealCoachVerdict::getTagline).containsExactly("Jó reggeli");
        assertThat(second.get(20, TimeUnit.SECONDS)).extracting(MealCoachVerdict::getTagline).containsExactly("Jó reggeli");
        verify(llm, times(1)).complete(anyString(), anyString());
        assertThat(mealRepository.findById(meal.getId()).orElseThrow().getBreakdown().tagline()).isEqualTo("Jó reggeli");
    }

    /** One coach call held open until {@link #release}, answering {@code first}; later calls answer {@code second}. */
    private CountDownLatch holdTheFirstCall(MealEntity meal, String first, String second, CountDownLatch release) {
        CountDownLatch entered = new CountDownLatch(1);
        AtomicInteger calls = new AtomicInteger();
        when(llm.complete(anyString(), anyString())).thenAnswer(call -> {
            boolean isFirst = calls.getAndIncrement() == 0;
            if (isFirst) {
                entered.countDown();
                release.await(15, TimeUnit.SECONDS);
            }
            return """
                {"meals":[{"mealId":"%s","tagline":"%s","summary":"Szöveg.","improve":[]}]}"""
                .formatted(meal.getId(), isFirst ? first : second);
        });
        return entered;
    }

    private MealEntity porridge(UUID owner) {
        LocalDate today = LocalDate.now();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Zabpehely", today.plusMonths(6));
        return mealPopulator.createScoredMeal(owner, item, today, "Zabkása",
            today.atTime(7, 0).toInstant(ZoneOffset.UTC));
    }

    private String storedTagline(MealEntity meal) {
        return mealRepository.findById(meal.getId()).orElseThrow().getBreakdown().tagline();
    }

    /** mezo-r36n9.585: a verdict about the plate as it was must not land on the corrected plate. */
    @Test
    void editDuringGenerationDropsTheOldVerdict() throws Exception {
        UUID owner = userPopulator.createUser().getId();
        MealEntity meal = porridge(owner);
        CountDownLatch release = new CountDownLatch(1);
        CountDownLatch entered = holdTheFirstCall(meal, "Régi tányér", "Új tányér", release);

        CompletableFuture<List<MealCoachVerdict>> first =
            CompletableFuture.supplyAsync(() -> service.generateForMeal(owner, meal.getId()));
        assertThat(entered.await(10, TimeUnit.SECONDS)).isTrue();
        jdbcTemplate.update("update meal_item set amount = 320 where meal_id = ?", meal.getId());
        release.countDown();

        assertThat(first.get(20, TimeUnit.SECONDS)).isEmpty();
        assertThat(storedTagline(meal)).isNull();
    }

    @Test
    void editDuringGenerationStartsANewVerdict() throws Exception {
        UUID owner = userPopulator.createUser().getId();
        MealEntity meal = porridge(owner);
        CountDownLatch release = new CountDownLatch(1);
        CountDownLatch entered = holdTheFirstCall(meal, "Régi tányér", "Új tányér", release);

        CompletableFuture<List<MealCoachVerdict>> first =
            CompletableFuture.supplyAsync(() -> service.generateForMeal(owner, meal.getId()));
        assertThat(entered.await(10, TimeUnit.SECONDS)).isTrue();
        jdbcTemplate.update("update meal_item set amount = 320 where meal_id = ?", meal.getId());
        CompletableFuture<List<MealCoachVerdict>> second =
            CompletableFuture.supplyAsync(() -> service.generateForMeal(owner, meal.getId()));
        Thread.sleep(500);   // a second request that joined the first call would still be waiting here
        release.countDown();
        first.get(20, TimeUnit.SECONDS);

        assertThat(second.get(20, TimeUnit.SECONDS)).extracting(MealCoachVerdict::getTagline).containsExactly("Új tányér");
        assertThat(storedTagline(meal)).isEqualTo("Új tányér");
    }

    /** Owner, 2026-12-14 (mezo-r36n9.486): moving the time does not make the verdict stale. */
    @Test
    void timeOnlyEditKeepsTheVerdict() throws Exception {
        UUID owner = userPopulator.createUser().getId();
        MealEntity meal = porridge(owner);
        CountDownLatch release = new CountDownLatch(1);
        CountDownLatch entered = holdTheFirstCall(meal, "Régi tányér", "Új tányér", release);

        CompletableFuture<List<MealCoachVerdict>> first =
            CompletableFuture.supplyAsync(() -> service.generateForMeal(owner, meal.getId()));
        assertThat(entered.await(10, TimeUnit.SECONDS)).isTrue();
        jdbcTemplate.update("update meal set logged_at = logged_at + interval '1 hour', title = 'Reggeli' where id = ?",
            meal.getId());
        release.countDown();

        assertThat(first.get(20, TimeUnit.SECONDS)).extracting(MealCoachVerdict::getTagline).containsExactly("Régi tányér");
        assertThat(storedTagline(meal)).isEqualTo("Régi tányér");
    }

    /** mezo-r36n9.585: an old weigh-in that arrived late (an import) is not today's weight. */
    @Test
    void importedOldWeightIsNotCurrent() {
        UUID owner = userPopulator.createUser().getId();
        MealEntity meal = porridge(owner);
        LocalDate today = LocalDate.now();
        Instant now = Instant.now();
        weightLogPopulator.createWeightLogAt(owner, today.minusDays(1), new BigDecimal("71.5"), now.minus(1, ChronoUnit.DAYS));
        weightLogPopulator.createWeightLogAt(owner, today.minusDays(20), new BigDecimal("93.5"), now);
        when(llm.complete(anyString(), anyString())).thenReturn("{\"meals\":[]}");

        service.generateForMeal(owner, meal.getId());

        ArgumentCaptor<String> prompt = ArgumentCaptor.forClass(String.class);
        verify(llm).complete(anyString(), prompt.capture());
        assertThat(prompt.getValue()).contains("testsúly 71.5 kg").doesNotContain("93.5");
    }
}
