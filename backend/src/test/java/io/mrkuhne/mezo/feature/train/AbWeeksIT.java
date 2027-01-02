package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.GymExercise;
import io.mrkuhne.mezo.api.dto.MesoDay;
import io.mrkuhne.mezo.api.dto.MesoDayInput;
import io.mrkuhne.mezo.api.dto.MesoRerunResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesoTemplateUpsertRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.UpdateMesocyclePlanRequest;
import io.mrkuhne.mezo.api.dto.UpdateMesocycleWeeksRequest;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.train.repository.TrainingYearBlockRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.fixture.AbBlock;
import io.mrkuhne.mezo.support.populator.TrainingYearPlanPopulator;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;

/** A block that alternates two weeks: how it is stored, started and lengthened (mezo-r36n9.593, spec §3, §6). */
class AbWeeksIT extends ApiIntegrationTest {

    private static final String TEMPLATES = "/api/train/meso-templates";
    private static final String MESOCYCLES = "/api/train/mesocycles";

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private TrainingYearPlanPopulator yearPlans;
    @Autowired private TrainingYearBlockRepository yearBlocks;
    @Autowired private JdbcTemplate jdbc;

    private HttpHeaders auth;
    private UUID owner;

    @BeforeEach
    void signIn() {
        owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        auth = ownerAuthHeaders();
    }

    // ── the template ─────────────────────────────────────────────────────────────

    @Test
    void theTemplateKeepsTheWeekAndTheWorkoutOfEveryDay() {
        MesoTemplateResponse created = save(AbBlock.template(7));

        MesoTemplateResponse read = getForList(TEMPLATES, auth, HttpStatus.OK, MesoTemplateResponse.class).get(0);
        assertThat(read.getId()).isEqualTo(created.getId());
        assertThat(read.getDays()).hasSize(14);
        assertThat(read.getDays()).extracting(MesoDay::getWeekVariant)
            .containsExactly("A", "A", "A", "A", "A", "A", "A", "B", "B", "B", "B", "B", "B", "B");
        assertThat(read.getDays().subList(0, 6)).extracting(MesoDay::getWorkoutKey).containsExactly(
            AbBlock.KEY_A, AbBlock.KEY_ARM1, AbBlock.KEY_B, AbBlock.KEY_ARM2, AbBlock.KEY_A, null);
        assertThat(read.getDays().get(7).getWorkoutKey()).isEqualTo(AbBlock.KEY_B);
    }

    @Test
    void theServerWritesTheClimbByRoundsWhateverThePhoneSent() {
        assertThat(phases(save(AbBlock.template(7))))
            .containsExactly("MEV", "MEV", "MAV", "MAV", "MRV", "MRV", "Deload");
    }

    @Test
    void aOneWeekTemplateStaysExactlyAsItWas() {
        List<MesoDayInput> days = List.of(oneWeekDay("Hét", AbBlock.Workout.A), oneWeekDay("Csü", AbBlock.Workout.B));
        MesoTemplateResponse t = save(AbBlock.template(8, days));

        assertThat(phases(t)).containsExactly("MEV", "MAV", "MAV", "MAV", "MAV", "MAV", "MAV", "Deload");
        assertThat(t.getDays()).allSatisfy(d -> {
            assertThat(d.getWeekVariant()).isNull();
            assertThat(d.getWorkoutKey()).as("a key means nothing without the two weeks").isNull();
        });
    }

    @Test
    void aWorkoutWithoutAKeyGetsOne() {
        List<MesoDayInput> days = AbBlock.days();
        days.set(1, day(days.get(1)).workoutKey(null).build());
        assertThat(save(AbBlock.template(7, days)).getDays().get(1).getWorkoutKey()).isNotNull();
    }

    @Test
    void brokenWeeksAreRefused() {
        List<MesoDayInput> half = AbBlock.days();
        half.set(3, day(half.get(3)).weekVariant(null).build());
        refused(AbBlock.template(7, half), "TRAIN_WEEK_VARIANT_INVALID");

        refused(AbBlock.template(7, AbBlock.days().subList(0, 7)), "TRAIN_WEEK_VARIANT_INVALID");

        List<MesoDayInput> twice = AbBlock.days();
        twice.set(1, day(twice.get(1)).day("Hét").build());
        refused(AbBlock.template(7, twice), "TRAIN_WEEK_VARIANT_INVALID");

        List<MesoDayInput> parted = AbBlock.days();
        parted.set(4, day(parted.get(4)).exercises(AbBlock.Workout.B.exercises()).build());
        refused(AbBlock.template(7, parted), "TRAIN_WEEK_VARIANT_INVALID");
    }

    /** An app from before the two weeks reads a template's fourteen days and would save them back without their weeks. */
    @Test
    void anOlderAppCannotFlattenTheTwoWeeks() {
        MesoTemplateResponse t = save(AbBlock.template(7));
        List<MesoDayInput> flat = AbBlock.days();
        flat.forEach(d -> d.weekVariant(null).workoutKey(null));

        assertHasRequestError(putForBody(TEMPLATES + "/" + t.getId(), AbBlock.template(7, flat), auth,
            HttpStatus.BAD_REQUEST, String.class), "TRAIN_WEEK_VARIANT_INVALID");

        assertThat(putForBody(TEMPLATES + "/" + t.getId(), AbBlock.template(7, flat.subList(0, 7)), auth, HttpStatus.OK,
            MesoTemplateResponse.class).getDays()).as("switched off: one week's days").hasSize(7);
    }

    @Test
    void onlyFullRoundsFit() {
        refused(AbBlock.template(8), "TRAIN_MESO_ROUNDS_INVALID");
        refused(AbBlock.template(3), "TRAIN_MESO_ROUNDS_INVALID");
        save(AbBlock.template(9));
    }

    // ── the run ──────────────────────────────────────────────────────────────────

    @Test
    void theRunHoldsTheSameWeeksUnderItsOwnKeys() {
        MesocycleResponse run = start(save(AbBlock.template(7)), AbBlock.thisMonday(), HttpStatus.OK, MesocycleResponse.class);

        assertThat(run.getDays()).hasSize(14);
        assertThat(run.getDays()).extracting(MesoDay::getWeekVariant).startsWith("A").endsWith("B").doesNotContainNull();
        Map<UUID, UUID> own = new HashMap<>();
        List<UUID> planned = AbBlock.days().stream().map(MesoDayInput::getWorkoutKey).toList();
        for (int d = 0; d < 14; d++) {
            UUID mine = run.getDays().get(d).getWorkoutKey();
            if (planned.get(d) == null) {
                assertThat(mine).as("a rest day").isNull();
            } else {
                assertThat(own.computeIfAbsent(planned.get(d), k -> mine)).isEqualTo(mine);
                assertThat(mine).as("a run never shares a key with its template").isNotEqualTo(planned.get(d));
            }
        }
        assertThat(own.values()).doesNotHaveDuplicates().hasSize(4);
    }

    /** A template saved before the label followed the weeks (mezo-r36n9.623) starts with the right count. */
    @Test
    void aRunSaysHowManyWorkoutsItsWeeksHold() {
        MesoTemplateResponse template = save(AbBlock.template(7, AbBlock.fridayOffInB()));
        jdbc.update("update meso_template set split = 'Teljes test + kar · 5×/hét' where id = ?", template.getId());

        MesocycleResponse run = start(template, AbBlock.thisMonday(), HttpStatus.OK, MesocycleResponse.class);

        assertThat(run.getSplit()).isEqualTo("Teljes test + kar · A héten 5×, B héten 4×");
    }

    @Test
    void itStartsOnAMondayOnly() {
        String body = start(save(AbBlock.template(7)), AbBlock.thisMonday().plusDays(1), HttpStatus.BAD_REQUEST, String.class);
        assertHasRequestError(body, "TRAIN_WEEK_VARIANT_MONDAY");
    }

    @Test
    void savingTheRunAsATemplateAndStartingItAgainKeepBothWeeks() {
        MesocycleResponse run = start(save(AbBlock.template(7)), AbBlock.thisMonday().minusWeeks(2), HttpStatus.OK,
            MesocycleResponse.class);

        MesoRerunResponse saved = postForBody(MESOCYCLES + "/" + run.getId() + "/save-to-template", null, auth, HttpStatus.OK,
            MesoRerunResponse.class);
        MesoTemplateResponse template = getForList(TEMPLATES, auth, HttpStatus.OK, MesoTemplateResponse.class).stream()
            .filter(t -> t.getId().equals(saved.getTemplateId())).findFirst().orElseThrow();
        assertThat(template.getDays()).extracting(MesoDay::getWeekVariant).doesNotContainNull();
        assertThat(template.getDays().get(0).getWorkoutKey()).isEqualTo(template.getDays().get(4).getWorkoutKey());

        MesocycleResponse again = postForBody(MESOCYCLES + "/" + run.getId() + "/restart",
            Map.of("updateTemplate", false), auth, HttpStatus.OK, MesocycleResponse.class);
        assertThat(again.getStartDate().getDayOfWeek()).as("an A–B block starts on a Monday").isEqualTo(DayOfWeek.MONDAY);
        assertThat(again.getStartDate()).isAfterOrEqualTo(LocalDate.now(java.time.ZoneId.of("Europe/Budapest")));
        assertThat(again.getDays()).extracting(MesoDay::getWeekVariant).doesNotContainNull();
    }

    // ── the length ───────────────────────────────────────────────────────────────

    @Test
    void theLengthChangesByWholeRounds() {
        MesocycleResponse run = startedWeeksAgo(2, 7);

        MesocycleResponse longer = weeks(run, 9, null, HttpStatus.OK, MesocycleResponse.class);
        assertThat(longer.getEndDate()).isEqualTo(run.getStartDate().plusWeeks(9));
        assertThat(curve(longer)).containsExactly("MEV", "MEV", "MAV", "MAV", "MAV", "MAV", "MRV", "MRV", "Deload");

        MesocycleResponse shorter = weeks(run, 5, null, HttpStatus.OK, MesocycleResponse.class);
        assertThat(curve(shorter)).as("the round under way keeps its phase").containsExactly("MEV", "MEV", "MAV", "MAV", "Deload");

        assertHasRequestError(weeks(run, 8, 8, HttpStatus.UNPROCESSABLE_CONTENT, String.class), "TRAIN_MESO_ROUNDS_INVALID");
    }

    @Test
    void theLightWeekIsAlwaysTheLastOne() {
        MesocycleResponse run = startedWeeksAgo(1, 7);
        assertHasRequestError(weeks(run, 7, 4, HttpStatus.UNPROCESSABLE_CONTENT, String.class), "TRAIN_MESO_ROUNDS_INVALID");
        assertThat(curve(weeks(run, 7, 7, HttpStatus.OK, MesocycleResponse.class))).endsWith("Deload");
    }

    @Test
    void inTheLightWeekTheLengthIsClosed() {
        MesocycleResponse run = startedWeeksAgo(6, 7);
        assertHasRequestError(weeks(run, 9, null, HttpStatus.UNPROCESSABLE_CONTENT, String.class), "TRAIN_MESO_ROUNDS_INVALID");
    }

    @Test
    void aOneWeekBlockStillStopsAtEight() {
        MesoTemplateResponse t = save(AbBlock.template(7, List.of(oneWeekDay("Hét", AbBlock.Workout.A))));
        MesocycleResponse run = start(t, AbBlock.thisMonday(), HttpStatus.OK, MesocycleResponse.class);
        assertHasRequestError(weeks(run, 9, 9, HttpStatus.UNPROCESSABLE_CONTENT, String.class), "TRAIN_MESO_WEEKS_INVALID");
    }

    @Test
    void nineWeeksReachTheYearPlansBlockToo() {
        MesocycleResponse run = startedWeeksAgo(1, 7);
        UUID block = yearPlans.runningBlock(owner, run.getId(), run.getStartDate(), 7);

        weeks(run, 9, null, HttpStatus.OK, MesocycleResponse.class);

        assertThat(yearBlocks.findById(block).orElseThrow().getWeeks()).isEqualTo(9);
    }

    // ── a planned run's whole plan ───────────────────────────────────────────────

    @Test
    void aPlannedRunTakesTwoWeeksAndGivesThemBack() {
        LocalDate tuesday = AbBlock.thisMonday().plusWeeks(1).plusDays(1);
        MesocycleResponse run = planned(tuesday);

        MesocycleResponse two = plan(run, 7, AbBlock.days(), HttpStatus.OK, MesocycleResponse.class);

        assertThat(two.getId()).isEqualTo(run.getId());
        assertThat(two.getStartDate()).as("the weeks are calendar weeks").isEqualTo(tuesday.plusDays(6));
        assertThat(two.getWeeks()).isEqualTo(7);
        assertThat(two.getEndDate()).isEqualTo(two.getStartDate().plusWeeks(7));
        assertThat(curve(two)).containsExactly("MEV", "MEV", "MAV", "MAV", "MRV", "MRV", "Deload");
        assertThat(two.getDays()).hasSize(14);
        assertThat(two.getDays()).extracting(MesoDay::getWeekVariant).startsWith("A").endsWith("B").doesNotContainNull();
        assertThat(two.getDays().get(0).getWorkoutKey()).isNotNull().isEqualTo(two.getDays().get(4).getWorkoutKey());
        assertThat(two.getDays().get(0).getExercises()).hasSize(2);

        MesocycleResponse one = plan(run, 8, oneWeek(), HttpStatus.OK, MesocycleResponse.class);

        assertThat(one.getDays()).hasSize(2).allSatisfy(d -> {
            assertThat(d.getWeekVariant()).isNull();
            assertThat(d.getWorkoutKey()).isNull();
        });
        assertThat(one.getWeeks()).isEqualTo(8);
        assertThat(curve(one)).containsExactly("MEV", "MAV", "MAV", "MAV", "MAV", "MAV", "MAV", "Deload");
        assertThat(one.getStartDate()).isEqualTo(two.getStartDate());
    }

    @Test
    void aPlanThatDoesNotHoldChangesNothing() {
        MesocycleResponse run = planned(AbBlock.thisMonday().plusWeeks(1));

        assertHasRequestError(plan(run, 8, AbBlock.days(), HttpStatus.BAD_REQUEST, String.class), "TRAIN_MESO_ROUNDS_INVALID");
        assertHasRequestError(plan(run, 7, AbBlock.days().subList(0, 7), HttpStatus.BAD_REQUEST, String.class),
            "TRAIN_WEEK_VARIANT_INVALID");
        assertHasRequestError(plan(run, 9, oneWeek(), HttpStatus.UNPROCESSABLE_CONTENT, String.class),
            "TRAIN_MESO_WEEKS_INVALID");

        MesocycleResponse read = getForList(MESOCYCLES, auth, HttpStatus.OK, MesocycleResponse.class).get(0);
        assertThat(read.getDays()).extracting(MesoDay::getId)
            .containsExactlyElementsOf(run.getDays().stream().map(MesoDay::getId).toList());
        assertThat(read.getWeeks()).isEqualTo(8);
    }

    @Test
    void aStartedRunKeepsItsKindOfWeek() {
        MesocycleResponse run = startedWeeksAgo(0, 7);
        assertHasRequestError(plan(run, 8, oneWeek(), HttpStatus.CONFLICT, String.class), "TRAIN_RUN_NOT_EDITABLE");
    }

    @Test
    void aLongerPlanDoesNotReachTheNextPlannedRun() {
        MesocycleResponse run = planned(AbBlock.thisMonday().plusWeeks(1));
        start(save(AbBlock.template(8, oneWeek())), AbBlock.thisMonday().plusWeeks(9), PLANNED, HttpStatus.OK, MesocycleResponse.class);

        assertHasRequestError(plan(run, 9, AbBlock.days(), HttpStatus.CONFLICT, String.class), "TRAIN_MESO_WEEKS_OVERLAP");
        plan(run, 7, AbBlock.days(), HttpStatus.OK, MesocycleResponse.class);
    }

    // ── helpers ──────────────────────────────────────────────────────────────────

    private static final MesoTemplateStartRequest.StatusEnum PLANNED = MesoTemplateStartRequest.StatusEnum.PLANNED;

    private static List<MesoDayInput> oneWeek() {
        return List.of(oneWeekDay("Hét", AbBlock.Workout.A), oneWeekDay("Csü", AbBlock.Workout.B));
    }

    private MesocycleResponse planned(LocalDate on) {
        return start(save(AbBlock.template(8, oneWeek())), on, PLANNED, HttpStatus.OK, MesocycleResponse.class);
    }

    private <T> T plan(MesocycleResponse run, int weeks, List<MesoDayInput> days, HttpStatus expect, Class<T> type) {
        return putForBody(MESOCYCLES + "/" + run.getId() + "/plan", UpdateMesocyclePlanRequest.builder().weeks(weeks)
            .phaseCurve(AbBlock.template(weeks).getPhaseCurve().stream()
                .map(p -> UpdateMesocyclePlanRequest.PhaseCurveEnum.fromValue(p.getValue())).toList())
            .days(days).build(), auth, expect, type);
    }

    private MesocycleResponse startedWeeksAgo(int weeksAgo, int weeks) {
        return start(save(AbBlock.template(weeks)), AbBlock.thisMonday().minusWeeks(weeksAgo), HttpStatus.OK,
            MesocycleResponse.class);
    }

    private MesoTemplateResponse save(MesoTemplateUpsertRequest req) {
        return postForBody(TEMPLATES, req, auth, HttpStatus.OK, MesoTemplateResponse.class);
    }

    private void refused(MesoTemplateUpsertRequest req, String code) {
        assertHasRequestError(postForBody(TEMPLATES, req, auth, HttpStatus.BAD_REQUEST, String.class), code);
    }

    private <T> T start(MesoTemplateResponse t, LocalDate on, HttpStatus expect, Class<T> type) {
        return start(t, on, MesoTemplateStartRequest.StatusEnum.ACTIVE, expect, type);
    }

    private <T> T start(MesoTemplateResponse t, LocalDate on, MesoTemplateStartRequest.StatusEnum status, HttpStatus expect,
                        Class<T> type) {
        return postForBody(TEMPLATES + "/" + t.getId() + "/start",
            MesoTemplateStartRequest.builder().startDate(on).status(status).build(), auth, expect, type);
    }

    private <T> T weeks(MesocycleResponse run, int weeks, Integer light, HttpStatus expect, Class<T> type) {
        return putForBody(MESOCYCLES + "/" + run.getId() + "/weeks",
            UpdateMesocycleWeeksRequest.builder().weeks(weeks).lightWeek(light).build(), auth, expect, type);
    }

    private static List<String> phases(MesoTemplateResponse t) {
        return t.getPhaseCurve().stream().map(MesoTemplateResponse.PhaseCurveEnum::getValue).toList();
    }

    private static List<String> curve(MesocycleResponse r) {
        return r.getPhaseCurve().stream().map(p -> p.getValue()).toList();
    }

    private static MesoDayInput oneWeekDay(String label, AbBlock.Workout w) {
        return MesoDayInput.builder().day(label).type(w.title).muscle("").workoutKey(w.key).exercises(w.exercises()).build();
    }

    private static MesoDayInput.MesoDayInputBuilder day(MesoDayInput d) {
        return MesoDayInput.builder().day(d.getDay()).type(d.getType()).muscle(d.getMuscle()).weekVariant(d.getWeekVariant())
            .workoutKey(d.getWorkoutKey()).exercises(d.getExercises() == null ? null : new ArrayList<>(d.getExercises()));
    }
}
