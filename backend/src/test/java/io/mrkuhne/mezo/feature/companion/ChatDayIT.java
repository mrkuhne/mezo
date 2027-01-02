package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInSnapshotEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInSnapshotRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatDay;
import io.mrkuhne.mezo.feature.companion.service.ChatDay.Day;
import io.mrkuhne.mezo.feature.companion.service.ChatDay.DayChip;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.companion.tools.DayTools;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.wearable.entity.DailyMetricEntity;
import io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.BiometricProfilePopulator;
import io.mrkuhne.mezo.support.populator.CalendarEventPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MedicationDosePopulator;
import io.mrkuhne.mezo.support.populator.MedicationPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import io.mrkuhne.mezo.support.populator.WorkoutTimeOverridePopulator;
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
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * Boop B3 (mezo-r36n9.13, spec §7.6): the block the chat carries every turn — the shared context (mezo-r36n9.585) and
 * what is worked out for the chat —, the "Boop látja" chips built from the same day, the rule-based ready questions and
 * the two day read tools.
 */
@Transactional
@ActiveProfiles("companion-fake")
class ChatDayIT extends AbstractIntegrationTest {

    /** A Thursday; the owner's "now" is noon Budapest time. */
    private static final LocalDate DAY = LocalDate.of(2026, 11, 12);
    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    private static final Instant NOON = DAY.atTime(12, 0).atZone(ZONE).toInstant();
    private static final String SECRET_TITLE = "Titkos ügyféltárgyalás a Kovács Bt-vel";

    @Autowired private ChatDay chatDay;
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
    @Autowired private JournalPopulator journal;
    @Autowired private LifeContext lifeContext;
    @Autowired private MemoryItemPopulator memoryItems;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private BiometricProfilePopulator profiles;
    @Autowired private RecoveryPeriodPopulator recoveries;
    @Autowired private MedicationPopulator medications;
    @Autowired private MedicationDosePopulator doses;

    // mezo-r36n9.468 (owner 2026-12-14: „nem vette bele, hogy tegnap voltam edzeni”)
    @Test
    void theDaysBeforeAreInTheBlock_whenTodayHasNothingLogged() {
        UUID user = databasePopulator.populateUser("chat-day-recent@test.local");
        WorkoutSessionEntity template = train.createWorkoutSession(user, null, "Pull nap", "gym", 0, "planned");
        WorkoutSessionEntity gym = train.createWorkoutSession(user, null, "Pull nap", "gym", 0, "completed");
        gym.setTemplateSessionId(template.getId());
        gym.setDate(DAY.minusDays(1));
        gym.setStartedAt(at(DAY.minusDays(1), 17, 0));
        gym.setFinishedAt(at(DAY.minusDays(1), 18, 2));
        gym.setActiveSeconds(62 * 60);
        train.save(gym);
        train.createSportSession(user, DAY.minusDays(2));
        sleepLogs.createSleepLog(user, DAY.minusDays(2), "23:00", "06:30", new BigDecimal("7.5"));
        weights.createWeightLog(user, DAY.minusDays(1), new BigDecimal("82.4"));
        meals.createMealWithItems(user, DAY.minusDays(1), "dinner",
            List.of(new MealPopulator.Line("Csirke rizzsel", "650", "45", "70", "12", (short) 1)));
        checkIns.createCheckIn(user, DAY.minusDays(1), "21:00", c -> c.setEnergy(6));

        assertThat(render(user)).contains("Edzés: Pull nap", "62 perc", "Mozgás: röplabda", "7,5 óra", "Súly: 82,4 kg",
            "Vacsora: dinner, 650 kcal, fehérje 45 g", "energia 6/10");
    }

    /** What the shared week does not reach any more is still told once, with its day; older than two weeks is not. */
    @Test
    void theLastValueIsTold_whenTheWeekHasNone() {
        UUID user = databasePopulator.populateUser("chat-day-last@test.local");
        sleepLogs.createSleepLog(user, DAY.minusDays(10), "23:00", "06:30", new BigDecimal("7.5"));
        meals.createMealWithItems(user, DAY.minusDays(9), "dinner",
            List.of(new MealPopulator.Line("Csirke rizzsel", "650", "45", "70", "12", (short) 1)));
        checkIns.createCheckIn(user, DAY.minusDays(20), "21:00", c -> c.setEnergy(3));

        assertThat(render(user)).contains("Utoljára: ", "2026-11-02: Alvás a megelőző éjjel: 7,5 óra",
            "2026-11-03: Vacsora: dinner, 650 kcal").doesNotContain("energia 3/10");
    }

    @Test
    void theLastValueIsLeftOut_whenTheWeekHasOne() {
        UUID user = databasePopulator.populateUser("chat-day-last-week@test.local");
        seedRichDay(user, DAY);
        weights.createWeightLog(user, DAY.minusDays(2), new BigDecimal("82.4"));
        weights.createWeightLog(user, DAY.minusDays(10), new BigDecimal("85.0"));

        assertThat(render(user)).doesNotContain("Utoljára: ").doesNotContain("Súly: 85 kg");
    }

    @Test
    void theBlockCarriesTheComparisonsAndTheFacts() {
        UUID user = databasePopulator.populateUser("chat-day-rich@test.local");
        seedRichDay(user, DAY);

        String block = render(user);

        assertThat(block).startsWith("\n\n[Ma — Boop látja] 2026-11-12 (csütörtök), most 12:00.")
            .contains("6ó 10p", "előző éjjel 7ó 40p", "HRV 38 ms (szokott 50)", "nyugalmi pulzus 55 (szokott 55)")
            .contains("4 210 lépés", "pulzus 78, HRV 36 (szokott 50)")
            .contains("Napi fókusz: Ügyfélprezentáció", "Napi fókusz: Negyedik cél")
            .contains("Edzés ma: Röpi 19:00, 90 perc. Holnap: Röpimeccs 18:00, 90 perc")
            .contains("Zabkása boop", "Étkezés eddig: 1 étkezés, 520 kcal")
            .contains("Lefekvési cél: 23:15", "testsúlycél: ");
        // the whole block, seven days and the longer-lived states with it, stays under 4 000 tokens (chars/3, no tokenizer)
        assertThat(block.length() / 3).isLessThan(4000);
    }

    /** Every kind of fact and every longer-lived state reaches the chat, whatever is added to the app later. */
    @Test
    void theBlockIsTheSharedContextPlusWhatIsWorkedOut() {
        UUID user = databasePopulator.populateUser("chat-day-shared@test.local");
        seedRichDay(user, DAY);

        assertThat(render(user)).contains(lifeContext.assemble(user, AiFeature.CHAT.profile().orElseThrow(), DAY).text());
    }

    // mezo-r36n9.477 (owner 2026-12-14: „pótold”): the longer-lived states ride with every turn
    @Test
    void theLongerLivedStatesAreInTheBlock() {
        UUID user = databasePopulator.populateUser("chat-day-standing@test.local");
        LocalDate today = ownerToday.today();
        profiles.create(user);
        weights.createWeightLog(user, today.minusDays(2), new BigDecimal("82.4"));
        recoveries.open(user, PlannedSkipEntity.Reason.INJURY, today.minusDays(1), RecoveryPeriodEntity.Estimate.WEEK);
        var medication = medications.createMedication(user);
        doses.createDose(user, medication.getId(), today.minusDays(3), new BigDecimal("6"));

        assertThat(chatDay.render(chatDay.read(user, today), OpenAreas.ALL)).contains("Ami most érvényes:", "82,4 kg",
            "kímélő mód: most is tart: sérülés, 2. nap", "Teszt gyógyszer, 6 mg, a ciklus 4. napja (Stabil)");
    }

    /** Atlas 4.2: what the conversation did not open is named as left out, never quoted. */
    @Test
    void theSensitivityGateHoldsForHisOwnWords() {
        UUID user = databasePopulator.populateUser("chat-day-gate@test.local");
        journal.createEntry(user, DAY, "Összevesztem a párommal, nagyon rosszul esett.", "quickinput");
        journal.createEntry(user, DAY, "Jó volt a reggeli séta.", "quickinput");
        Day day = chatDay.read(user, DAY, NOON);

        assertThat(chatDay.render(day, OpenAreas.NONE)).contains("Jó volt a reggeli séta.", SensitivityGate.CLOSED_PART)
            .doesNotContain("Összevesztem");
        assertThat(chatDay.render(day, OpenAreas.ALL)).contains("Összevesztem a párommal");
    }

    /** The words show nothing, the label his memory carries does. */
    @Test
    void aStoredLabelClosesHisWordsToo() {
        UUID user = databasePopulator.populateUser("chat-day-label@test.local");
        var entry = journal.createEntry(user, DAY, "Megint nem hívott vissza.", "quickinput");
        var item = memoryItems.item(user, "journal_entry", entry.getId(), "emlék", DAY);
        jdbc.update("update memory_item set sensitivity = 'relationship' where id = ?", item.getId());
        Day day = chatDay.read(user, DAY, NOON);

        assertThat(chatDay.render(day, OpenAreas.NONE)).contains(SensitivityGate.CLOSED_PART)
            .doesNotContain("nem hívott vissza");
        assertThat(chatDay.render(day, OpenAreas.ALL)).contains("Megint nem hívott vissza.");
    }

    @Test
    void calendarTitlesAreInTheBlockAndNeverOnTheChips() {
        UUID user = databasePopulator.populateUser("chat-day-calendar@test.local");
        calendar.createEvent(user, DAY, SECRET_TITLE, at(DAY, 14, 0), at(DAY, 15, 0));
        calendar.createEvent(user, DAY, "Fogorvos Dr. Nagy", at(DAY, 16, 30), at(DAY, 17, 0));
        calendar.createEvent(user, DAY, "Reggeli stand-up", at(DAY, 9, 0), at(DAY, 9, 15)); // already over

        Day day = chatDay.read(user, DAY, NOON);
        String block = chatDay.render(day, OpenAreas.ALL);
        List<DayChip> chips = chatDay.chips(day);

        assertThat(block).contains("még 2 esemény, következő 14:00",
            "14:00 Naptári elfoglaltság, 60 perc: „" + SECRET_TITLE + "”",
            "16:30 Naptári elfoglaltság, 30 perc: „Fogorvos Dr. Nagy”");
        assertThat(chatDay.render(day, OpenAreas.NONE)).as("a title is closed like every other word")
            .contains("16:30 Naptári elfoglaltság, 30 perc").doesNotContain("Fogorvos");
        assertThat(chips).allSatisfy(chip -> assertThat(chip.label() + chip.value() + chip.sub())
            .doesNotContain("Titkos").doesNotContain("Fogorvos"));
    }

    @Test
    void chipsMatchBlock() {
        UUID user = databasePopulator.populateUser("chat-day-chips@test.local");
        seedRichDay(user, DAY);

        Day day = chatDay.read(user, DAY, NOON);
        String block = chatDay.render(day, OpenAreas.ALL);
        List<DayChip> chips = chatDay.chips(day);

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
        UUID user = databasePopulator.populateUser("chat-day-hrv@test.local");
        seedHrv(user, DAY, 50, 38);

        List<String> questions = chatDay.questions(chatDay.read(user, DAY, NOON));

        assertThat(questions).containsExactly("Miért vagyok fáradtabb, mint tegnap?");
    }

    @Test
    void lowHrvNeedsFivePercentBelowUsual() {
        UUID exactly = databasePopulator.populateUser("chat-day-hrv-5@test.local");
        seedHrv(exactly, DAY, 40, 38); // exactly 5 % below → counts
        UUID within = databasePopulator.populateUser("chat-day-hrv-2@test.local");
        seedHrv(within, DAY, 40, 39); // 2.5 % below → day-to-day noise

        assertThat(chatDay.questions(chatDay.read(exactly, DAY, NOON)))
            .containsExactly("Miért vagyok fáradtabb, mint tegnap?");
        assertThat(chatDay.questions(chatDay.read(within, DAY, NOON))).containsExactly("Hogy alakul a napom?");
    }

    @Test
    void aSkiDayIsCalledByItsName() {
        UUID user = databasePopulator.populateUser("chat-day-ski@test.local");
        var event = train.createSportEvent(user, DAY, "19:30", 90);
        event.setSport("skiing");
        event.setKind("training");

        assertThat(chatDay.render(chatDay.read(user, DAY, NOON), OpenAreas.ALL)).contains("Edzés ma: Síelés 19:30, 90 perc");
    }

    /** mezo-r36n9.585: a planned run is a session of the day like any other. */
    @Test
    void runOnlyDayIsNoRestDay() {
        UUID user = databasePopulator.populateUser("chat-day-run@test.local");
        running.createBlockAnchored(user, DAY, 4, 1, 1, dow(DAY), "18:00");

        String block = chatDay.render(chatDay.read(user, DAY, NOON), OpenAreas.ALL);

        assertThat(block).contains("Edzés ma: Futás (Sprint-intervallum) 18:00").doesNotContain("Edzés ma: pihenőnap");
    }

    /** A block that is over, or has not begun, plans nothing: its weekday alone is no run today. */
    @Test
    void aBlockOutsideItsWeeksPlansNoRun() {
        UUID ended = databasePopulator.populateUser("chat-day-run-ended@test.local");
        running.createBlockAnchored(ended, DAY.minusWeeks(4), 4, 4, 4, dow(DAY), "18:00");
        UUID later = databasePopulator.populateUser("chat-day-run-later@test.local");
        running.createBlockAnchored(later, DAY.plusWeeks(1), 4, 1, 1, dow(DAY), "18:00");

        assertThat(chatDay.render(chatDay.read(ended, DAY, NOON), OpenAreas.ALL)).doesNotContain("Edzés ma: Futás");
        assertThat(chatDay.render(chatDay.read(later, DAY, NOON), OpenAreas.ALL)).doesNotContain("Edzés ma: Futás");
    }

    @Test
    void yesterdaysRunIsListed() {
        UUID user = databasePopulator.populateUser("chat-day-ran@test.local");
        var block = running.createBlock(user, "Futóblokk", "archived");
        running.createRunLog(user, block.getId(), 1, "tue-sprint", DAY.minusDays(1), 6, 8, null, null, 30);

        assertThat(render(user)).contains("Futás: 30 perc, 6 kör, intenzitás 8/10");
    }

    @Test
    void datedSportEventsCountAsSessions() {
        UUID user = databasePopulator.populateUser("chat-day-events@test.local");
        train.createSportEvent(user, DAY, "19:30", 90);              // a match today (populator: kind=match)
        train.createSportEvent(user, DAY.plusDays(1), "18:00", 120); // a match tomorrow

        Day day = chatDay.read(user, DAY, NOON);

        assertThat(chatDay.render(day, OpenAreas.ALL)).contains("Edzés ma: Röpimeccs 19:30, 90 perc")
            .contains("Holnap: Röpimeccs 18:00, 120 perc");
        assertThat(chatDay.questions(day)).containsExactly("Mennyit egyek a röpimeccs előtt?",
            "Mire figyeljek ma az edzésen?", "Mikor és mit egyek, hogy holnap jól menjen?");
    }

    @Test
    void movedSessionTimeWins() {
        UUID user = databasePopulator.populateUser("chat-day-moved@test.local");
        var meso = train.createActiveMeso(user);
        var csut = train.createWorkoutSession(user, meso.getId(), "Csü", "Legs 1", dow(DAY), "active");
        train.createExercise(user, csut.getId(), "Guggolás", 0);
        train.createGymSlot(user, dow(DAY), "17:00");
        timeOverrides.createOverride(user, DAY, LocalTime.of(18, 30));
        // 17:30: the planned 17:00 is gone, the moved 18:30 is still ahead
        Instant halfPastFive = DAY.atTime(17, 30).atZone(ZONE).toInstant();

        Day day = chatDay.read(user, DAY, halfPastFive);

        // the usual hour may stand among the standing facts; what is told of today is the moved one only
        assertThat(chatDay.render(day, OpenAreas.ALL).lines().filter(line -> !line.contains("szokásos edzésidők")))
            .anySatisfy(line -> assertThat(line).startsWith("Edzés ma: Edzés (Csü) 18:30"))
            .noneSatisfy(line -> assertThat(line).contains("17:00"));
        assertThat(chatDay.chips(day)).filteredOn(c -> c.key().equals("session")).singleElement()
            .satisfies(c -> assertThat(c.value()).isEqualTo("18:30"));
        assertThat(chatDay.questions(day)).contains("Mennyit egyek az edzés előtt?", "Mire figyeljek ma az edzésen?");
    }

    @Test
    void sessionTodayAsksFoodAndFocus() {
        UUID user = databasePopulator.populateUser("chat-day-session@test.local");
        train.createScheduleSlot(user, dow(DAY), "19:00", 90, "training");

        List<String> questions = chatDay.questions(chatDay.read(user, DAY, NOON));

        assertThat(questions).containsExactly("Mennyit egyek a röpi előtt?", "Mire figyeljek ma az edzésen?");
    }

    @Test
    void maxThreeQuestions() {
        UUID user = databasePopulator.populateUser("chat-day-max@test.local");
        seedHrv(user, DAY, 50, 38);
        train.createScheduleSlot(user, dow(DAY), "19:00", 90, "training");
        train.createScheduleSlot(user, dow(DAY.plusDays(1)), "18:00", 90, "match");

        List<String> questions = chatDay.questions(chatDay.read(user, DAY, NOON));

        assertThat(questions).hasSize(3).containsExactly("Miért vagyok fáradtabb, mint tegnap?",
            "Mennyit egyek a röpi előtt?", "Mire figyeljek ma az edzésen?");

        UUID quiet = databasePopulator.populateUser("chat-day-quiet@test.local");
        assertThat(chatDay.questions(chatDay.read(quiet, DAY, NOON))).containsExactly("Hogy alakul a napom?");
    }

    @Test
    void dayToolsReadWearableAndCalendar() {
        UUID user = databasePopulator.populateUser("chat-day-tools@test.local");
        LocalDate today = ownerToday.today();
        seedHrv(user, today, 50, 41);
        calendar.createEvent(user, today, SECRET_TITLE, at(today, 23, 0), at(today, 23, 45));
        calendar.createEvent(user, today, "Összevesztem a párommal", at(today, 22, 0), at(today, 22, 30));
        ToolContext ctx = new ToolContext(Map.of(ToolContexts.USER_ID, user,
            ToolContexts.AUDIT, new ToolCallAudit(15, 20)));

        String wearableToday = dayTools.wearable("today", ctx);
        String wearableWeek = dayTools.wearable("week", ctx);
        String cal = dayTools.calendar("today", ctx);

        assertThat(wearableToday).contains("HRV 41 ms (szokott 50)").contains(today.toString());
        assertThat(wearableWeek).contains(today.minusDays(6).toString()).contains(today.toString());
        assertThat(cal).contains("23:00–23:45 (45 perc)").contains("„" + SECRET_TITLE + "”")
            .contains("22:00–22:30 (30 perc) „" + SensitivityGate.CLOSED_PART + "”").doesNotContain("Összevesztem");
    }

    // ------------------------------------------------------------------ fixtures

    private String render(UUID user) {
        return chatDay.render(chatDay.read(user, DAY, NOON), OpenAreas.ALL);
    }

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
        intentions.focus(user, day, "Negyedik cél");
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
        UUID owner = databasePopulator.populateUser("chat-day-done@test.local");
        var meso = train.createMesocycle(owner, "Blokk", "active");
        var template = train.createWorkoutSession(owner, meso.getId(), "Pull nap", "upper", 0, "planned");
        train.createWorkoutInstance(owner, template, DAY, "completed");

        assertThat(chatDay.render(chatDay.read(owner, DAY, NOON), OpenAreas.ALL))
            .contains("Edzés: Pull nap").doesNotContain("nincs beírva");
    }
}
