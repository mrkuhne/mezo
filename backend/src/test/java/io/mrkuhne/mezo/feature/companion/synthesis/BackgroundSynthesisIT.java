package io.mrkuhne.mezo.feature.companion.synthesis;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.reflection.service.KnowledgeRecheckService;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.FactMergeLedgerRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.repository.PeriodSummaryRepository;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryJob;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactChangedEvent;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.PeriodSummaryService;
import io.mrkuhne.mezo.feature.companion.service.merge.FactMergeJudge;
import io.mrkuhne.mezo.feature.companion.service.merge.FactMergeService;
import io.mrkuhne.mezo.feature.companion.service.synthesis.EndedFactSweep;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.event.ApplicationEvents;
import org.springframework.test.context.event.RecordApplicationEvents;

/**
 * Atlas 3.2 (mezo-r36n9.485.10, {@code background-synthesis} on): the background acts on change. Summaries follow
 * late data within a nightly bound, a rerun on unchanged data costs no model call and changes no row, a paused day is
 * left alone, the merge asks the judge only about a changed group and never merges an ended fact, an ended fact is
 * announced once, and no background write survives an owner's change that landed while the model was answering.
 * Not transactional: the jobs commit on their own.
 */
@ActiveProfiles("companion-fake")
@RecordApplicationEvents
@Import(BackgroundSynthesisIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.techcore.cron.daily-summary-job.enabled=true",
    "mezo.companion.summary.catch-up-days=3",
    "mezo.companion.atlas.background-synthesis=true",
    "mezo.companion.atlas.synthesis-budget.refresh-days=30",
    "mezo.companion.atlas.synthesis-budget.refresh-per-night=5",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.trust-fence=true",
    "mezo.feature.knowledge-graph.enabled=true",
    "mezo.feature.people.enabled=true",
    "mezo.companion.reflection.notice.quiet-from=00:00",
    "mezo.companion.reflection.notice.quiet-to=00:00"
})
class BackgroundSynthesisIT extends AbstractIntegrationTest {

    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    @Autowired private DailySummaryJob job;
    @Autowired private DailySummaryRepository dailySummaries;
    @Autowired private PeriodSummaryRepository periodSummaries;
    @Autowired private FactMergeService merge;
    @Autowired private FactMergeLedgerRepository mergeLedger;
    @Autowired private KnowledgeFactRepository facts;
    @Autowired private KnowledgeFactService factService;
    @Autowired private KnowledgeRecheckService recheck;
    @Autowired private PatternRepository patterns;
    @Autowired private EndedFactSweep endedFacts;
    @Autowired private UserPopulator users;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private WeightLogPopulator weights;
    @Autowired private DailySummaryPopulator summaryPopulator;
    @Autowired private PeriodSummaryPopulator periodPopulator;
    @Autowired private PatternPopulator patternPopulator;
    @Autowired private PausePopulator pauses;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private CountingLlm llm;
    @Autowired private io.mrkuhne.mezo.support.populator.AiConversationPopulator conversations;
    @Autowired private io.mrkuhne.mezo.support.populator.AiMessagePopulator messages;
    @Autowired private io.mrkuhne.mezo.feature.companion.reflection.service.ChatDaySignalService chatDaySignals;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.PersonExtractionService personExtraction;
    @Autowired private io.mrkuhne.mezo.feature.companion.graph.service.LifeEventExtractionService lifeEvents;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.PatternDetectionService patternDetection;
    @Autowired private io.mrkuhne.mezo.support.populator.SleepLogPopulator sleepLogs;
    @Autowired private io.mrkuhne.mezo.support.populator.MealPopulator meals;
    @Autowired private ApplicationEvents events;
    @Autowired @Qualifier("applicationTaskExecutor") private ThreadPoolTaskExecutor executor;

    private final LocalDate yesterday = LocalDate.now().minusDays(1);

    @BeforeEach
    void reset() {
        llm.reset();
    }

    // ---- summaries follow late data -------------------------------------------------------------------------------

    @Test
    void testNightly_shouldRewriteTheDaysSummary_whenSomethingWasLoggedForItLater() {
        UUID owner = users.createUser().getId();
        LocalDate day = yesterday.minusDays(6); // outside the 3-day catch-up window, inside the refresh window
        weights.createWeightLog(owner, day, new BigDecimal("80.0"));
        night(owner);
        DailySummaryEntity first = dailySummaries.findByCreatedByAndSummaryDate(owner, day).orElseThrow();
        assertThat(first.getInputDigest()).isNotNull();
        assertThat(first.getNarrative()).doesNotContain("késve beírt megjegyzés");

        checkIns.createCheckIn(owner, day, "20:00", 3, 3, "késve beírt megjegyzés");
        llm.reset();
        night(owner);

        DailySummaryEntity second = dailySummaries.findByCreatedByAndSummaryDate(owner, day).orElseThrow();
        assertThat(second.getId()).isNotEqualTo(first.getId());
        assertThat(second.getNarrative()).contains("késve beírt megjegyzés");
        assertThat(second.getInputDigest()).isNotEqualTo(first.getInputDigest());
        assertThat(llm.summaries.get()).isEqualTo(1);
        assertThat(count("select count(*) from daily_summary where created_by = ? and summary_date = ? and not is_deleted",
                owner, day)).isEqualTo(1);
    }

    @Test
    void testNightly_shouldOnlyTakeStock_whenASummaryWasWrittenBeforeTheSwitch() {
        UUID owner = users.createUser().getId();
        LocalDate day = yesterday.minusDays(5);
        weights.createWeightLog(owner, day, new BigDecimal("80.0"));
        DailySummaryEntity old = summaryPopulator.summary(owner, day, "A régi összefoglaló.");

        night(owner);

        DailySummaryEntity kept = dailySummaries.findByCreatedByAndSummaryDate(owner, day).orElseThrow();
        assertThat(kept.getId()).isEqualTo(old.getId());
        assertThat(kept.getNarrative()).isEqualTo("A régi összefoglaló.");
        assertThat(kept.getInputDigest()).isNotNull();
        assertThat(llm.summaries.get()).isZero();
    }

    @Test
    void testNightly_shouldHideTheSummary_whenTheDaysDataIsGone() {
        UUID owner = users.createUser().getId();
        LocalDate day = yesterday.minusDays(4);
        var weight = weights.createWeightLog(owner, day, new BigDecimal("80.0"));
        night(owner);
        assertThat(dailySummaries.findByCreatedByAndSummaryDate(owner, day)).isPresent();

        jdbc.update("update weight_log set is_deleted = true where id = ?", weight.getId());
        night(owner);

        assertThat(dailySummaries.findByCreatedByAndSummaryDate(owner, day)).isEmpty();
    }

    @Test
    void testNightly_shouldChangeNothingAndCallNoModel_whenRunTwiceOnUnchangedData() {
        UUID owner = users.createUser().getId();
        LocalDate week = yesterday.minusDays(8).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        weights.createWeightLog(owner, week, new BigDecimal("80.0"));
        weights.createWeightLog(owner, week.plusDays(1), new BigDecimal("80.2"));
        weights.createWeightLog(owner, yesterday, new BigDecimal("80.4"));
        periodPopulator.periodSummary(owner, PeriodSummaryEntity.GRANULARITY_WEEK, week);
        fact(owner, "Reggel kávét iszik.", null);
        fact(owner, "Este olvasni szokott.", null);
        night(owner);
        merge.runFor(owner);
        settle();
        String before = snapshot(owner);
        llm.reset();

        night(owner);
        merge.runFor(owner);
        settle();

        assertThat(llm.total.get()).as("model calls on the second run").isZero();
        assertThat(snapshot(owner)).isEqualTo(before);
    }

    @Test
    void testNightly_shouldRewriteAtMostTheNightlyBound_andLoseNoChangedDay() {
        UUID owner = users.createUser().getId();
        for (int i = 3; i < 23; i++) { // 20 days, all older than the catch-up window
            LocalDate day = yesterday.minusDays(i);
            weights.createWeightLog(owner, day, new BigDecimal("80.0"));
            summaryPopulator.summary(owner, day, "Elavult összefoglaló.");
        }
        jdbc.update("update daily_summary set input_digest = 'stale' where created_by = ?", owner);

        for (int nightNo = 1; nightNo <= 4; nightNo++) {
            llm.reset();
            night(owner);
            assertThat(llm.summaries.get()).as("rewrites on night " + nightNo).isEqualTo(5);
            assertThat(count("select count(*) from daily_summary where created_by = ? and not is_deleted"
                    + " and input_digest = 'stale'", owner)).isEqualTo(20 - 5L * nightNo);
        }
        llm.reset();
        night(owner);
        assertThat(llm.summaries.get()).isZero();
        assertThat(count("select count(*) from daily_summary where created_by = ? and not is_deleted", owner)).isEqualTo(20);
        assertThat(count("select count(*) from daily_summary where created_by = ? and not is_deleted"
                + " and narrative like 'ÖSSZEFOGLALÓ(%'", owner)).isEqualTo(20);
        // oldest first: the first night took the five oldest days
    }

    @Test
    void testNightly_shouldNeitherDigestNorRewrite_whenTheDayIsPaused() {
        UUID owner = users.createUser().getId();
        LocalDate day = yesterday.minusDays(5);
        weights.createWeightLog(owner, day, new BigDecimal("80.0"));
        night(owner);
        DailySummaryEntity first = dailySummaries.findByCreatedByAndSummaryDate(owner, day).orElseThrow();
        pauses.closed(owner, day.atTime(10, 0).atZone(ZONE).toInstant(), day.atTime(12, 0).atZone(ZONE).toInstant());
        checkIns.createCheckIn(owner, day, "20:00", 3, 3, "szünet alatt írt megjegyzés");
        llm.reset();

        night(owner);

        assertThat(llm.summaries.get()).isZero();
        assertThat(count("select count(*) from daily_summary where id = ? and input_digest = ?", first.getId(),
                first.getInputDigest())).isEqualTo(1);
    }

    @Test
    void testNightly_shouldRebuildTheWeekRung_whenOneOfItsDaysWasRewritten() {
        UUID owner = users.createUser().getId();
        LocalDate week = yesterday.minusDays(8).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        weights.createWeightLog(owner, week, new BigDecimal("80.0"));
        night(owner); // writes the day's summary
        PeriodSummaryEntity old = periodPopulator.periodSummary(owner, PeriodSummaryEntity.GRANULARITY_WEEK, week);
        night(owner); // a rung written before the switch: takes stock only
        assertThat(rung(owner, week).getId()).isEqualTo(old.getId());

        checkIns.createCheckIn(owner, week, "20:00", 3, 3, "késve beírt megjegyzés");
        llm.reset();
        night(owner);

        assertThat(rung(owner, week).getId()).isNotEqualTo(old.getId());
        assertThat(llm.rungs.get()).isEqualTo(1);
        llm.reset();
        night(owner);
        assertThat(llm.total.get()).isZero();
    }

    @Test
    void testNightly_shouldNotRewriteADay_whenOnlyTodaysReadingOfItChanged() {
        UUID owner = users.createUser().getId();
        LocalDate day = yesterday.minusDays(3);
        weights.createWeightLog(owner, day.minusDays(1), new BigDecimal("80.0"));
        meals.createMealWithItems(owner, day, "dinner",
                java.util.List.of(new io.mrkuhne.mezo.support.populator.MealPopulator.Line("Rakott krumpli", "500", "30", "45", "18", (short) 2)));
        night(owner);
        UUID written = dailySummaries.findByCreatedByAndSummaryDate(owner, day).orElseThrow().getId();

        // a new weigh-in on ANOTHER day: the fallback nutrition target of every past day follows the latest weight,
        // so the model's input for the meal day would read differently now — but nothing was logged for that day
        weights.createWeightLog(owner, yesterday, new BigDecimal("95.0"));
        llm.reset();
        night(owner);

        assertThat(dailySummaries.findByCreatedByAndSummaryDate(owner, day).orElseThrow().getId()).isEqualTo(written);
        assertThat(llm.summaries.get()).as("only the day of the new weigh-in is written").isEqualTo(1);
    }

    // ---- the merge acts on change ---------------------------------------------------------------------------------

    @Test
    void testMerge_shouldAskTheJudgeOnlyAboutAChangedGroup() {
        UUID owner = users.createUser().getId();
        KnowledgeFactEntity first = fact(owner, "Reggel kávét iszik.", null);
        fact(owner, "Este olvasni szokott.", null);

        merge.runFor(owner);
        merge.runFor(owner);
        assertThat(llm.judge.get()).as("an unchanged week asks nothing").isEqualTo(1);

        UpdateFactRequest edit = new UpdateFactRequest();
        edit.setFactText("Reggel teát iszik.");
        factService.update(owner, first.getId(), edit);
        merge.runFor(owner);
        assertThat(llm.judge.get()).as("a changed group is judged again").isEqualTo(2);
    }

    @Test
    void testMerge_shouldAskNothingTheWeekAfterAMerge() {
        UUID owner = users.createUser().getId();
        fact(owner, "Hétvégén később reggelizik.", null);
        fact(owner, "hétvégén később reggelizik", null);
        fact(owner, "Este olvasni szokott.", null);

        assertThat(merge.runFor(owner).merged()).isEqualTo(1);
        llm.reset();
        merge.runFor(owner);

        assertThat(llm.judge.get()).isZero();
    }

    @Test
    void testMerge_shouldNeverMergeAnEndedFactIntoACurrentOne() {
        UUID owner = users.createUser().getId();
        KnowledgeFactEntity ended = fact(owner, "Hétvégén később reggelizik.", yesterday.minusDays(3));
        KnowledgeFactEntity current = fact(owner, "hétvégén később reggelizik", null);

        assertThat(merge.runFor(owner)).isEqualTo(new FactMergeService.Outcome(0, 0));

        assertThat(facts.findById(ended.getId()).orElseThrow().getSupersededBy()).isNull();
        assertThat(facts.findById(current.getId()).orElseThrow().getReinforcementCount()).isZero();
        assertThat(llm.judge.get()).as("one current fact: nothing to judge").isZero();
    }

    @Test
    void testMerge_shouldRefuseThePlan_whenTheOwnerEditedAMemberWhileTheJudgeWasAnswering() {
        UUID owner = users.createUser().getId();
        KnowledgeFactEntity first = fact(owner, "Hétvégén később reggelizik.", null);
        KnowledgeFactEntity second = fact(owner, "hétvégén később reggelizik", null);
        llm.duringJudge.set(() -> {
            UpdateFactRequest edit = new UpdateFactRequest();
            edit.setFactText("Hétvégén már korán reggelizik.");
            factService.update(owner, second.getId(), edit);
        });

        assertThat(merge.runFor(owner)).isEqualTo(new FactMergeService.Outcome(0, 0));

        KnowledgeFactEntity corrected = facts.findById(second.getId()).orElseThrow();
        assertThat(corrected.getFactText()).isEqualTo("Hétvégén már korán reggelizik.");
        assertThat(corrected.isIncludeInPrompt()).isTrue();
        assertThat(corrected.getSupersededBy()).isNull();
        assertThat(facts.findById(first.getId()).orElseThrow().isIncludeInPrompt()).isTrue();
        assertThat(mergeLedger.findByCreatedByAndDeletedFalse(owner)).isEmpty();
    }

    @Test
    void testMerge_shouldRefuseThePlan_whenTheOwnerEditedAFactOfALaterGroupWhileAnEarlierOneWasJudged() {
        UUID owner = users.createUser().getId();
        inCategory(fact(owner, "Hétvégén később reggelizik.", null), "life");
        KnowledgeFactEntity later = inCategory(fact(owner, "hétvégén később reggelizik", null), "life");
        fact(owner, "Reggel kávét iszik.", null);   // the newer group (fuel) is judged first ...
        fact(owner, "Este olvasni szokott.", null);
        llm.duringJudge.set(() -> {                 // ... and while it is, he corrects a fact of the other group
            UpdateFactRequest edit = new UpdateFactRequest();
            edit.setFactText("Hétvégén már korán reggelizik.");
            factService.update(owner, later.getId(), edit);
        });

        assertThat(merge.runFor(owner)).isEqualTo(new FactMergeService.Outcome(0, 0));

        assertThat(llm.judge.get()).isEqualTo(2);
        KnowledgeFactEntity corrected = facts.findById(later.getId()).orElseThrow();
        assertThat(corrected.getFactText()).isEqualTo("Hétvégén már korán reggelizik.");
        assertThat(corrected.isIncludeInPrompt()).isTrue();
        assertThat(corrected.getSupersededBy()).isNull();
        assertThat(mergeLedger.findByCreatedByAndDeletedFalse(owner)).isEmpty();

        merge.runFor(owner);
        assertThat(llm.judge.get()).as("the refused group is asked about again, the settled one is not").isEqualTo(3);
    }

    @Test
    void testEngineRefute_shouldLeaveAFactTheOwnerConfirmed() {
        UUID owner = users.createUser().getId();
        KnowledgeFactEntity confirmed = fact(owner, "Stressz rontja az alvást.", null);
        confirmed.setOwnerConfirmedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        facts.saveAndFlush(confirmed);
        KnowledgeFactEntity plain = fact(owner, "Hétfőn a legerősebb.", null);

        factService.muteFromEngineRefute(owner, confirmed.getId());
        factService.muteFromEngineRefute(owner, plain.getId());

        assertThat(facts.findById(confirmed.getId()).orElseThrow().isIncludeInPrompt()).isTrue();
        assertThat(facts.findById(plain.getId()).orElseThrow().isIncludeInPrompt()).isFalse();
    }

    // ---- recheck: the stale-input guard ---------------------------------------------------------------------------

    @Test
    void testRecheck_shouldWriteNoDriftObservation_whenTheOwnerEditedTheFactWhileTheModelWasAnswering() {
        UUID owner = users.createUser().getId();
        PatternEntity row = patternPopulator.reflectionNoPlan(owner, PatternEntity.STATUS_CONFIRMED);
        KnowledgeFactEntity fact = fact(owner, "Reggelente fél liter vizet iszik.", null);
        row.setPromotedFactId(fact.getId());
        row = patternPopulator.save(row);
        // the owner's edit is another request: its own thread and transaction (the recheck's row transaction is open)
        llm.duringRecheck.set(() -> {
            Thread edit = new Thread(() -> {
                UpdateFactRequest request = new UpdateFactRequest();
                request.setFactText("Reggelente egy liter vizet iszik.");
                factService.update(owner, fact.getId(), request);
            });
            edit.start();
            try {
                edit.join(10_000);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            }
        });

        assertThat(recheck.runFor(owner)).isZero();

        assertThat(facts.findById(fact.getId()).orElseThrow().getFactText()).isEqualTo("Reggelente egy liter vizet iszik.");
        assertThat(patterns.findById(row.getId()).orElseThrow().getRecheckedAt()).isNull();
        assertThat(count("select count(*) from pattern where created_by = ? and pair_key like 'drift-%'", owner)).isZero();
    }

    // ---- ended facts ----------------------------------------------------------------------------------------------

    @Test
    void testEndedFactSweep_shouldAnnounceAnEndedFactOnce() {
        UUID owner = users.createUser().getId();
        KnowledgeFactEntity ended = fact(owner, "Januárban böjtöl.", yesterday.minusDays(2));
        KnowledgeFactEntity current = fact(owner, "Este olvasni szokott.", null);

        assertThat(endedFacts.run(owner)).isEqualTo(1);
        assertThat(endedFacts.run(owner)).isZero();

        assertThat(events.stream(KnowledgeFactChangedEvent.class).filter(e -> e.factId().equals(ended.getId()))).hasSize(1);
        assertThat(events.stream(KnowledgeFactChangedEvent.class).filter(e -> e.factId().equals(current.getId()))).isEmpty();
    }

    // ---- observations keep their uncertainty ----------------------------------------------------------------------

    @Test
    void testPicture_shouldRankALongUnseenObservationLastAndSaySo() {
        UUID owner = users.createUser().getId();
        KnowledgeFactEntity old = observation(owner, "Rossz alvás után kevesebbet edz.", 9, Instant.now().minus(200, ChronoUnit.DAYS));
        KnowledgeFactEntity fresh = observation(owner, "Hétfőn a legerősebb.", 1, Instant.now().minus(2, ChronoUnit.DAYS));

        String picture = factService.renderPromptBlock(owner);

        assertThat(picture.indexOf(fresh.getFactText())).isLessThan(picture.indexOf(old.getFactText()));
        assertThat(lineOf(picture, old.getFactText())).contains("régebbi megfigyelés");
        assertThat(lineOf(picture, fresh.getFactText())).doesNotContain("régebbi megfigyelés");
    }

    @Test
    void testPicture_shouldNotCallAnObservationOlder_whenItsPatternKeepsRecurring() {
        UUID owner = users.createUser().getId();
        // a confirmed pattern's detection stamp is frozen at the confirmation; that it still recurs shows on the fact
        KnowledgeFactEntity recurring = observation(owner, "Rossz alvás után kevesebbet edz.", 9, Instant.now().minus(200, ChronoUnit.DAYS));
        recurring.setLastReinforcedAt(Instant.now().minus(5, ChronoUnit.DAYS).truncatedTo(ChronoUnit.MICROS));
        facts.saveAndFlush(recurring);

        assertThat(factService.renderPromptBlock(owner)).doesNotContain("régebbi megfigyelés");
    }

    // ---- the nightly pattern detection never strengthens what the owner closed -------------------------------------

    private static final String STRESS_SLEEP = "checkin-stress~sleep-quality";

    @Test
    void testPatternDetection_shouldReinforceACurrentObservation_butNotAMutedOrEndedOne() {
        UUID current = users.createUser().getId();
        UUID muted = users.createUser().getId();
        UUID ended = users.createUser().getId();
        KnowledgeFactEntity currentFact = recurringObservation(current, fact -> { });
        KnowledgeFactEntity mutedFact = recurringObservation(muted, fact -> fact.setIncludeInPrompt(false));
        KnowledgeFactEntity endedFact = recurringObservation(ended, fact -> fact.setValidTo(LocalDate.now().minusDays(1)));

        patternDetection.detect(current);
        patternDetection.detect(muted);
        patternDetection.detect(ended);

        assertThat(facts.findById(currentFact.getId()).orElseThrow().getReinforcementCount()).isEqualTo(1);
        assertThat(facts.findById(mutedFact.getId()).orElseThrow().getReinforcementCount()).isZero();
        assertThat(facts.findById(endedFact.getId()).orElseThrow().getReinforcementCount()).isZero();
        assertThat(facts.findById(mutedFact.getId()).orElseThrow().getLastReinforcedAt()).isNull();
    }

    /** A confirmed stress-sleep pattern whose data recurs in the same direction, promoted to one observation. */
    private KnowledgeFactEntity recurringObservation(UUID owner, java.util.function.Consumer<KnowledgeFactEntity> state) {
        for (int i = 0; i < 10; i++) {
            LocalDate day = LocalDate.now().minusDays(1L + i);
            int stress = (i % 5) + 1;
            checkIns.createCheckIn(owner, day.minusDays(1), "08:00", 3, stress, null);
            sleepLogs.createSleepLog(owner, day, new java.math.BigDecimal("7.0"), 6 - stress);
        }
        KnowledgeFactEntity fact = fact(owner, "Stressz rontja az alvást.", null);
        fact.setSource(KnowledgeFactEntity.SOURCE_PATTERN);
        state.accept(fact);
        fact = facts.saveAndFlush(fact);
        PatternEntity pattern = patternPopulator.statistical(owner, STRESS_SLEEP, PatternEntity.STATUS_CONFIRMED);
        pattern.setPromotedFactId(fact.getId());
        patternPopulator.save(pattern);
        return fact;
    }

    // ---- assistant speculation is never evidence (every chat-reading background path) ------------------------------

    private static final String OWN_WORDS = "Tegnap Bencével ebédeltem a belvárosban.";
    private static final String SPECULATION = "Szerintem Bence titokban neheztel rád a költözés miatt.";

    /** A day with one thing he said and one thing Atlas guessed; returns the local day of the turn. */
    private LocalDate chatDay(UUID owner) {
        var conversation = conversations.conversation(owner);
        var said = messages.message(conversation, io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity.ROLE_USER, OWN_WORDS);
        messages.message(conversation, io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity.ROLE_ASSISTANT, SPECULATION);
        return LocalDate.ofInstant(said.getCreatedAt(), ZONE);
    }

    @Test
    void testChatDaySignal_shouldReadOnlyTheOwnersWords() {
        UUID owner = users.createUser().getId();
        LocalDate day = chatDay(owner);

        assertThat(chatDaySignals.extractDay(owner, day)).isPresent();

        assertThat(llm.inputs).anyMatch(input -> input.contains(OWN_WORDS));
        assertThat(llm.inputs).noneMatch(input -> input.contains("neheztel"));
    }

    @Test
    void testNightlyPersonExtraction_shouldReadOnlyTheOwnersWords() {
        UUID owner = users.createUser().getId();
        LocalDate day = chatDay(owner);

        personExtraction.extractFor(owner, day);

        assertThat(llm.inputs).anyMatch(input -> input.contains(OWN_WORDS));
        assertThat(llm.inputs).noneMatch(input -> input.contains("neheztel"));
    }

    @Test
    void testNightlyLifeEventExtraction_shouldNotReadTheChatAtAll() {
        UUID owner = users.createUser().getId();
        LocalDate day = chatDay(owner);
        summaryPopulator.summary(owner, day, "Nyugodt nap volt, este sétált egyet.");

        lifeEvents.extractFor(owner, day);

        assertThat(llm.inputs).anyMatch(input -> input.contains("este sétált egyet"));
        assertThat(llm.inputs).noneMatch(input -> input.contains("neheztel"));
    }

    // ---- helpers --------------------------------------------------------------------------------------------------

    private void night(UUID owner) {
        job.runFor(owner, yesterday);
    }

    private KnowledgeFactEntity fact(UUID owner, String text, LocalDate validTo) {
        KnowledgeFactEntity fact = new KnowledgeFactEntity();
        fact.setCreatedBy(owner);
        fact.setFactText(text);
        fact.setCategory("fuel");
        fact.setSource(KnowledgeFactEntity.SOURCE_CHAT);
        fact.setIncludeInPrompt(true);
        fact.setValidTo(validTo);
        return facts.saveAndFlush(fact);
    }

    private KnowledgeFactEntity inCategory(KnowledgeFactEntity fact, String category) {
        fact.setCategory(category);
        return facts.saveAndFlush(fact);
    }

    private KnowledgeFactEntity observation(UUID owner, String text, int reinforcement, Instant lastDetected) {
        KnowledgeFactEntity fact = fact(owner, text, null);
        fact.setSource(KnowledgeFactEntity.SOURCE_PATTERN);
        fact.setReinforcementCount(reinforcement);
        fact = facts.saveAndFlush(fact);
        PatternEntity pattern = patternPopulator.statistical(owner, "pair-" + UUID.randomUUID(), PatternEntity.STATUS_CONFIRMED);
        pattern.setPromotedFactId(fact.getId());
        pattern.setLastDetectedAt(lastDetected.truncatedTo(ChronoUnit.MICROS));
        patternPopulator.save(pattern);
        return fact;
    }

    private PeriodSummaryEntity rung(UUID owner, LocalDate week) {
        return periodSummaries.findByCreatedByAndGranularityAndPeriodStart(owner, PeriodSummaryEntity.GRANULARITY_WEEK, week)
                .orElseThrow();
    }

    private long count(String sql, Object... args) {
        Long n = jdbc.queryForObject(sql, Long.class, args);
        return n == null ? 0 : n;
    }

    private static String lineOf(String block, String text) {
        return block.lines().filter(line -> line.contains(text)).findFirst().orElseThrow();
    }

    /** Every row the synthesis may write for this owner, timestamps included. */
    private String snapshot(UUID owner) {
        StringBuilder out = new StringBuilder();
        for (String table : new String[] {"daily_summary", "period_summary", "memory_synthesis_state", "knowledge_fact",
            "learned_fact", "fact_merge_ledger", "memory_embedding"}) {
            out.append(table).append('=').append(jdbc.queryForObject("select coalesce(md5(string_agg(t::text, '|' order by"
                    + " t::text)), '-') from " + table + " t where created_by = ?", String.class, owner)).append('\n');
        }
        out.append("memory_item=").append(jdbc.queryForObject("select coalesce(md5(string_agg(id::text || state, '|'"
                + " order by id)), '-') from memory_item where created_by = ?", String.class, owner));
        return out.toString();
    }

    /** After-commit hops (projection, graph sync) run on the task executor: wait until it is idle. */
    private void settle() {
        int quiet = 0;
        for (int i = 0; i < 400 && quiet < 5; i++) {
            quiet = executor.getActiveCount() == 0 && executor.getThreadPoolExecutor().getQueue().isEmpty() ? quiet + 1 : 0;
            try {
                Thread.sleep(25);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                return;
            }
        }
    }

    /** The fake model, counting the background calls and able to let something happen while it "answers". */
    static class CountingLlm extends FakeCompanionLlm {
        final AtomicInteger total = new AtomicInteger();
        final AtomicInteger summaries = new AtomicInteger();
        final AtomicInteger rungs = new AtomicInteger();
        final AtomicInteger judge = new AtomicInteger();
        final AtomicReference<Runnable> duringJudge = new AtomicReference<>();
        final AtomicReference<Runnable> duringRecheck = new AtomicReference<>();
        /** Every user message a background call sent to the model. */
        final java.util.List<String> inputs = new java.util.concurrent.CopyOnWriteArrayList<>();

        void reset() {
            total.set(0);
            summaries.set(0);
            rungs.set(0);
            judge.set(0);
            duringJudge.set(null);
            duringRecheck.set(null);
            inputs.clear();
        }

        @Override
        public String complete(String systemPrompt, String userMessage) {
            total.incrementAndGet();
            inputs.add(userMessage);
            if (systemPrompt.startsWith(DailySummaryService.SUMMARY_MARKER)) {
                summaries.incrementAndGet();
            }
            if (systemPrompt.startsWith(PeriodSummaryService.WEEKLY_MARKER)
                    || systemPrompt.startsWith(PeriodSummaryService.MONTHLY_MARKER)) {
                rungs.incrementAndGet();
            }
            return super.complete(systemPrompt, userMessage);
        }

        @Override
        public String completeSmart(String systemPrompt, String userMessage) {
            total.incrementAndGet();
            inputs.add(userMessage);
            if (systemPrompt.startsWith(FactMergeJudge.MARKER)) {
                judge.incrementAndGet();
                run(duringJudge);
            }
            if (systemPrompt.startsWith(KnowledgeRecheckService.RECHECK_MARKER)) {
                run(duringRecheck);
            }
            return super.completeSmart(systemPrompt, userMessage);
        }

        private static void run(AtomicReference<Runnable> hook) {
            Runnable work = hook.getAndSet(null);
            if (work != null) {
                work.run();
            }
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean
        @Primary
        CountingLlm countingLlm() {
            return new CountingLlm();
        }
    }
}
