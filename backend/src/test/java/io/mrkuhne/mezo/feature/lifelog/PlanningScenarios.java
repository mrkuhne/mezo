package io.mrkuhne.mezo.feature.lifelog;

import io.mrkuhne.mezo.api.dto.HabitSuggestRequest;
import io.mrkuhne.mezo.api.dto.LifeGoalProposeRequest;
import io.mrkuhne.mezo.api.dto.MesoPlanGenerateRequest;
import io.mrkuhne.mezo.api.dto.ResolvedSlotTime;
import io.mrkuhne.mezo.api.dto.SlotPlanBudget;
import io.mrkuhne.mezo.api.dto.SlotPlanEvaluateRequest;
import io.mrkuhne.mezo.api.dto.SlotTemplateSlot;
import io.mrkuhne.mezo.api.dto.WorkshopTurnRequest;
import io.mrkuhne.mezo.feature.companion.service.MesoReviewGenerator;
import io.mrkuhne.mezo.feature.fuel.service.PlacementEngine;
import io.mrkuhne.mezo.feature.fuel.service.SlotPlanEvaluationService;
import io.mrkuhne.mezo.feature.habit.service.HabitAiService;
import io.mrkuhne.mezo.feature.lifegoal.service.LifeGoalProposeService;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.recipe.service.RecipeWorkshopService;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.MesoWeekProposalRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.service.MesoPlanGeneratorService;
import io.mrkuhne.mezo.feature.train.service.MesocycleReportService;
import io.mrkuhne.mezo.feature.train.service.TechniqueAiRefiner;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Consumer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestComponent;

/** What makes each planning helper ask the model, for {@link PromptCaptureIT}. */
@TestComponent
public class PlanningScenarios {

    /** An answer the recipe workshop can read, planted for the fake model. */
    static final String A_BOWL = "[fake-workshop:{\"reply\":\"kész\",\"draft\":{\"name\":\"Tál\","
        + "\"category\":\"dinner\",\"servings\":1,\"steps\":[],\"lines\":[]}}]";
    /** No rule places a supplement of this name, so the model is asked. */
    static final String UNKNOWN_SUPPLEMENT = "Rejtélyes gyógynövény X";

    @Autowired private RecipeWorkshopService recipes;
    /** The engine itself: once the supplement is added, the picture is no longer the one the model was sent. */
    @Autowired private PlacementEngine placements;
    @Autowired private PantryItemPopulator pantry;
    @Autowired private SlotPlanEvaluationService mealPlans;
    @Autowired private MesoPlanGeneratorService trainingPlans;
    @Autowired private TechniqueAiRefiner techniques;
    @Autowired private WorkoutService workouts;
    @Autowired private MesoWeekProposalRepository proposals;
    @Autowired private MesoReviewGenerator blockReviews;
    @Autowired private MesocycleReportService blockReports;
    @Autowired private MesocycleRepository blocks;
    @Autowired private ExerciseCatalogRepository exercises;
    @Autowired private TrainPopulator train;
    @Autowired private HabitAiService habits;
    @Autowired private LifeGoalProposeService lifeGoals;

    Map<AiFeature, Consumer<UUID>> all() {
        Map<AiFeature, Consumer<UUID>> all = new EnumMap<>(AiFeature.class);
        all.put(AiFeature.RECIPE_WORKSHOP, o -> recipes.turn(o, new WorkshopTurnRequest().message(A_BOWL)));
        all.put(AiFeature.RECIPE_CARD, o -> recipes.preview(o, A_BOWL, null));
        all.put(AiFeature.SUPPLEMENT_PLACEMENT,
            o -> placements.place(o, pantry.createSupplement(o, UNKNOWN_SUPPLEMENT, null)));
        all.put(AiFeature.MEAL_PLAN_CHECK, o -> mealPlans.evaluate(o, mealPlan()));
        all.put(AiFeature.TRAINING_PLAN, o -> trainingPlans.generate(o, MesoPlanGenerateRequest.builder()
            .daysOfWeek(Set.of("Hét", "Kedd", "Csü", "Pén")).weeks(6).split("ul2").sessionMinutesTarget(120).build()));
        all.put(AiFeature.TRAINING_TECHNIQUE, this::refineAWeek);
        all.put(AiFeature.TRAINING_REVIEW, o -> {
            MesocycleEntity block = train.activeMesoStartedWeeksAgo(o, 1, 2, 2, List.of("MEV", "MAV"));
            blockReports.computeAndStore(block);
            blockReviews.generate(o, block.getId());
        });
        all.put(AiFeature.HABIT_SUGGESTION, o -> habits.suggest(o, HabitSuggestRequest.builder().build()));
        all.put(AiFeature.LIFE_GOAL_SUGGESTION, o -> lifeGoals.propose(o,
            LifeGoalProposeRequest.builder().title("Kockahas").whyText("hogy jól érezzem magam").build()));
        return all;
    }

    private void refineAWeek(UUID owner) {
        MesocycleEntity block = train.activeMesoStartedWeeksAgo(owner, 2, 6,
            List.of("MEV", "MEV", "MAV", "MAV", "MRV", "Deload"));
        block.setMusclePriorities(Map.of("chest", "emphasize"));
        block.setTrainingStyle("balanced");
        block.setTechniquesEnabled(true);
        block.setWeeklyReviewMode("manual");
        blocks.saveAndFlush(block);
        WorkoutSessionEntity day = train.createWorkoutSession(owner, block.getId(), "Hét", "gym", 0, "active");
        exercise(owner, day, "Pec Deck", 0, "pec-deck");
        exercise(owner, day, "Cable Fly", 1, "cable-fly");
        workouts.getToday(owner, null); // opening the week makes its proposal
        techniques.refine(owner, proposals.findWeekly(owner, block.getId(), 3).orElseThrow().getId());
    }

    private void exercise(UUID owner, WorkoutSessionEntity day, String name, int order, String slug) {
        ExerciseEntity e = train.createExercise(owner, day.getId(), name, order, "chest-mid", "isolation",
            exercises.findBySlug(slug).orElseThrow().getId());
        e.setWorkingSets(3);
        train.save(e);
    }

    private static SlotPlanEvaluateRequest mealPlan() {
        SlotTemplateSlot breakfast = SlotTemplateSlot.builder().label("Reggeli").slotKind("breakfast").role("standard")
            .anchorType("wake").budgetPct(40).build();
        SlotTemplateSlot dinner = SlotTemplateSlot.builder().label("Vacsora").slotKind("dinner").role("standard")
            .anchorType("fixed").time("19:00").budgetPct(60).build();
        return SlotPlanEvaluateRequest.builder().dayType("training_am").slots(List.of(breakfast, dinner))
            .resolvedTimes(List.of(ResolvedSlotTime.builder().label("Reggeli").time("07:30").build(),
                ResolvedSlotTime.builder().label("Vacsora").time("19:00").build()))
            .budget(SlotPlanBudget.builder().kcal(2400).p(180).c(260).f(70).build()).balanceKcal(300)
            .blocks(List.of()).build();
    }
}
