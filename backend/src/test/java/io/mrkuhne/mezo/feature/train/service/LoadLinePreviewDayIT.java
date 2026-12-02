package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.ProgressionSignal;
import io.mrkuhne.mezo.api.dto.TodayExercise;
import io.mrkuhne.mezo.feature.train.HypertrophyDriveGate;
import io.mrkuhne.mezo.feature.train.config.HypertrophyProperties;
import io.mrkuhne.mezo.feature.train.config.TrainStyleProperties;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.json.WeekProposalLineJson;
import io.mrkuhne.mezo.feature.train.repository.MesoWeekProposalRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;

/**
 * The weekly review's load lines of an exercise planned on two days (per-day records spec §5.7): each day's
 * line equals what that day's {@code getToday} prescribes, read from that day's own history. Generated through
 * {@code getToday}, as in production; the failure tests call {@link LoadLinePreview} directly.
 */
@ExtendWith(OutputCaptureExtension.class)
class LoadLinePreviewDayIT extends AbstractIntegrationTest {

    private static final List<String> NO_DELOAD = List.of("MEV", "MEV", "MAV", "MAV", "MRV", "Deload");

    @Autowired WorkoutService workoutService;
    @Autowired LoadLinePreview preview;
    @Autowired TemplatePlan templatePlan;
    @Autowired SetRecommendationService setRecommendationService;
    @Autowired ExerciseHistoryResolver historyResolver;
    @Autowired WorkoutSessionRepository workoutSessionRepository;
    @Autowired ExerciseStyler exerciseStyler;
    @Autowired HypertrophyProperties hypertrophyProps;
    @Autowired TrainStyleProperties styleProps;
    @Autowired ObjectProvider<HypertrophyDriveGate> hypertrophyGate;
    @Autowired TrainPopulator train;
    @Autowired DatabasePopulator databasePopulator;
    @Autowired MesoWeekProposalRepository proposalRepository;

    private UUID owner;
    private MesocycleEntity meso;
    private WorkoutSessionEntity monday;
    private WorkoutSessionEntity thursday;
    private ExerciseEntity mondayRow;
    private ExerciseEntity thursdayRow;

    @BeforeEach
    void setUp() {
        owner = databasePopulator.populateUser("load-line-day@test.local");
        meso = train.activeMesoStartedWeeksAgo(owner, 1, 6, NO_DELOAD); // in its week 2
        monday = train.createWorkoutSession(owner, meso.getId(), "Hét", "gym", 0, "active");
        thursday = train.createWorkoutSession(owner, meso.getId(), "Csü", "gym", 2, "active");
        mondayRow = row(monday); // 6–8 reps, target reserve 0
        thursdayRow = row(thursday);
    }

    @Test
    void lineMatchesTheNextWorkout() {
        done(monday, mondayRow, 7, "80");
        done(thursday, thursdayRow, 5, "70"); // same range and trained last: the shared reference of both days

        TodayExercise mondayToday = today(monday);
        TodayExercise thursdayToday = today(thursday);

        assertThat(lines()).hasSize(2);
        assertMatches(line(mondayRow), mondayToday, "80");
        assertMatches(line(thursdayRow), thursdayToday, "70");
    }

    @Test
    void firstOnDayMakesNoLine() {
        done(monday, mondayRow, 7, "80");

        TodayExercise thursdayToday = today(thursday);

        assertThat(thursdayToday.getRecordBaseline().getSource()).isEqualTo("FIRST_ON_DAY");
        assertThat(thursdayToday.getProgression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.HOLD);
        assertThat(lines()).extracting(WeekProposalLineJson::exerciseId).containsExactly(mondayRow.getId());
    }

    @Test
    void convertedFirstOnDayMakesNoLine() {
        thursdayRow.setRepMin(12);
        thursdayRow.setRepMax(15);
        thursdayRow = train.save(thursdayRow);
        done(monday, mondayRow, 7, "80");

        TodayExercise thursdayToday = today(thursday);

        assertThat(thursdayToday.getRecordBaseline().getSource()).isEqualTo("FIRST_ON_DAY");
        assertThat(thursdayToday.getProgression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.HOLD);
        assertThat(thursdayToday.getProgression().getTargetWeightKg()).isLessThan(new BigDecimal("80"));
        assertThat(lines()).extracting(WeekProposalLineJson::exerciseId).containsExactly(mondayRow.getId());
    }

    /** One row without its template day and one that can't be prescribed: each loses only its own line. */
    @Test
    void oneBadRowLosesOnlyItsOwnLine(CapturedOutput output) {
        done(monday, mondayRow, 7, "80");
        done(thursday, thursdayRow, 5, "70");
        ExerciseEntity orphan = row(thursday);
        ExerciseEntity unprescribable = row(thursday);
        List<TemplatePlan.Row> plan = new ArrayList<>(templatePlan.rows(owner, meso.getId()));
        plan.stream().map(TemplatePlan.Row::exercise).forEach(e -> {
            if (e.getId().equals(orphan.getId())) {
                e.setWorkoutSessionId(UUID.randomUUID());
            } else if (e.getId().equals(unprescribable.getId())) {
                e.setWorkingSets(null);
            }
        });

        List<WeekProposalLineJson> lines = preview.lines(owner, meso, 2, plan, false);

        assertThat(plan).hasSize(4);
        assertThat(lines).extracting(WeekProposalLineJson::exerciseId)
            .containsExactlyInAnyOrder(mondayRow.getId(), thursdayRow.getId());
        assertThat(output).contains("load preview failed for exercise " + orphan.getId())
            .contains("load preview failed for exercise " + unprescribable.getId());
    }

    @Test
    void failedLoadMakesNoLinesAndIsLogged(CapturedOutput output) {
        done(monday, mondayRow, 7, "80");
        List<TemplatePlan.Row> plan = templatePlan.rows(owner, meso.getId());
        assertThat(preview.lines(owner, meso, 2, plan, false)).isNotEmpty();
        assertThat(output).doesNotContain("no weight/rep lines");

        assertThat(previewWithFailingLoad().lines(owner, meso, 2, plan, false)).isEmpty();

        assertThat(output).contains("load preview failed for run " + meso.getId() + " week 2: no weight/rep lines")
            .contains("history load failed on purpose");
    }

    // ── fixtures ──────────────────────────────────────────────────────────────────────────────

    private ExerciseEntity row(WorkoutSessionEntity day) {
        ExerciseEntity e = train.createExercise(owner, day.getId(), "Evezés", "back-mid", "compound");
        e.setWorkingSets(3);
        return train.save(e);
    }

    /** A completed instance of {@code day}: three sets at the top of 6–8 with 2 in reserve. */
    private void done(WorkoutSessionEntity day, ExerciseEntity ex, int daysAgo, String kg) {
        WorkoutSessionEntity instance = train.createWorkoutInstance(owner, day,
            LocalDate.now().minusDays(daysAgo), "completed");
        for (int s = 0; s < 3; s++) {
            train.createLoggedSet(owner, ex.getId(), instance.getId(), s, kg, 8, 2);
        }
    }

    /** The real preview with a history load that always fails. */
    private LoadLinePreview previewWithFailingLoad() {
        SlotHistoryResolver failing = new SlotHistoryResolver(null, null, null, null) {
            @Override
            public Map<UUID, SlotHistory> load(UUID createdBy, List<Slot> slots) {
                throw new IllegalStateException("history load failed on purpose");
            }
        };
        return new LoadLinePreview(setRecommendationService, historyResolver, failing, workoutSessionRepository,
            exerciseStyler, hypertrophyProps, styleProps, hypertrophyGate);
    }

    private TodayExercise today(WorkoutSessionEntity day) {
        List<TodayExercise> exercises = workoutService.getToday(owner, day.getId()).getExercises();
        assertThat(exercises).hasSize(1);
        return exercises.get(0);
    }

    private List<WeekProposalLineJson> lines() {
        return proposalRepository.findWeekly(owner, meso.getId(), 2).orElseThrow().getLines().stream()
            .filter(l -> !"sets".equals(l.kind())).toList();
    }

    private WeekProposalLineJson line(ExerciseEntity row) {
        return lines().stream().filter(l -> l.exerciseId().equals(row.getId())).findFirst().orElseThrow();
    }

    private static void assertMatches(WeekProposalLineJson line, TodayExercise today, String fromKg) {
        assertThat(today.getLastWeek().getWeightKg()).isEqualByComparingTo(fromKg);
        assertThat(today.getProgression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.WEIGHT);
        assertThat(line.kind()).isEqualTo("weight");
        assertThat(line.fromKg()).isEqualByComparingTo(fromKg);
        assertThat(line.toKg()).isEqualByComparingTo(today.getProgression().getTargetWeightKg())
            .isGreaterThan(line.fromKg());
    }
}
