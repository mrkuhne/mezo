package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.GymExerciseInput;
import io.mrkuhne.mezo.api.dto.MesoDayInput;
import io.mrkuhne.mezo.api.dto.MesoPlanEvaluateRequest;
import io.mrkuhne.mezo.api.dto.MesoPlanEvaluation;
import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.MuscleEvaluation;
import io.mrkuhne.mezo.api.dto.DayEvaluation;
import io.mrkuhne.mezo.api.dto.PlannedChallenge;
import io.mrkuhne.mezo.api.dto.PlannedTechnique;
import io.mrkuhne.mezo.api.dto.TrainingStyle;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.fixture.AbBlock;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * The plan evaluator on two alternating weeks (spec 2026-12-30 §3, mezo-r36n9.593): the muscles, days and budget are of
 * the week the screen shows, the path is the whole block's, and a run answers for its current week.
 */
class MesoPlanEvaluateAbIT extends ApiIntegrationTest {

    private static final UUID CHEST = UUID.fromString("00000000-0000-4000-8000-0000000000d1");
    private static final UUID LEGS = UUID.fromString("00000000-0000-4000-8000-0000000000d2");

    @Autowired private ExerciseCatalogRepository catalogRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private JdbcTemplate jdbcTemplate;

    @Test
    void aDraftIsMeasuredForTheAskedWeek() {
        MesoPlanEvaluation a = evaluate(null);
        MesoPlanEvaluation b = evaluate("B");

        assertThat(sets(a, "chest")).isEqualTo(6);   // Monday and Friday
        assertThat(sets(b, "chest")).isEqualTo(3);
        assertThat(sets(b, "quad")).isEqualTo(4);
        assertThat(a.getDays()).extracting(DayEvaluation::getDayIndex).containsExactly(0, 1);
        assertThat(b.getDays()).extracting(DayEvaluation::getDayIndex).containsExactly(2, 3);
        // the budget is the fullest of the asked week's turns
        assertThat(a.getBudget().getUsedSets()).isEqualTo(total(a, 3)).isGreaterThan(total(a, 1));
        assertThat(b.getBudget().getUsedSets()).isEqualTo(total(b, 4));

        // the path is the block's: every week with its own workouts, whichever week he looks at
        assertThat(a.getPath()).isEqualTo(b.getPath());
        assertThat(a.getPath().get(0).getMuscles()).containsEntry("chest", 6);
        assertThat(a.getPath().get(1).getMuscles()).containsEntry("chest", 3).containsEntry("quad", 4);
        // and so are the techniques: named on every day the exercise comes that week
        assertThat(a.getPath().get(0).getChallenges()).extracting(PlannedChallenge::getDayIndex).containsExactly(0, 1);
        assertThat(a.getPath().get(1).getChallenges()).extracting(PlannedChallenge::getDayIndex).containsExactly(2, 3);
        assertThat(a.getRecommendations()).extracting(r -> r.getDayIndex()).containsExactly(0, 1, 2, 3);
    }

    @Test
    void aRunAnswersForItsCurrentWeek() {
        MesocycleResponse run = startedWeeksAgo(1);   // week 2 = B
        jdbcTemplate.update("update mesocycle set training_style = 'balanced', techniques_enabled = true where id = ?",
            run.getId());
        jdbcTemplate.update("update exercise set technique = 'partials', technique_source = 'owner' where name = ?",
            "Húzódzkodás");

        MesoPlanEvaluation e = getForBody("/api/train/mesocycles/" + run.getId() + "/evaluation", ownerAuthHeaders(),
            HttpStatus.OK, MesoPlanEvaluation.class);

        assertThat(sets(e, "back")).isEqualTo(3);        // A once in week B
        assertThat(sets(e, "shoulder")).isEqualTo(6);    // B twice
        assertThat(e.getDays()).extracting(DayEvaluation::getDayIndex).allMatch(d -> d >= 7);
        assertThat(e.getPath().get(1).getTechniques()).extracting(PlannedTechnique::getDayIndex).containsExactly(9);
        assertThat(e.getPath().get(2).getTechniques()).extracting(PlannedTechnique::getDayIndex).containsExactly(0, 4);
    }

    private MesoPlanEvaluation evaluate(String week) {
        List<MesoPlanEvaluateRequest.PhaseCurveEnum> curve = List.of(MesoPlanEvaluateRequest.PhaseCurveEnum.MEV,
            MesoPlanEvaluateRequest.PhaseCurveEnum.MEV, MesoPlanEvaluateRequest.PhaseCurveEnum.MRV,
            MesoPlanEvaluateRequest.PhaseCurveEnum.MRV, MesoPlanEvaluateRequest.PhaseCurveEnum.DELOAD);
        return postForBody("/api/train/meso-plans/evaluate", MesoPlanEvaluateRequest.builder().weeks(5)
            .trainingStyle(TrainingStyle.BALANCED).techniquesEnabled(true).phaseCurve(curve).weekVariant(week)
            .days(List.of(chest("Hét", "A"), chest("Pén", "A"), legs("Hét", "B"), chest("Sze", "B"))).build(),
            ownerAuthHeaders(), HttpStatus.OK, MesoPlanEvaluation.class);
    }

    private MesoDayInput chest(String label, String week) {
        return MesoDayInput.builder().day(label).type("Mell").weekVariant(week).workoutKey(CHEST)
            .exercises(List.of(exercise("Pec Deck", "chest-mid", "pec-deck", 3))).build();
    }

    private MesoDayInput legs(String label, String week) {
        return MesoDayInput.builder().day(label).type("Láb").weekVariant(week).workoutKey(LEGS)
            .exercises(List.of(exercise("Leg Extension", "quad", "leg-extension", 4))).build();
    }

    private GymExerciseInput exercise(String name, String muscle, String slug, int sets) {
        return GymExerciseInput.builder().name(name).muscle(muscle).warmupSets(0).workingSets(sets).repMin(10).repMax(15)
            .targetRIR(1).type(GymExerciseInput.TypeEnum.ISOLATION)
            .catalogId(catalogRepository.findBySlug(slug).orElseThrow().getId()).build();
    }

    private static int sets(MesoPlanEvaluation e, String muscle) {
        return e.getMuscles().stream().filter(m -> muscle.equals(m.getMuscle())).findFirst()
            .map(MuscleEvaluation::getWeeklySets).orElse(0);
    }

    private static int total(MesoPlanEvaluation e, int week) {
        return e.getPath().get(week - 1).getTotal();
    }

    private MesocycleResponse startedWeeksAgo(int weeksAgo) {
        databasePopulator.populateUser(ownerProperties.ownerEmail());
        MesoTemplateResponse t = postForBody("/api/train/meso-templates", AbBlock.template(7), ownerAuthHeaders(),
            HttpStatus.OK, MesoTemplateResponse.class);
        return postForBody("/api/train/meso-templates/" + t.getId() + "/start", MesoTemplateStartRequest.builder()
            .startDate(AbBlock.thisMonday().minusWeeks(weeksAgo)).status(MesoTemplateStartRequest.StatusEnum.ACTIVE)
            .build(), ownerAuthHeaders(), HttpStatus.OK, MesocycleResponse.class);
    }
}
