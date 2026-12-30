package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInSnapshotEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInSnapshotRepository;
import io.mrkuhne.mezo.feature.companion.service.BoopDayContext;
import io.mrkuhne.mezo.feature.companion.service.BoopDayContext.DayBlock;
import io.mrkuhne.mezo.feature.companion.service.BoopDayContext.DayChip;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.tools.DayTools;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.feature.wearable.entity.DailyMetricEntity;
import io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CalendarEventPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import io.mrkuhne.mezo.support.populator.WorkoutTimeOverridePopulator;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * Boop B3 (mezo-r36n9.13, spec §7.6): the deterministic "Ma" block Boop's chat carries every turn, the
 * "Boop látja" chips built from the same block, the rule-based ready questions and the two day read tools.
 */
@Transactional
@ActiveProfiles("companion-fake")
class BoopDayContextIT extends AbstractIntegrationTest {

    /** A Thursday; the owner's "now" is noon Budapest time. */
    private static final LocalDate DAY = LocalDate.of(2026, 11, 12);
    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    private static final Instant NOON = DAY.atTime(12, 0).atZone(ZONE).toInstant();
    private static final String SECRET_TITLE = "Titkos ügyféltárgyalás a Kovács Bt-vel";

    @Autowired private BoopDayContext context;
    @Autowired private DayTools dayTools;
    @Autowired private OwnerToday ownerToday;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private SleepLogPopulator sleepLogs;
    @Autowired private SleepGoalPopulator sleepGoals;
    @Autowired private DailyMetricPopulator metricPopulator;
    @Autowired private DailyMetricRepository metrics;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private CheckInSnapshotRepository snapshots;
    @Autowired private IntentionPopulator intentions;
    @Autowired private TrainPopulator train;
    @Autowired private MealPopulator meals;
    @Autowired private CalendarEventPopulator calendar;
    @Autowired private GoalPopulator goals;
    @Autowired private WorkoutTimeOverridePopulator timeOverrides;
    @Autowired private WeightLogPopulator weights;
    @Autowired private RunningPopulator running;

    // mezo-r36n9.468 (owner 2026-12-14): the recent days and the last logged values ride after „Ma”
    @Test
    void testRecent_shouldShowTheLastDaysAndLastValues_whenTodayHasNothingLogged() {
        UUID user = databasePopulator.populateUser("boop-day-recent@test.local");
        WorkoutSessionEntity template = train.createWorkoutSession(user, null, "Pull nap", "gym", 0, "planned");
        WorkoutSessionEntity gym = train.createWorkoutSession(user, null, "Pull nap", "gym", 0, "completed");
        gym.setTemplateSessionId(template.getId());
        gym.setDate(DAY.minusDays(1));
        gym.setStartedAt(at(DAY.minusDays(1), 17, 0));
        gym.setFinishedAt(at(DAY.minusDays(1), 18, 2));
        train.save(gym);
        train.createSportSession(user, DAY.minusDays(2));
        sleepLogs.createSleepLog(user, DAY.minusDays(2), "23:00", "06:30", new BigDecimal("7.5"));
        weights.createWeightLog(user, DAY.minusDays(1), new BigDecimal("82.4"));
        meals.createMealWithItems(user, DAY.minusDays(1), "dinner",
            List.of(new MealPopulator.Line("Csirke rizzsel", "650", "45", "70", "12", (short) 1)));
        checkIns.createCheckIn(user, DAY.minusDays(1), "21:00", c -> c.setEnergy(6));

        DayBlock day = context.assemble(user, DAY, NOON);
        String recent = context.renderRecent(user, day);

        assertThat(recent).contains("[Elmúlt napok — Boop látja]")
            .contains("tegnap (nov. 11.): Pull nap 62 perc")
            .contains("tegnapelőtt (nov. 10.): röplabda 18:15, 90 perc")
            .contains("nov. 9. (hétfő): nem volt")
            .contains("alvás tegnapelőtt (nov. 10.) éjjel 7ó 30p")
            .contains("súly 82,4 kg, tegnap (nov. 11.)")
            .contains("étkezés tegnap (nov. 11.): 1 étkezés, 650 kcal, fehérje 45 g")
            .contains("kitöltés tegnap (nov. 11.) 21:00 — energia 6/10");
        assertThat((context.render(day) + recent).length() / 3).isLessThan(1500);
    }

    @Test
    void testRecent_shouldLeaveOutTodaysAndStaleValues_whenTodayIsLoggedAndTheWeighInIsOld() {
        UUID user = databasePopulator.populateUser("boop-day-recent-today@test.local");
        seedRichDay(user, DAY);
        weights.createWeightLog(user, DAY.minusDays(30), new BigDecimal("85.0"));

        String recent = context.renderRecent(user, context.assemble(user, DAY, NOON));

        assertThat(recent).contains("tegnap (nov. 11.): nem volt")
            .contains("Utolsó beírt értékek (ahol ma még nincs): nincs az elmúlt 14 napból")
            .doesNotContain("85");
    }

    @Test
    void blockUnderTokenBudget() {
        UUID user = databasePopulator.populateUser("boop-day-budget@test.local");
        seedRichDay(user, DAY);

        String block = context.render(context.assemble(user, DAY, NOON));

        // Rough chars/4 estimate (the project has no tokenizer); Hungarian runs denser, so the test
        // holds the stricter chars/3 bound under the spec's 1 200-token target.
        assertThat(block.length() / 3).isLessThan(1200);
        assertThat(block).contains("[Ma — Boop látja] 2026-11-12")
            .contains("6ó 10p").contains("7ó 40p")
            .contains("HRV 38 ms (szokott 50)")
            .contains("4 210")
            .contains("pulzus 78, HRV 36 (szokott 50)")
            .contains("Ügyfélprezentáció")
            .contains("Röpi 19:00, 90 perc")
            .contains("Holnap:")
            .contains("Lefekvési cél: 23:15")
            .contains("Súlycél")
            .doesNotContain("Negyedik cél"); // goals are capped at 3 lines — the budget is structural
    }

    @Test
    void calendarTitlesNeverInBlock() {
        UUID user = databasePopulator.populateUser("boop-day-calendar@test.local");
        calendar.createEvent(user, DAY, SECRET_TITLE, at(DAY, 14, 0), at(DAY, 15, 0));
        calendar.createEvent(user, DAY, "Fogorvos Dr. Nagy", at(DAY, 16, 30), at(DAY, 17, 0));
        calendar.createEvent(user, DAY, "Reggeli stand-up", at(DAY, 9, 0), at(DAY, 9, 15)); // already over

        DayBlock day = context.assemble(user, DAY, NOON);
        String block = context.render(day);
        List<DayChip> chips = context.chips(day);

        assertThat(block).contains("még 2 esemény").contains("14:00–15:00 (60 perc)").contains("16:30–17:00 (30 perc)")
            .doesNotContain(SECRET_TITLE).doesNotContain("Fogorvos").doesNotContain("stand-up").doesNotContain("09:00");
        assertThat(chips).allSatisfy(chip -> assertThat(chip.label() + chip.value() + chip.sub())
            .doesNotContain("Titkos").doesNotContain("Fogorvos"));
    }

    @Test
    void chipsMatchBlock() {
        UUID user = databasePopulator.populateUser("boop-day-chips@test.local");
        seedRichDay(user, DAY);

        DayBlock day = context.assemble(user, DAY, NOON);
        String block = context.render(day);
        List<DayChip> chips = context.chips(day);

        assertThat(chips).extracting(DayChip::key)
            .containsExactly("sleep", "hrv", "session", "checkins", "fuel", "goal", "calendar");
        // The strip shows exactly what the model sees: every chip's value and sub is in the block.
        for (DayChip chip : chips) {
            assertThat(block).as("chip %s value", chip.key()).contains(chip.value());
            if (chip.sub() != null) {
                assertThat(block).as("chip %s sub", chip.key()).contains(chip.sub());
            }
        }
        assertThat(chips).filteredOn(c -> c.key().equals("hrv")).singleElement()
            .satisfies(c -> {
                assertThat(c.value()).isEqualTo("38");
                assertThat(c.sub()).isEqualTo("szokott 50");
            });
        assertThat(chips).filteredOn(c -> c.key().equals("session")).singleElement()
            .satisfies(c -> {
                assertThat(c.label()).isEqualTo("Röpi");
                assertThat(c.value()).isEqualTo("19:00");
                assertThat(c.sub()).isEqualTo("90 perc");
            });
    }

    @Test
    void lowHrvAsksWhyTired() {
        UUID user = databasePopulator.populateUser("boop-day-hrv@test.local");
        seedHrv(user, DAY, 50, 38);

        List<String> questions = context.questions(context.assemble(user, DAY, NOON));

        assertThat(questions).containsExactly("Miért vagyok fáradtabb, mint tegnap?");
    }

    @Test
    void lowHrvNeedsFivePercentBelowUsual() {
        UUID exactly = databasePopulator.populateUser("boop-day-hrv-5@test.local");
        seedHrv(exactly, DAY, 40, 38); // exactly 5 % below → counts
        UUID within = databasePopulator.populateUser("boop-day-hrv-2@test.local");
        seedHrv(within, DAY, 40, 39); // 2.5 % below → day-to-day noise

        assertThat(context.questions(context.assemble(exactly, DAY, NOON)))
            .containsExactly("Miért vagyok fáradtabb, mint tegnap?");
        assertThat(context.questions(context.assemble(within, DAY, NOON))).containsExactly("Hogy alakul a napom?");
    }

    @Test
    void aSkiDayIsCalledByItsName() {
        UUID user = databasePopulator.populateUser("boop-day-ski@test.local");
        var event = train.createSportEvent(user, DAY, "19:30", 90);
        event.setSport("skiing");
        event.setKind("training");

        assertThat(context.render(context.assemble(user, DAY, NOON))).contains("Edzés ma: Síelés 19:30, 90 perc");
    }

    /** mezo-r36n9.585: a planned run is a session of the day like any other. */
    @Test
    void runOnlyDayIsNoRestDay() {
        UUID user = databasePopulator.populateUser("boop-day-run@test.local");
        running.createBlockAnchored(user, DAY, 4, 1, 1, dow(DAY), "18:00");

        String block = context.render(context.assemble(user, DAY, NOON));

        assertThat(block).contains("Edzés ma: Futás (Sprint-intervallum) 18:00").doesNotContain("Edzés ma: pihenőnap");
    }

    /** A block that is over, or has not begun, plans nothing: its weekday alone is no run today. */
    @Test
    void aBlockOutsideItsWeeksPlansNoRun() {
        UUID ended = databasePopulator.populateUser("boop-day-run-ended@test.local");
        running.createBlockAnchored(ended, DAY.minusWeeks(4), 4, 4, 4, dow(DAY), "18:00");
        UUID later = databasePopulator.populateUser("boop-day-run-later@test.local");
        running.createBlockAnchored(later, DAY.plusWeeks(1), 4, 1, 1, dow(DAY), "18:00");

        assertThat(context.render(context.assemble(ended, DAY, NOON))).doesNotContain("Edzés ma: Futás");
        assertThat(context.render(context.assemble(later, DAY, NOON))).doesNotContain("Edzés ma: Futás");
    }

    @Test
    void yesterdaysRunIsListed() {
        UUID user = databasePopulator.populateUser("boop-day-ran@test.local");
        var block = running.createBlock(user, "Futóblokk", "archived");
        running.createRunLog(user, block.getId(), 1, "tue-sprint", DAY.minusDays(1), 6, 8, null, null, 30);

        assertThat(context.renderRecent(user, context.assemble(user, DAY, NOON)))
            .contains("tegnap (nov. 11.): futás, 30 perc, intenzitás 8/10");
    }

    @Test
    void datedSportEventsCountAsSessions() {
        UUID user = databasePopulator.populateUser("boop-day-events@test.local");
        train.createSportEvent(user, DAY, "19:30", 90);              // a match today (populator: kind=match)
        train.createSportEvent(user, DAY.plusDays(1), "18:00", 120); // a match tomorrow

        DayBlock day = context.assemble(user, DAY, NOON);

        assertThat(context.render(day)).contains("Edzés ma: Röpimeccs 19:30, 90 perc")
            .contains("Holnap: Röpimeccs 18:00, 120 perc");
        assertThat(context.questions(day)).containsExactly("Mennyit egyek a röpimeccs előtt?",
            "Mire figyeljek ma az edzésen?", "Mikor és mit egyek, hogy holnap jól menjen?");
    }

    @Test
    void movedSessionTimeWins() {
        UUID user = databasePopulator.populateUser("boop-day-moved@test.local");
        var meso = train.createActiveMeso(user);
        var csut = train.createWorkoutSession(user, meso.getId(), "Csü", "Legs 1", dow(DAY), "active");
        train.createExercise(user, csut.getId(), "Guggolás", 0);
        train.createGymSlot(user, dow(DAY), "17:00");
        timeOverrides.createOverride(user, DAY, LocalTime.of(18, 30));
        // 17:30: the planned 17:00 is gone, the moved 18:30 is still ahead
        Instant halfPastFive = DAY.atTime(17, 30).atZone(ZONE).toInstant();

        DayBlock day = context.assemble(user, DAY, halfPastFive);

        assertThat(context.render(day)).contains("Edzés (Csü) 18:30").doesNotContain("17:00");
        assertThat(context.chips(day)).filteredOn(c -> c.key().equals("session")).singleElement()
            .satisfies(c -> assertThat(c.value()).isEqualTo("18:30"));
        assertThat(context.questions(day)).contains("Mennyit egyek az edzés előtt?", "Mire figyeljek ma az edzésen?");
    }

    @Test
    void sessionTodayAsksFoodAndFocus() {
        UUID user = databasePopulator.populateUser("boop-day-session@test.local");
        train.createScheduleSlot(user, dow(DAY), "19:00", 90, "training");

        List<String> questions = context.questions(context.assemble(user, DAY, NOON));

        assertThat(questions).containsExactly("Mennyit egyek a röpi előtt?", "Mire figyeljek ma az edzésen?");
    }

    @Test
    void maxThreeQuestions() {
        UUID user = databasePopulator.populateUser("boop-day-max@test.local");
        seedHrv(user, DAY, 50, 38);
        train.createScheduleSlot(user, dow(DAY), "19:00", 90, "training");
        train.createScheduleSlot(user, dow(DAY.plusDays(1)), "18:00", 90, "match");

        List<String> questions = context.questions(context.assemble(user, DAY, NOON));

        assertThat(questions).hasSize(3).containsExactly("Miért vagyok fáradtabb, mint tegnap?",
            "Mennyit egyek a röpi előtt?", "Mire figyeljek ma az edzésen?");

        UUID quiet = databasePopulator.populateUser("boop-day-quiet@test.local");
        assertThat(context.questions(context.assemble(quiet, DAY, NOON))).containsExactly("Hogy alakul a napom?");
    }

    @Test
    void dayToolsReadWearableAndCalendarWithoutTitles() {
        UUID user = databasePopulator.populateUser("boop-day-tools@test.local");
        LocalDate today = ownerToday.today();
        seedHrv(user, today, 50, 41);
        calendar.createEvent(user, today, SECRET_TITLE, at(today, 23, 0), at(today, 23, 45));
        ToolContext ctx = new ToolContext(Map.of(ToolContexts.USER_ID, user,
            ToolContexts.AUDIT, new ToolCallAudit(15, 20)));

        String wearableToday = dayTools.wearable("today", ctx);
        String wearableWeek = dayTools.wearable("week", ctx);
        String cal = dayTools.calendar("today", ctx);

        assertThat(wearableToday).contains("HRV 41 ms (szokott 50)").contains(today.toString());
        assertThat(wearableWeek).contains(today.minusDays(6).toString()).contains(today.toString());
        assertThat(cal).contains("23:00–23:45 (45 perc)").doesNotContain("Titkos").doesNotContain("Kovács");
    }

    // ------------------------------------------------------------------ fixtures

    private void seedRichDay(UUID user, LocalDate day) {
        sleepLogs.createSleepLog(user, day, "23:40", "05:50", new BigDecimal("6.17"));
        sleepLogs.createSleepLog(user, day.minusDays(1), "22:50", "06:30", new BigDecimal("7.67"));
        sleepGoals.goal(user);
        seedHrv(user, day, 50, 38);
        DailyMetricEntity today = metrics.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(user, day, day).getFirst();
        today.setSteps(4210);
        metrics.saveAndFlush(today);
        for (String slot : List.of("06:30", "10:00", "14:00")) {
            CheckInEntity c = checkIns.createCheckIn(user, day, slot, e -> {
                e.setEnergy(6);
                e.setMood(7);
                e.setStress(4);
            });
            CheckInSnapshotEntity s = new CheckInSnapshotEntity();
            s.setCreatedBy(user);
            s.setCheckInId(c.getId());
            s.setHrBpm(78);
            s.setHrvMs(36.0);
            s.setHrvUsualMs(50.0);
            s.setComputedBy("phone");
            snapshots.saveAndFlush(s);
        }
        intentions.focus(user, day, "Ügyfélprezentáció");
        intentions.focus(user, day, "Korán lefeküdni");
        intentions.focus(user, day, "Sétálni ebéd után");
        intentions.focus(user, day, "Negyedik cél"); // past the intention cap: never rendered
        train.createScheduleSlot(user, dow(day), "19:00", 90, "training");
        train.createScheduleSlot(user, dow(day.plusDays(1)), "18:00", 90, "match");
        meals.createMealWithItems(user, day, "breakfast",
            List.of(new MealPopulator.Line("Zabkása boop", "520", "24", "80", "10", (short) 1)));
        for (int h = 13; h <= 22; h++) {
            calendar.createEvent(user, day, SECRET_TITLE + " " + h, at(day, h, 0), at(day, h, 45));
        }
        goals.createGoal(user, "cut", "active");
    }

    private void seedHrv(UUID user, LocalDate day, int usual, int today) {
        for (int i = 14; i >= 0; i--) {
            DailyMetricEntity m = metricPopulator.createDay(user, day.minusDays(i), 8000, 55);
            m.setHrvMs(BigDecimal.valueOf(i == 0 ? today : usual));
            metrics.saveAndFlush(m);
        }
    }

    private static Instant at(LocalDate day, int hour, int minute) {
        return day.atTime(LocalTime.of(hour, minute)).atZone(ZONE).toInstant();
    }

    /** 0=Hét .. 6=Vas (schedule-slot convention). */
    private static int dow(LocalDate day) {
        return day.getDayOfWeek().getValue() - 1;
    }

    /** mezo-r36n9.581: a finished workout is told as done, never „nincs beírva” beside it. */
    @Test
    void testRender_shouldTellTodaysFinishedWorkoutAsDone() {
        UUID owner = databasePopulator.populateUser("boop-day-done@test.local");
        var meso = train.createMesocycle(owner, "Blokk", "active");
        var template = train.createWorkoutSession(owner, meso.getId(), "Pull nap", "upper", 0, "planned");
        train.createWorkoutInstance(owner, template, DAY, "completed");

        assertThat(context.render(context.assemble(owner, DAY, NOON)))
            .contains("Elvégzett edzés, sport és mozgás ma: Pull nap");
    }
}
