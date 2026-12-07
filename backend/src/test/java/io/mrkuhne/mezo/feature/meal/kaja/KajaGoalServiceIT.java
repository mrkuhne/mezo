package io.mrkuhne.mezo.feature.meal.kaja;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.goal.engine.service.DietPreferences;
import io.mrkuhne.mezo.feature.goal.engine.service.DietPreferencesPort;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaGoal;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaGoalService;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;

@Transactional
class KajaGoalServiceIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 10);

    @Autowired private KajaGoalService service;
    @Autowired private FuelDayService fuelDayService;
    @Autowired private DietPreferencesPort dietPreferences;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private GoalPopulator goalPopulator;

    private UUID owner;

    @BeforeEach
    void setUp() {
        owner = databasePopulator.populateUser("kaja-goal@test.local");
    }

    private static KajaGoal goal(List<KajaGoal> goals, String key) {
        return goals.stream().filter(g -> g.key().equals(key)).findFirst().orElseThrow();
    }

    @Test
    void testGoals_shouldMirrorDayTargetsAndDietSettings_whenNoOverride() {
        DailyTargets t = fuelDayService.dailyTargets(owner, DAY);
        DietPreferences prefs = dietPreferences.resolve(owner);
        List<KajaGoal> goals = service.goals(owner, DAY);

        assertThat(goals).extracting(KajaGoal::key)
            .containsExactly("kcal", "protein", "carbs", "fat", "fiber", "water", "creatine", "sugar", "salt",
                "satfat", "potassium", "magnesium", "calcium", "iron", "zinc", "vitc", "vitd", "b12", "folate");
        assertThat(goal(goals, "creatine").target()).isEqualByComparingTo("20");
        assertThat(goal(goals, "creatine").group()).isEqualTo(KajaGoal.Group.TARGET);
        assertThat(goal(goals, "kcal").target()).isEqualByComparingTo(BigDecimal.valueOf(t.kcal()));
        assertThat(goal(goals, "protein").target()).isEqualByComparingTo(BigDecimal.valueOf(t.p()));
        assertThat(goal(goals, "carbs").target()).isEqualByComparingTo(BigDecimal.valueOf(t.c()));
        assertThat(goal(goals, "fat").target()).isEqualByComparingTo(BigDecimal.valueOf(t.f()));
        assertThat(goal(goals, "fiber").target()).isEqualByComparingTo(BigDecimal.valueOf(prefs.fiberG()));
        assertThat(goal(goals, "water").target()).isEqualByComparingTo(BigDecimal.valueOf(prefs.waterMl()));
        assertThat(goal(goals, "salt").target()).isEqualByComparingTo("5");
        assertThat(goal(goals, "kcal").group()).isEqualTo(KajaGoal.Group.ENERGY);
        assertThat(goal(goals, "fiber").group()).isEqualTo(KajaGoal.Group.TARGET);
        assertThat(goal(goals, "sugar").group()).isEqualTo(KajaGoal.Group.LIMIT);
        assertThat(goals).noneMatch(KajaGoal::own);
    }

    @Test
    void testOverride_shouldSurviveTargetChange_andResetRestoresLiveValue() {
        int before = fuelDayService.dailyTargets(owner, DAY).kcal();
        service.override(owner, "kcal", new BigDecimal("2400"));

        KajaGoal kcal = goal(service.goals(owner, DAY), "kcal");
        assertThat(kcal.own()).isTrue();
        assertThat(kcal.target()).isEqualByComparingTo("2400");
        assertThat(kcal.autoTarget()).isEqualByComparingTo(BigDecimal.valueOf(before));

        // the goal engine's target moves: a goal with a different segment kcal covers the day
        goalPopulator.createGoalFull(owner, DAY.minusDays(2), DAY.plusWeeks(6),
            new GoalPrescriptionJson(null, "formula",
                List.of(new GoalPrescriptionJson.Segment(1, 6, "vágás", before + 333, 170, 300, 86,
                    null, null, null, null, null, null, null)), null, null),
            4, "06:30", "22:30");
        int after = fuelDayService.dailyTargets(owner, DAY).kcal();
        assertThat(after).isNotEqualTo(before);

        kcal = goal(service.goals(owner, DAY), "kcal");
        assertThat(kcal.target()).isEqualByComparingTo("2400");
        assertThat(kcal.autoTarget()).isEqualByComparingTo(BigDecimal.valueOf(after));

        service.override(owner, "kcal", null);
        kcal = goal(service.goals(owner, DAY), "kcal");
        assertThat(kcal.own()).isFalse();
        assertThat(kcal.target()).isEqualByComparingTo(BigDecimal.valueOf(after));
    }
}
