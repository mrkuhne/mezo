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
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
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
}
