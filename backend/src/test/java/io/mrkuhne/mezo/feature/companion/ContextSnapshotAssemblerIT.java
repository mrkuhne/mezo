package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.entity.RunningBlockStructure;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.RunningBlockRepository;
import io.mrkuhne.mezo.feature.train.service.MesoTemplateService;
import io.mrkuhne.mezo.feature.train.service.WorkoutService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.fixture.AbBlock;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.LifeGoalPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.PlannedSkipPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.SportSlotSkipPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WorkoutDayAdjustmentPopulator;
import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * The current state an AI text gets: the lines the server works out (done against planned, sums, streaks), what holds
 * now, and the days of the common source. That every logged kind arrives is {@code FeedPromptParityIT}'s and the reader
 * tests' business; here is what the lines SAY, one test per mistake a model made from them.
 */
@Transactional
@ActiveProfiles("companion-fake")
class ContextSnapshotAssemblerIT extends AbstractIntegrationTest {

    private static final String RUN = "Terv: futás, Sprint-intervallum";
    private static final String UNKNOWN_NIGHT =
        "[Regeneráció] a ma reggel véget ért éjszaka alvása nem ismert (a korábbi napoknál álló alvás nem az)";

    @Autowired private ContextSnapshotAssembler assembler;
    @Autowired private UserPopulator userPopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private WorkoutDayAdjustmentPopulator workoutDayAdjustmentPopulator;
    @Autowired private SportSlotSkipPopulator sportSlotSkipPopulator;
    @Autowired private PlannedSkipPopulator plannedSkipPopulator;
    @Autowired private RunningPopulator runningPopulator;
    @Autowired private RunningBlockRepository runningBlockRepository;
    @Autowired private PantryItemPopulator pantryItemPopulator;
    @Autowired private MealPopulator mealPopulator;
    @Autowired private WaterLogPopulator waterLogPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private HabitPopulator habitPopulator;
    @Autowired private PersonPopulator personPopulator;
    @Autowired private MentionPopulator mentionPopulator;
    @Autowired private LifeGoalPopulator lifeGoalPopulator;
    @Autowired private RecoveryPeriodPopulator recoveryPeriodPopulator;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private MesoTemplateService mesoTemplates;
    @Autowired private EntityManager em;

    private final LocalDate today = LocalDate.now();
    private UUID owner;

    @BeforeEach
    void setUp() {
        owner = userPopulator.createUser().getId();
    }

    // ------------------------------------------------------------------ the whole

    /** An absence is said, never filled in: a zero weight trend would be a made-up number. */
    @Test
    void render_shouldSayWhatIsMissing_whenNothingIsLogged() {
        String text = render(today);

        assertThat(text).startsWith("\n\nAKTUÁLIS ÁLLAPOT (pillanatkép — " + today + "):\n[Edzés] ")
            .contains("0 gym-edzés, 0 sportalkalom, 0 futás", "[Napi gyakorlat] szokás-lánc:", "[Emberek] nincs adat",
                "[Mai üzemanyag] 0/", "; ma még nincs étel beírva", "[Regeneráció] check-in: MA MÉG NINCS",
                "Nincs bejegyzés ezeken a napokon")
            .doesNotContain("súlytrend", "Utoljára", "null");
    }

    @Test
    void render_shouldBeTheSameText_whenAskedTwice() {
        lifeGoalPopulator.sleepPillar(lifeGoalPopulator.goal(owner, "active"));

        assertThat(render(today)).isEqualTo(render(today));
    }

    /** user-döntés (2026-09-05): a reggeli üzenet IS látja a célokat. */
    @Test
    void renderWithoutBiometrics_shouldKeepTheLifeGoals() {
        lifeGoalPopulator.pillarDay(lifeGoalPopulator.sleepPillar(lifeGoalPopulator.goal(owner, "active")),
            today.minusDays(1), "hit");

        assertThat(assembler.renderWithoutBiometrics(owner, today)).contains("- életcélok: ", "Kockahas");
        assertThat(render(today)).contains("- életcélok: ", "Kockahas");
    }

    // ------------------------------------------------------------------ training: what was done

    /** mezo-r36n9.493: a run logged as sport is a run here too, or the snapshot contradicts the chat's run list. */
    @Test
    void training_shouldCountARunLoggedAsSportAsARun() {
        trainPopulator.createSportSession(owner, today, "running", null, null, "5.5");
        trainPopulator.createSportSession(owner, today.minusDays(1), "running", null, null, "5.5");
        trainPopulator.createSportSession(owner, today.minusDays(1), "volleyball", 5, null, "6.5");

        assertThat(render(today)).contains("1 sportalkalom, 2 futás").contains("sport: 0 alkalom; futás: 1 alkalom");
    }

    /**
     * mezo-f1x1: an unlabelled "elmúlt 7 nap" was told as the CALENDAR week: on a Tuesday the morning card reported last
     * week's sessions as "a héten eddig". The label states the days it covers, on the morning message too.
     */
    @Test
    void training_shouldSayTheWindowIsRolling_withItsFirstAndLastDay() {
        String window = "elmúlt 7 nap (gördülő ablak, " + today.minusDays(6) + " – " + today + ", nem a naptári hét): ";

        assertThat(render(today)).contains(window + "0 gym-edzés").doesNotContain("elmúlt 7 nap:");
        assertThat(assembler.renderWithoutBiometrics(owner, today)).contains(window);
    }

    @Test
    void training_shouldLeaveOutWhatIsOlderThanTheWindow() {
        trainPopulator.createSportSession(owner, today.minusDays(10));
        trainPopulator.createSportSession(owner, today.minusDays(3));

        assertThat(render(today)).contains("1 sportalkalom");
    }

    /** mezo-xrhd: the plan was read as history ("a reggeli edzéseden már túl vagy") on a day with no logged workout. */
    @Test
    void training_shouldKeepThePlanApartFromWhatWasDone() {
        gymDays(today);

        String planned = render(today);

        assertThat(planned)
            .contains("Ma eddig naplózva: gym: nincs elvégzett edzés; sport: 0 alkalom; futás: 0 alkalom;")
            .contains("Terv: edzés, " + label(today), "Fekvenyomás 3 sorozat, 6–8 ismétlés")
            .doesNotContain("mára nincs gym-edzés a tervben");
    }

    @Test
    void training_shouldSayWhatWasDoneToday() {
        trainPopulator.createWorkoutInstance(owner, gymDays(today), today, "completed");
        trainPopulator.createSportSession(owner, today);

        assertThat(render(today)).contains("Ma eddig naplózva: gym: elvégezve; sport: 1 alkalom; futás: 0 alkalom;",
            "- 18:15 Mozgás: röplabda, 90 perc, intenzitás 6,8/10");
    }

    /** The one thing about a session no number can tell, in his own words; nothing where he wrote nothing (ADR 0010). */
    @Test
    void training_shouldCarryTheClosingNoteWordForWord() {
        WorkoutSessionEntity template = gymDays(today);
        trainPopulator.createWorkoutInstance(owner, template, today.minusDays(2), "completed",
            "Öt órát aludtam, mégis vitt a lendület.");
        trainPopulator.createWorkoutInstance(owner, template, today, "completed", "Ma könnyűnek érződött a lehúzás.");
        trainPopulator.createWorkoutInstance(owner, template, today.minusDays(1), "completed", "   ");

        assertThat(render(today)).contains("„Ma könnyűnek érződött a lehúzás.”",
            "„Öt órát aludtam, mégis vitt a lendület.”").doesNotContain("„”", "„ ", "nincs jegyzet");
        assertThat(assembler.renderWithoutBiometrics(owner, today)).contains("Ma könnyűnek érződött a lehúzás.");
    }

    /** The model compared the minutes the wrong way round, so the comparison is worked out here. */
    @Test
    void training_shouldCompareTodaysRunWithTheEarlierOnes() {
        var block = runningPopulator.createBlock(owner, "Alap blokk", "archived");
        runningPopulator.createRunLog(owner, block.getId(), 1, "a", today.minusDays(3), 6, 8, null, null, 75);
        runningPopulator.createRunLog(owner, block.getId(), 1, "b", today, 6, 8, null, null, 65);

        assertThat(render(today)).contains("; futásra nincs heti terv",
            "a mai futás 65 perc, a korábbiak 75 perc: a mai mindegyiknél rövidebb");
    }

    // ------------------------------------------------------------------ training: the plan

    @Test
    void plan_shouldBeOnItsOwnDay_forGymAndSport() {
        gymDays(today, today.plusDays(1));
        trainPopulator.createScheduleSlot(owner, dayOfWeek(today), "18:00", 120, "training");
        trainPopulator.createScheduleSlot(owner, dayOfWeek(today.plusDays(1)), "19:00", 90, "training");

        String text = render(today);

        assertThat(day(text, today)).contains("18:00 Terv: röplabda, 120 perc", "Terv: edzés, " + label(today))
            .doesNotContain("19:00");
        assertThat(day(text, today.plusDays(1)))
            .contains("19:00 Terv: röplabda, 90 perc", "Terv: edzés, " + label(today.plusDays(1)))
            .doesNotContain("18:00");
    }

    /** mezo-650a: the wizard stores a rest day as a row with no exercises. */
    @Test
    void plan_shouldBeNone_onARestDay() {
        var meso = trainPopulator.createMesocycle(owner, "Hipertrófia blokk", "active");
        trainPopulator.createWorkoutSession(owner, meso.getId(), label(today), "Rest", 0, "planned");

        assertThat(render(today)).contains("mára nincs gym-edzés a tervben", "a terv heti 5 alkalom")
            .doesNotContain("Terv: edzés");
    }

    /** An A–B plan of five and four workouts: the number beside this week is this week's own (mezo-r36n9.623). */
    @Test
    void plan_shouldSayThisWeeksOwnCount_whenTheWeeksAlternate() {
        UUID template = mesoTemplates.create(owner, AbBlock.template(7, AbBlock.fridayOffInB())).getId();
        LocalDate monday = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        UUID run = mesoTemplates.start(owner, template, MesoTemplateStartRequest.builder().startDate(monday)
            .status(MesoTemplateStartRequest.StatusEnum.ACTIVE).build()).getId();
        jdbc.update("update mesocycle set split = 'Teljes test + kar · 5×/hét' where id = ?", run);
        em.clear();
        assertThat(render(today)).contains("a terv heti 5 alkalom");

        jdbc.update("update mesocycle set start_date = start_date - 7, current_week = 2 where id = ?", run);
        em.clear();
        assertThat(render(today)).contains("a terv heti 4 alkalom");
    }

    /** The usual time of the gym is no plan for today, but no reason to call it an easy day either (mezo-r36n9.585). */
    @Test
    void plan_shouldBeNone_forAUsualTimeSlot() {
        trainPopulator.createGymSlot(owner, dayOfWeek(today), "17:30");

        assertThat(render(today)).contains("mára nincs gym-edzés a tervben, a szokásos edzésideje viszont ma is 17:30"
                + " (hogy edz-e, azt ő tudja)", "gym ezen a naptári héten (hétfőtől): "
                + "0 elvégzett edzés (a futás és a sport nem ide számít), a terv heti 1 alkalom")
            .doesNotContain("Terv: edzés");
    }

    @Test
    void plan_shouldNotNameTheUsualTimeOfAnotherDay() {
        trainPopulator.createGymSlot(owner, dayOfWeek(today.plusDays(1)), "17:30");

        assertThat(render(today)).contains("mára nincs gym-edzés a tervben;");
    }

    /** mezo-d58h.5: the lighter day he just asked for must not be contradicted; another day's stays its own. */
    @Test
    void plan_shouldCountTheSetsOfAnEasedDay_andOnlyThere() {
        gymDays(today, today.plusDays(1));
        workoutDayAdjustmentPopulator.createAdjustment(owner, today.plusDays(1), (short) -1);

        String text = render(today);

        assertThat(day(text, today)).contains("Fekvenyomás 3 sorozat");
        assertThat(day(text, today.plusDays(1))).contains("Fekvenyomás 2 sorozat",
            "Módosítás: gyakorlatonként 1 sorozattal kevesebb; a terv sorozatszámai már ezzel számolnak");
    }

    @Test
    void plan_shouldLeaveOutASkippedSession_onItsDayOnly() {
        trainPopulator.createScheduleSlot(owner, dayOfWeek(today), "18:00", 120, "training");
        sportSlotSkipPopulator.createSkip(owner, dayOfWeek(today), "18:00", today.minusDays(7));
        assertThat(day(render(today), today)).contains("18:00 Terv: röplabda");

        sportSlotSkipPopulator.createSkip(owner, dayOfWeek(today), "18:00", today);
        assertThat(day(render(today), today)).contains("Kihagyva: ").doesNotContain("Terv: röplabda");
    }

    @Test
    void plan_shouldLeaveOutASkippedRun_onItsDayOnly() {
        runningBlock(today);
        assertThat(day(render(today), today)).contains(RUN);

        plannedSkipPopulator.create(owner, today, PlannedSkipEntity.Kind.RUN, null, null, "w1-s" + dayOfWeek(today),
            PlannedSkipEntity.Reason.TIRED);

        String text = render(today);
        assertThat(day(text, today)).doesNotContain(RUN);
        assertThat(day(text, today.plusDays(1))).contains(RUN);
    }

    @Test
    void plan_shouldUseTheBlockWeekOfEachDay_whenTheBlockTurnsOverMidweek() {
        LocalDate wednesday = LocalDate.of(2026, 9, 23);
        runningBlock(LocalDate.of(2026, 9, 17)); // Thursday: week 2 begins the day after `wednesday`
        jdbc.update("update running_block set created_at = '2026-09-01T08:00:00Z' where created_by = ?", owner);
        em.clear();

        assertThat(render(wednesday)).contains("a hét hátralévő terve (holnaptól vasárnapig): nincs rögzítve");
        assertThat(render(wednesday.minusDays(1))).contains("a hét hátralévő terve (holnaptól vasárnapig): Sze 18:00 futás");
    }

    // ------------------------------------------------------------------ easy days

    /** Kihagyás S2/S3 (mezo-q4xt2): a sick day is no gap to nag about, and it has no calorie target. */
    @Test
    void easyDay_shouldAskForPatience_andPrintNoTarget() {
        recoveryPeriodPopulator.open(owner, PlannedSkipEntity.Reason.STOMACH, today.minusDays(2),
            RecoveryPeriodEntity.Estimate.FEW_DAYS);

        String text = render(today);

        assertThat(text).contains("- kímélő mód: most is tart: ", ", 3. nap, becsült hossz: ", "ne sürgesd az edzést");
        assertThat(fuelLine(text)).contains("Kímélő mód (gyomorrontás): ma nincs kalóriacél.",
                "Ne mérd semmihez az evést, ne említs hiányt; folyadék és könnyű étel.")
            .doesNotContainPattern("\\d+/\\d+ kcal");
    }

    @Test
    void easyDay_shouldCountTheLighterWorkoutsBack_unlessHeWaivedThem() {
        RecoveryPeriodEntity period = recoveryPeriodPopulator.ended(owner, PlannedSkipEntity.Reason.STOMACH,
            today.minusDays(2), today.minusDays(1));
        assertThat(render(today)).contains("- kímélő mód: visszatérés a kímélő mód után: 0/1 könnyített edzés kész")
            .doesNotContain("most is tart");

        period.setComebackWaived(true);
        recoveryPeriodPopulator.save(period);

        assertThat(render(today)).doesNotContain("kímélő mód");
    }

    /** Kihagyás S3 review (M3): a skipped meal is a choice he told; a day without a target does not bring it up. */
    @Test
    void fuel_shouldNameASkippedMeal_exceptOnAGuidanceDay() {
        for (PlannedSkipEntity.Reason reason : List.of(PlannedSkipEntity.Reason.INJURY, PlannedSkipEntity.Reason.TRAVEL)) {
            owner = userPopulator.createUser().getId();
            recoveryPeriodPopulator.open(owner, reason, today, RecoveryPeriodEntity.Estimate.WEEK);
            skipLunch();
            assertThat(fuelLine(render(today))).as(reason.name())
                .contains("kihagyott étkezés: Ebéd (nem éhes)", "tudatos kihagyás, nem mulasztás.");
        }
        owner = userPopulator.createUser().getId();
        recoveryPeriodPopulator.open(owner, PlannedSkipEntity.Reason.ILLNESS, today, RecoveryPeriodEntity.Estimate.FEW_DAYS);
        skipLunch();

        assertThat(fuelLine(render(today))).doesNotContain("kihagyott étkezés");
    }

    // ------------------------------------------------------------------ food, habits, check-in

    @Test
    void fuel_shouldSumWhatWasEatenAndDrunk() {
        mealPopulator.createPantryMeal(owner, pantryItemPopulator.createFood(owner, "Csirkemell", today.plusDays(3)), today);
        waterLogPopulator.createWaterLog(owner, today, 500);

        assertThat(fuelLine(render(today))).contains("víz 500/")
            .doesNotContain("[Mai üzemanyag] 0/", "ma még nincs étel beírva");
    }

    @Test
    void practice_shouldCountThePerfectDays() {
        List.of("wake_on_time", "morning_sunlight", "morning_pushups", "morning_video", "morning_weigh_in",
                "morning_coffee", "morning_workout", "protein_breakfast", "daily_intention")
            .forEach(key -> habitPopulator.row(owner, today.minusDays(1), key, HabitDayEntity.STATUS_DONE));

        assertThat(render(today)).contains("[Napi gyakorlat] szokás-lánc: reggeli 1, esti 0 tökéletes nap (30 nap)\n");
    }

    /** mezo-xrhd: a check-in of an earlier day stands under its own day, and that there is none today is said. */
    @Test
    void checkIn_shouldSayThereIsNoneToday_whenTheLastOneIsYesterdays() {
        checkInPopulator.createCheckIn(owner, today.minusDays(1), "08:00", 4, 2, "tegnapi");
        String text = render(today);
        assertThat(text).contains("[Regeneráció] check-in: MA MÉG NINCS\n");
        assertThat(day(text, today.minusDays(1))).contains("08:00 Bejelentkezés: energia 4/10", "tegnapi");

        checkInPopulator.createCheckIn(owner, today, "06:30", 5, 2, "mai");
        assertThat(render(today)).doesNotContain("MA MÉG NINCS");
    }

    /** Yesterday's 8,1 hours were told as this morning's: that the night just gone is not known has to be said. */
    @Test
    void sleep_shouldSayTheNightJustGoneIsNotKnown_whenOnlyEarlierOnesAre() {
        assertThat(render(today)).doesNotContain(UNKNOWN_NIGHT);

        sleepLogPopulator.createSleepLog(owner, today.minusDays(1), new BigDecimal("8.1"), 7);
        assertThat(render(today)).contains(UNKNOWN_NIGHT);
        assertThat(assembler.renderWithoutBiometrics(owner, today)).doesNotContain(UNKNOWN_NIGHT);

        sleepLogPopulator.createSleepLog(owner, today, new BigDecimal("7.0"), 7);
        assertThat(render(today)).doesNotContain(UNKNOWN_NIGHT);
    }

    /** The week behind stands in a message as one line a day (the daily summaries): told twice, it was told as today's. */
    @Test
    void render_shouldShowAMessageTodayAndYesterday() {
        checkInPopulator.createCheckIn(owner, today.minusDays(1), "08:00", 4, 2, "tegnapi");
        checkInPopulator.createCheckIn(owner, today.minusDays(2), "08:00", 4, 2, "régebbi");

        assertThat(assembler.render(AiFeature.MESSAGE, owner, today)).contains("tegnapi").doesNotContain("régebbi");
        assertThat(assembler.render(AiFeature.CHAT, owner, today, OpenAreas.ALL)).contains("régebbi");
    }

    /** Older than the shown days: named with its date, so it is not told as fresh. */
    @Test
    void lastValues_shouldCarryTheDateOfAnOldReading() {
        sleepLogPopulator.createSleepLog(owner, today.minusDays(9), new BigDecimal("7.0"), 7);

        assertThat(render(today)).contains("Utoljára: " + today.minusDays(9) + ": Alvás");
    }

    // ------------------------------------------------------------------ his people

    /** mezo-x6oa: one line per person, newest mention first, and none of the notes kept about them. */
    @Test
    void people_shouldBeOneLineEach_newestMentionFirst() {
        var anna = personPopulator.createPerson(owner, "Anna");
        var zita = personPopulator.createPerson(owner, "Zita");
        personPopulator.createCandidate(owner, "Jelölt Jenő", "extractor");
        Instant now = Instant.now();
        mentionPopulator.createMention(owner, anna.getId(), now.minus(Duration.ofDays(2)), "positive");
        mentionPopulator.createMention(owner, zita.getId(), now.minus(Duration.ofHours(1)), "positive");
        mentionPopulator.createMention(owner, zita.getId(), now.minus(Duration.ofDays(1)), "positive");

        assertThat(render(today)).contains("[Emberek] (aktív kör, utolsó említés szerint, max 12)\n"
                + "Zita — Mentee · teszt · 2× e héten · még kevés hét az irányhoz\n"
                + "Anna — Mentee · teszt · 1× e héten · még kevés hét az irányhoz\n")
            .doesNotContain("Jelölt Jenő", "Teszt személy.", "Teszt fact", "Havi 1:1", "Marcika");
    }

    // ------------------------------------------------------------------ helpers

    private String render(LocalDate day) {
        return assembler.render(AiFeature.CHAT, owner, day, OpenAreas.ALL);
    }

    /** The lines of one day: from its heading to the next blank line. */
    private static String day(String text, LocalDate day) {
        int from = text.indexOf("\n" + day + ", ");
        assertThat(from).as("the day " + day + " in\n" + text).isNotNegative();
        int to = text.indexOf("\n\n", from + 1);
        return to < 0 ? text.substring(from) : text.substring(from, to);
    }

    private static String fuelLine(String text) {
        return text.lines().filter(l -> l.startsWith("[Mai üzemanyag]")).findFirst().orElseThrow();
    }

    /** One block with a workout on each of the days; the first one is returned. */
    private WorkoutSessionEntity gymDays(LocalDate... days) {
        var meso = trainPopulator.createMesocycle(owner, "Hipertrófia blokk", "active");
        return Stream.of(days).map(day -> {
            WorkoutSessionEntity template =
                trainPopulator.createWorkoutSession(owner, meso.getId(), label(day), "upper", 0, "planned");
            trainPopulator.createExercise(owner, template.getId(), "Fekvenyomás", 0);
            return template;
        }).toList().getFirst();
    }

    private void skipLunch() {
        plannedSkipPopulator.create(owner, today, PlannedSkipEntity.Kind.MEAL, null, null, "lunch#1",
            PlannedSkipEntity.Reason.NOT_HUNGRY);
    }

    /** 0=Hét..6=Vas (schedule-slot convention). */
    private static int dayOfWeek(LocalDate day) {
        return day.getDayOfWeek().getValue() - 1;
    }

    private static String label(LocalDate day) {
        return WorkoutService.HU_DAY_LABELS.get(dayOfWeek(day));
    }

    /** A block with a run on every day of its first week and nothing planned after it. */
    private void runningBlock(LocalDate start) {
        var block = runningPopulator.createBlockWithSessions(owner, "Sprint blokk", "active", 2, 7);
        block.setStartDate(start);
        block.setEndDate(start.plusWeeks(2).minusDays(1));
        block.setStructure(new RunningBlockStructure(
            block.getStructure().weeks().stream().filter(w -> w.weekNumber() == 1).toList()));
        runningBlockRepository.saveAndFlush(block);
    }
}
