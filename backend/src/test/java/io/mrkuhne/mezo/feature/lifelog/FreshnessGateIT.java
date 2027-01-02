package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.config.FreshnessProperties;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent.Change;
import io.mrkuhne.mezo.feature.lifelog.port.LearningPausePort;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText;
import io.mrkuhne.mezo.feature.lifelog.repository.AiOutputStateRepository;
import io.mrkuhne.mezo.feature.lifelog.service.AiOutputStates;
import io.mrkuhne.mezo.feature.lifelog.service.FreshnessGate;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;

/**
 * A stored text follows what the owner logs, edits or deletes later: once, a few minutes after the last change, and
 * only when something it tells about really changed (mezo-r36n9.585). The facts and the state are real; the texts are
 * two small ones written by the test, one a day and one a week.
 */
@Transactional
@Import(FactSamples.class)
class FreshnessGateIT extends AbstractIntegrationTest {

    @Autowired private FactSamples samples;
    @Autowired private LifeContext context;
    @Autowired private AiOutputStates states;
    @Autowired private AiOutputStateRepository repository;
    @Autowired private LearningPausePort pauses;
    @Autowired private OwnerClock clock;
    @Autowired private UserPopulator users;
    @Autowired private PlatformTransactionManager transactions;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private HabitPopulator habits;
    @MockitoSpyBean private io.mrkuhne.mezo.feature.meal.service.WaterFactReader water;

    private final Credit credit = new Credit();
    private UUID owner;
    private LocalDate today;
    private LocalDate yesterday;
    private Text daily;
    private Text weekly;
    private Text aboutTheWeekBefore;

    @BeforeEach
    void anOwner() {
        owner = samples.owner();
        today = clock.today();
        yesterday = today.minusDays(1);
        daily = new Text(AiFeature.DAY_REVIEW, 0);
        weekly = new Text(AiFeature.WEEKLY_REVIEW, 6);
        aboutTheWeekBefore = new Text(AiFeature.WEEKLY_SUGGESTION, -1);
    }

    @Test
    void sameFactsNoCall() {
        written(daily, yesterday);
        changed(FactType.WATER, yesterday);
        waited(Duration.ofMinutes(11));

        gate().rewriteDue();

        assertThat(daily.calls).isEmpty();
        assertThat(marked()).isZero();
    }

    @Test
    void lateFactRewritesOnce() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);

        gate().rewriteDue();
        gate().rewriteDue();

        assertThat(daily.calls).containsExactly(yesterday);
        assertThat(daily.texts.get(yesterday)).contains("Víz: 0,7 l");
        assertThat(marked()).isZero();
    }

    /** The night settles what was left open, and the app ticks what it worked out from another log: nothing he did. */
    @Test
    void aHabitThatSettlesByItselfRewritesNothing() {
        List<HabitDayEntity> open = habits.pendingDay(owner, yesterday);
        written(daily, yesterday);
        open.getFirst().setStatus(HabitDayEntity.STATUS_MISSED);
        open.getLast().setStatus(HabitDayEntity.STATUS_DONE);
        open.getLast().setSource(HabitDayEntity.SOURCE_DERIVED);
        open.getLast().setDoneAt(Instant.now());
        changed(FactType.HABIT, yesterday);
        waited(Duration.ofMinutes(11));

        gate().rewriteDue();

        assertThat(daily.calls).isEmpty();
        assertThat(marked()).isZero();
    }

    @Test
    void aHabitHeTicksLateRewrites() {
        List<HabitDayEntity> open = habits.pendingDay(owner, yesterday);
        written(daily, yesterday);
        open.getFirst().setStatus(HabitDayEntity.STATUS_DONE);
        open.getFirst().setSource(HabitDayEntity.SOURCE_MANUAL);
        open.getFirst().setDoneAt(Instant.now());
        changed(FactType.HABIT, yesterday);
        waited(Duration.ofMinutes(11));

        gate().rewriteDue();

        assertThat(daily.calls).containsExactly(yesterday);
    }

    @Test
    void threeLogsInARowOneCall() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);
        log(FactType.WEIGHT, yesterday);
        log(FactType.MEAL, yesterday);

        gate().rewriteDue();

        assertThat(daily.calls).containsExactly(yesterday);
        assertThat(daily.texts.get(yesterday)).contains("Víz: 0,7 l").contains("Csirkemell").contains("81,2 kg");
    }

    @Test
    void withinTenMinutesNothing() {
        written(daily, yesterday);
        samples.facts(yesterday).get(FactType.WATER).accept(owner);
        changed(FactType.WATER, yesterday);
        waited(Duration.ofMinutes(9));

        gate().rewriteDue();
        assertThat(daily.calls).isEmpty();

        waited(Duration.ofMinutes(11));
        gate().rewriteDue();
        assertThat(daily.calls).containsExactly(yesterday);
    }

    @Test
    void aLaterChangeStartsTheWaitAgain() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);
        gate().onFactsChanged(event(Change.of(FactType.WEIGHT, yesterday, yesterday)));

        gate().rewriteDue();

        assertThat(daily.calls).isEmpty();
    }

    /** The day is read, the model writes for half a minute, and he logs a glass of water meanwhile. */
    @Test
    void aLogDuringTheFirstWritingIsNotMissed() {
        RenderedContext read = daily.context(owner, yesterday);
        samples.facts(yesterday).get(FactType.WATER).accept(owner);
        changed(FactType.WATER, yesterday);
        daily.texts.put(yesterday, read.text());
        states.written(owner, AiFeature.DAY_REVIEW, yesterday, read.fingerprint());
        waited(Duration.ofMinutes(11));

        gate().rewriteDue();

        assertThat(daily.texts.get(yesterday)).contains("Víz: 0,7 l");
    }

    @Test
    void unwatchedFactNothing() {
        written(daily, yesterday);
        samples.facts(yesterday).get(FactType.PLANNED_SESSION).accept(owner);

        gate().onFactsChanged(event(Change.of(FactType.PLANNED_SESSION, yesterday, yesterday)));

        assertThat(marked()).isZero();
    }

    /** The phone sends last week's steps together with what he logs now: the days between did not change. */
    @Test
    void whatAnotherKindDidOnTheDayDoesNotTouchTheText() {
        written(daily, yesterday);

        gate().onFactsChanged(event(Change.of(FactType.PLANNED_SESSION, yesterday, yesterday),
            Change.of(FactType.MEAL, yesterday.minusDays(6), yesterday.minusDays(6)),
            Change.of(FactType.MEAL, today, today), Change.of(StandingType.GOAL)));

        assertThat(marked()).isZero();
    }

    @Test
    void anotherDayIsNotTouched() {
        written(daily, yesterday);
        written(daily, yesterday.minusDays(3));

        changed(FactType.WATER, yesterday.minusDays(3));

        assertThat(markedDays()).containsExactly(yesterday.minusDays(3));
    }

    @Test
    void aChangeOfAnyDayOfTheWeekMarksTheWeeklyText() {
        LocalDate monday = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).minusWeeks(1);
        written(weekly, monday);
        log(FactType.WATER, monday.plusDays(6));

        gate().rewriteDue();

        assertThat(weekly.calls).containsExactly(monday);
        assertThat(weekly.texts.get(monday)).contains("Víz: 0,7 l");
    }

    /** The suggestion of a week is written from the days before its Monday; those are the days it has to follow. */
    @Test
    void aTextAboutTheDaysBeforeItsOwnPeriodFollowsThoseDays() {
        LocalDate monday = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        written(aboutTheWeekBefore, monday);
        log(FactType.WATER, monday.minusDays(2));

        gate().rewriteDue();

        assertThat(aboutTheWeekBefore.calls).containsExactly(monday);
        assertThat(aboutTheWeekBefore.texts.get(monday)).contains("Víz: 0,7 l");
    }

    @Test
    void aTextIsLeftAloneWhenTheDaysItTellsAboutArePaused() {
        LocalDate monday = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        written(aboutTheWeekBefore, monday);
        log(FactType.WATER, monday.minusDays(2));
        paused(monday.minusDays(8), monday);

        gate().rewriteDue();

        assertThat(aboutTheWeekBefore.calls).isEmpty();
        assertThat(marked()).isZero();
    }

    @Test
    void aChangeWithoutADayMarksEveryTextThatIsStillKeptFresh() {
        written(daily, yesterday);
        written(daily, yesterday.minusDays(5));

        gate().onFactsChanged(event(Change.of(FactType.SPORT, null, null)));

        assertThat(marked()).isEqualTo(2);
    }

    @Test
    void fifteenDaysOldNothing() {
        LocalDate old = today.minusDays(15);
        LocalDate last = today.minusDays(14);
        written(daily, old);
        written(daily, last);
        log(FactType.WATER, old);
        log(FactType.WATER, last);

        gate().rewriteDue();

        assertThat(daily.calls).containsExactly(last);
        assertThat(marked()).isZero();
    }

    @Test
    void todaysTextWaitsForThePageOrForTheEndOfTheDay() {
        written(daily, today);
        log(FactType.WATER, today);

        gate().rewriteDue();

        assertThat(daily.calls).isEmpty();
        assertThat(marked()).as("the late log is not forgotten").isEqualTo(1);
    }

    @Test
    void capLeavesTheRestForTomorrowNewestFirst() {
        for (int days = 1; days <= 4; days++) {
            written(daily, today.minusDays(days));
            log(FactType.WATER, today.minusDays(days));
        }

        gate(2).rewriteDue();
        gate(2).rewriteDue();

        assertThat(daily.calls).containsExactly(today.minusDays(1), today.minusDays(2));
        assertThat(marked()).isEqualTo(2);

        jdbc.update("update ai_output_state set tried_on = tried_on - 1 where tried_on is not null");
        gate(2).rewriteDue();
        assertThat(daily.calls).containsExactly(today.minusDays(1), today.minusDays(2), today.minusDays(3), today.minusDays(4));
    }

    @Test
    void factChangedWhileWritingIsNotSaved() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);
        String before = daily.texts.get(yesterday);
        daily.meanwhile = () -> {
            samples.facts(yesterday).get(FactType.WEIGHT).accept(owner);
            changed(FactType.WEIGHT, yesterday);
        };

        gate().rewriteDue();
        assertThat(daily.texts.get(yesterday)).isEqualTo(before);
        assertThat(marked()).isEqualTo(1);

        daily.meanwhile = () -> { };
        waited(Duration.ofMinutes(11));
        gate().rewriteDue();
        assertThat(daily.texts.get(yesterday)).contains("81,2 kg");
    }

    /** He asked for a new one himself while this one was being written: his is the one that stays. */
    @Test
    void aTextWrittenMeanwhileIsNotOverwritten() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);
        daily.meanwhile = () -> {
            written(daily, yesterday);
            daily.texts.put(yesterday, "az övé");
        };

        gate().rewriteDue();

        assertThat(daily.calls).containsExactly(yesterday);
        assertThat(daily.texts.get(yesterday)).isEqualTo("az övé");
    }

    @Test
    void failedCallKeepsTheOldText() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);
        String before = daily.texts.get(yesterday);
        daily.broken = true;

        for (int i = 0; i < 5; i++) {
            gate().rewriteDue();
            waited(Duration.ofMinutes(11));
        }
        assertThat(daily.calls).as("three tries a day").hasSize(3);
        assertThat(daily.texts.get(yesterday)).isEqualTo(before);

        jdbc.update("update ai_output_state set tried_on = tried_on - 1");
        daily.broken = false;
        gate().rewriteDue();
        assertThat(daily.texts.get(yesterday)).contains("Víz: 0,7 l");
    }

    @Test
    void aModelThatThrowsStopsNobodyElse() {
        written(daily, yesterday);
        LocalDate monday = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).minusWeeks(1);
        written(weekly, monday);
        log(FactType.WATER, monday.plusDays(6));
        log(FactType.WATER, yesterday);
        daily.meanwhile = () -> {
            throw new UnsupportedOperationException("model down");
        };

        gate().rewriteDue();

        assertThat(weekly.calls).containsExactly(monday);
    }

    @Test
    void failingReaderDoesNotRewrite() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);
        org.mockito.Mockito.doThrow(new UnsupportedOperationException("water is down")).when(water)
            .read(org.mockito.ArgumentMatchers.any(), org.mockito.ArgumentMatchers.any(), org.mockito.ArgumentMatchers.any());

        gate().rewriteDue();
        assertThat(daily.calls).isEmpty();
        assertThat(marked()).isEqualTo(1);

        org.mockito.Mockito.reset(water);
        gate().rewriteDue();
        assertThat(daily.calls).containsExactly(yesterday);
    }

    @Test
    void deletedFactRewrites() {
        samples.facts(yesterday).get(FactType.WATER).accept(owner);
        written(daily, yesterday);
        assertThat(daily.texts.get(yesterday)).contains("Víz: 0,7 l");
        jdbc.update("update water_log set is_deleted = true where created_by = ?", owner);
        changed(FactType.WATER, yesterday);
        waited(Duration.ofMinutes(11));

        gate().rewriteDue();

        assertThat(daily.texts.get(yesterday)).doesNotContain("Víz: 0,7 l");
    }

    @Test
    void noTextNoRewrite() {
        log(FactType.WATER, yesterday);
        gate().rewriteDue();
        assertThat(daily.calls).isEmpty();

        written(daily, yesterday);
        log(FactType.WEIGHT, yesterday);
        daily.texts.clear();
        gate().rewriteDue();
        assertThat(daily.calls).as("it was deleted since").isEmpty();
        assertThat(marked()).isZero();
    }

    @Test
    void goalChangeRewritesNoClosedDay() {
        written(daily, yesterday);

        gate().onFactsChanged(event(Change.of(StandingType.GOAL), Change.of(StandingType.TARGETS)));

        assertThat(marked()).isZero();
    }

    @Test
    void noCreditNoRewrite() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);
        credit.allowed = false;

        gate().rewriteDue();
        assertThat(daily.calls).isEmpty();
        assertThat(credit.asked).containsExactly(CreditFeature.BASE_AI);
        assertThat(daily.reads).as("the job looks every minute: the facts are not read in vain").isEqualTo(1);

        credit.allowed = true;
        gate().rewriteDue();
        assertThat(daily.calls).containsExactly(yesterday);
        assertThat(credit.spent).as("bought credits are never spent").isZero();
    }

    @Test
    void textFromBeforeTheDeployIsStockedNotRewritten() {
        daily.texts.put(yesterday, "a text nobody noted the facts of");
        samples.facts(yesterday).get(FactType.WATER).accept(owner);

        gate().rewriteDue();
        assertThat(daily.calls).isEmpty();

        log(FactType.WEIGHT, yesterday);
        gate().rewriteDue();
        assertThat(daily.calls).as("what comes after is followed").containsExactly(yesterday);
    }

    @Test
    void factsSignedInAnOlderFormAreStockedAgain() {
        written(daily, yesterday);
        jdbc.update("update ai_output_state set form = '0', fingerprint = 'something else'");

        gate().rewriteDue();
        changed(FactType.WATER, yesterday);
        waited(Duration.ofMinutes(11));
        gate().rewriteDue();

        assertThat(daily.calls).isEmpty();
    }

    @Test
    void aTextWrittenWhileAReaderWasDownIsWrittenAgain() {
        daily.texts.put(yesterday, "without the water");
        states.written(owner, AiFeature.DAY_REVIEW, yesterday, null);
        waited(Duration.ofMinutes(11));

        gate().rewriteDue();

        assertThat(daily.calls).containsExactly(yesterday);
    }

    @Test
    void pausedDayIsLeftAlone() {
        written(daily, yesterday);
        log(FactType.WATER, yesterday);
        paused(yesterday.minusDays(1), today);
        assertThat(pauses.pausedDays(owner, yesterday, yesterday)).containsExactly(yesterday);

        gate().rewriteDue();

        assertThat(daily.calls).isEmpty();
        assertThat(marked()).isZero();
    }

    @Test
    void anotherOwnersTextIsNotTouched() {
        UUID other = users.createUser().getId();
        daily.texts.put(yesterday, "theirs");
        states.written(other, AiFeature.DAY_REVIEW, yesterday, "print");
        jdbc.update("update ai_output_state set changed_at = null");

        changed(FactType.WATER, yesterday);

        assertThat(marked()).isZero();
    }

    /** Nothing is learned from the start of one day until the start of another. */
    private void paused(LocalDate from, LocalDate until) {
        jdbc.update("insert into learning_pause (created_by, started_at, ended_at, duration_choice)"
            + " values (?, ?, ?, 'UNTIL_RESUMED')", owner,
            java.sql.Timestamp.from(clock.startOf(from)), java.sql.Timestamp.from(clock.startOf(until)));
    }

    /** What the feature does when it writes the text for the first time. */
    private void written(Text text, LocalDate period) {
        RenderedContext facts = text.context(owner, period);
        text.texts.put(period, facts.text());
        states.written(owner, text.feature(), period, facts.fingerprint());
        jdbc.update("update ai_output_state set changed_at = null where ai_feature = ? and period_start = ?"
            + " and fingerprint is not null", text.feature().name(), period);
    }

    /** A late log, long enough ago for the wait to be over. */
    private void log(FactType type, LocalDate day) {
        samples.facts(day).get(type).accept(owner);
        changed(type, day);
        waited(Duration.ofMinutes(11));
    }

    private void changed(FactType type, LocalDate day) {
        gate().onFactsChanged(event(Change.of(type, day, day)));
    }

    private void waited(Duration since) {
        jdbc.update("update ai_output_state set changed_at = ? where changed_at is not null",
            java.sql.Timestamp.from(Instant.now().minus(since)));
    }

    private FactsChangedEvent event(Change... changes) {
        return new FactsChangedEvent(owner, Set.of(changes));
    }

    private int marked() {
        return markedDays().size();
    }

    private List<LocalDate> markedDays() {
        return jdbc.queryForList("select period_start from ai_output_state where changed_at is not null", LocalDate.class);
    }

    private FreshnessGate gate() {
        return gate(20);
    }

    private FreshnessGate gate(int aDay) {
        return new FreshnessGate(List.of(daily, weekly, aboutTheWeekBefore), states, repository, pauses, credit, clock,
            new FreshnessProperties(Duration.ofMinutes(10), aDay), transactions);
    }

    /** A text that is nothing but its facts. */
    private final class Text implements RewritableText {

        private final AiFeature feature;
        private final int lastDay;
        private final Map<LocalDate, String> texts = new TreeMap<>();
        private final List<LocalDate> calls = new ArrayList<>();
        private Runnable meanwhile = () -> { };
        private int reads;
        private boolean broken;

        private Text(AiFeature feature, int lastDay) {
            this.feature = feature;
            this.lastDay = lastDay;
        }

        @Override
        public AiFeature feature() {
            return feature;
        }

        @Override
        public List<StoredText> stored(LocalDate since) {
            return texts.keySet().stream().filter(day -> !day.isBefore(since)).map(day -> new StoredText(owner, day)).toList();
        }

        @Override
        public LocalDate lastDay(LocalDate periodStart) {
            return periodStart.plusDays(lastDay);
        }

        @Override
        public CreditFeature credit(UUID user, LocalDate periodStart) {
            return CreditFeature.BASE_AI;
        }

        @Override
        public RenderedContext context(UUID user, LocalDate periodStart) {
            reads++;
            return context.assemble(user, feature.profile().orElseThrow(), lastDay(periodStart));
        }

        @Override
        public Optional<Runnable> write(UUID user, LocalDate periodStart, RenderedContext facts) {
            calls.add(periodStart);
            meanwhile.run();
            return broken ? Optional.empty() : Optional.of(() -> texts.put(periodStart, facts.text()));
        }
    }

    private static final class Credit implements AiCreditGate {

        private final List<CreditFeature> asked = new ArrayList<>();
        private boolean allowed = true;
        private int spent;

        @Override
        public Use use(UUID userId, CreditFeature feature, boolean pay, String sourceKey, LocalDate today) {
            spent++;
            return Use.CREDIT;
        }

        @Override
        public boolean allowsBackground(UUID userId, CreditFeature feature, LocalDate day) {
            asked.add(feature);
            return allowed;
        }

        @Override
        public boolean allowsNightUpkeep(UUID userId, LocalDate day) {
            return allowed;
        }

        @Override
        public boolean gatingEnabled() {
            return true;
        }
    }
}
