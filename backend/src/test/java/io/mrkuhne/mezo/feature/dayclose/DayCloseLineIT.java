package io.mrkuhne.mezo.feature.dayclose;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.DayCloseRequest;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.dayclose.service.DayCloseService;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.RecordingCompanionLlm;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import jakarta.persistence.EntityManager;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/** What Atlas's evening sentence and the one after a check-in know of the day, and when they are written again. */
@Transactional
@ActiveProfiles("companion-fake")
@Import({FactSamples.class, RecordingCompanionLlm.class})
class DayCloseLineIT extends AbstractIntegrationTest {

    @Autowired private DayCloseService service;
    @Autowired private FactSamples samples;
    @Autowired private RecordingCompanionLlm recorder;
    @Autowired private IntentionPopulator intentions;
    @Autowired private EntityManager em;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);
    private UUID user;

    @BeforeEach
    void setUp() {
        user = samples.owner();
        recorder.forget();
    }

    @Test
    void theEveningSentenceKnowsTheWholeDay_andIsWrittenOnce() {
        log(FactType.MEAL, today);
        log(FactType.SPORT, today);
        close(today);

        service.dayLine(user, today);
        service.dayLine(user, today);

        assertThat(prompts()).singleElement().asString().contains("Csirkemell", "síelés", "esti energia");
    }

    @Test
    void theEveningSentenceIsWrittenAgain_whenHeLogsSomethingForThatDay() {
        close(today);
        service.dayLine(user, today);

        log(FactType.MEAL, today);
        service.dayLine(user, today);
        service.dayLine(user, today);

        assertThat(prompts()).hasSize(2);
        assertThat(prompts().getLast()).contains("Csirkemell");
    }

    @Test
    void theOldSentenceStands_whenTheNewOneCannotBeWritten() {
        close(today);
        String first = service.dayLine(user, today);

        intentions.focus(user, today, FakeCompanionLlm.FAIL_COMPLETE);
        em.flush();

        assertThat(service.dayLine(user, today)).isEqualTo(first);
        assertThat(prompts()).as("it was asked for").hasSize(2);
    }

    /** The phone sends the evening's journal entry after the close, and the watch its steps all night. */
    @Test
    void theEveningSentenceStands_whenOnlyTheJournalOrTheStepsArrive() {
        close(today);
        service.dayLine(user, today);

        log(FactType.JOURNAL, today);
        log(FactType.DAILY_METRIC, today);
        service.dayLine(user, today);

        assertThat(prompts()).hasSize(1);
    }

    /** Only yesterday's and today's sentence follows the log: paging back must not start a call per day. */
    @Test
    void anOlderSentenceStands() {
        LocalDate older = today.minusDays(3);
        close(older);
        service.dayLine(user, older);

        log(FactType.MEAL, older);
        service.dayLine(user, older);

        assertThat(prompts()).hasSize(1);
    }

    @Test
    void theSentenceAfterACheckInKnowsTheDayUpToThatHour() {
        log(FactType.CHECK_IN, today);
        log(FactType.SLEEP, today);
        log(FactType.MEAL, today);
        log(FactType.PLANNED_SESSION, today);

        service.checkInLine(user, today, "08:00");
        service.checkInLine(user, today, "08:00");

        assertThat(prompts()).singleElement().asString().contains("7 óra", "19:30").doesNotContain("Csirkemell");
    }

    /** One sentence about how he is at that hour: his weight goal and his targets only drew it away. */
    @Test
    void theSentenceAfterACheckInLeavesHisGoalsOut() {
        log(FactType.CHECK_IN, today);
        log(FactType.SLEEP, today);
        samples.standing(today).get(StandingType.GOAL).accept(user);
        samples.standing(today).get(StandingType.TARGETS).accept(user);
        em.flush();
        recorder.forget();

        service.checkInLine(user, today, "08:00");

        assertThat(prompts()).singleElement().asString().contains("7 óra").doesNotContain("Ami most érvényes");
    }

    /** The water of a day is one sum without an hour, so it cannot be told of eight in the morning. */
    @Test
    void theSentenceAfterACheckInStands_whenSomethingHappensLaterThatDay() {
        log(FactType.CHECK_IN, today);
        service.checkInLine(user, today, "08:00");

        log(FactType.MEAL, today);
        log(FactType.WATER, today);
        service.checkInLine(user, today, "08:00");

        assertThat(prompts()).singleElement().asString().doesNotContain("Víz:");
    }

    private void log(FactType type, LocalDate day) {
        samples.facts(day).get(type).accept(user);
        em.flush();
    }

    private void close(LocalDate day) {
        service.put(user, day, new DayCloseRequest().clientRef(UUID.randomUUID()).dayRating(4).eveningEnergy(7)
            .planGoals(List.of()));
        em.flush();
        recorder.forget();
    }

    private List<String> prompts() {
        return recorder.calls().stream().filter(c -> "boop_day_close".equals(c.label().feature()))
            .map(RecordingCompanionLlm.Call::prompt).toList();
    }
}
