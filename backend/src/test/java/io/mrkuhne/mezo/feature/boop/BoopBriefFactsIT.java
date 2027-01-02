package io.mrkuhne.mezo.feature.boop;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.BoopBrief;
import io.mrkuhne.mezo.feature.boop.service.BoopBriefService;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.UUID;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.TimeUnit;
import java.util.function.BooleanSupplier;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * What makes the words of Ma old (mezo-r36n9.585): everything logged, not only what the page shows. A change of what
 * the page shows is answered at once, as before; one it does not show is rewritten behind the words he already reads.
 * Not {@code @Transactional}: the rewrite commits on another thread.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.boop.llm-timeout=5s")
@Import(FactSamples.class)
class BoopBriefFactsIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.parse("2026-11-10");
    private static final Instant NOW = LocalDateTime.of(DAY, LocalTime.of(8, 30)).atZone(FactSamples.ZONE).toInstant();
    private static final Instant LATER = NOW.plusSeconds(11 * 60);

    @Autowired private BoopBriefService service;
    @Autowired private FakeCompanionLlm model;
    @Autowired private FactSamples samples;
    @Autowired private JdbcTemplate jdbc;

    @AfterEach
    void release() {
        model.holdBoopBriefCalls(null);
    }

    @Test
    void stepsAloneDoNotRewrite() {
        UUID user = samples.owner();
        log(user, FactType.DAILY_METRIC);
        service.get(user, DAY, NOW);
        int calls = model.boopBriefCallCount();

        jdbc.update("update daily_metric set steps = steps + 1, active_kcal = active_kcal + 1 where created_by = ?",
            user);
        service.get(user, DAY, LATER);

        assertThat(model.boopBriefCallCount()).isEqualTo(calls);
    }

    @Test
    void editedNightRewrites() {
        UUID user = samples.owner();
        log(user, FactType.SLEEP);
        service.get(user, DAY, NOW);
        int calls = model.boopBriefCallCount();

        jdbc.update("update sleep_log set quality = quality - 1 where created_by = ?", user);
        service.get(user, DAY, NOW.plusSeconds(60));

        assertThat(model.boopBriefCallCount()).isEqualTo(calls + 1);
    }

    @Test
    void lateWalkRewrites() {
        UUID user = samples.owner();
        service.get(user, DAY, NOW);
        int calls = model.boopBriefCallCount();

        log(user, FactType.SPORT);
        service.get(user, DAY, NOW.plusSeconds(60));

        assertThat(model.boopBriefCallCount()).isEqualTo(calls + 1);
    }

    @Test
    void aFactThePageDoesNotShowIsRewrittenBehindTheOldWords() throws Exception {
        UUID user = samples.owner();
        BoopBrief first = service.get(user, DAY, NOW);
        String before = key(user);
        int calls = model.boopBriefCallCount();
        CyclicBarrier held = new CyclicBarrier(2);
        model.holdBoopBriefCalls(held);

        log(user, FactType.WATER);
        BoopBrief meanwhile = service.get(user, DAY, LATER); // would wait 5 s for the model if it were asked in front
        service.get(user, DAY, LATER.plusSeconds(1));

        assertThat(meanwhile.getTonightTip()).isEqualTo(first.getTonightTip());
        assertThat(key(user)).isEqualTo(before);
        held.await(5, TimeUnit.SECONDS);
        await(() -> !key(user).equals(before));
        assertThat(generatedAt(user)).isEqualTo(LATER);
        assertThat(model.boopBriefCallCount()).as("one rewrite for the two opens").isEqualTo(calls + 1);
        service.get(user, DAY, LATER.plusSeconds(60 * 60));
        assertThat(model.boopBriefCallCount()).as("fresh now").isEqualTo(calls + 1);
    }

    @Test
    void wordsYoungerThanTenMinutesWait() {
        UUID user = samples.owner();
        service.get(user, DAY, NOW);
        int calls = model.boopBriefCallCount();

        log(user, FactType.WATER);
        service.get(user, DAY, NOW.plusSeconds(9 * 60));

        assertThat(model.boopBriefCallCount()).isEqualTo(calls);
        assertThat(generatedAt(user)).isEqualTo(NOW);
    }

    /** The page changed and was answered while the slower rewrite was still out: the newer row stays. */
    @Test
    void aSlowRewriteNeverReplacesNewerWords() throws Exception {
        UUID user = samples.owner();
        service.get(user, DAY, NOW);
        CyclicBarrier held = new CyclicBarrier(2);
        model.holdBoopBriefCalls(held);
        log(user, FactType.WATER);
        service.get(user, DAY, LATER);
        await(() -> held.getNumberWaiting() == 1); // the rewrite runs on another thread: let it reach the model first
        model.holdBoopBriefCalls(null);

        log(user, FactType.SPORT);
        service.get(user, DAY, LATER.plusSeconds(60));
        String newer = key(user);
        held.await(5, TimeUnit.SECONDS);
        Thread.sleep(1000); // the slow answer has been offered to the row by now

        assertThat(key(user)).isEqualTo(newer);
        assertThat(generatedAt(user)).isEqualTo(LATER.plusSeconds(60));
    }

    @Test
    void aPastDayKeepsItsWordsWhenThePageDoesNotChange() {
        UUID user = samples.owner();
        Instant nextDay = NOW.plusSeconds(24 * 60 * 60);
        service.get(user, DAY, nextDay);
        int calls = model.boopBriefCallCount();

        log(user, FactType.WATER);
        service.get(user, DAY, nextDay.plusSeconds(60 * 60));

        assertThat(model.boopBriefCallCount()).isEqualTo(calls);
    }

    private void log(UUID user, FactType type) {
        samples.facts(DAY).get(type).accept(user);
    }

    private String key(UUID user) {
        return jdbc.queryForObject("select input_hash from boop_brief where created_by = ? and date = ?", String.class,
            user, DAY);
    }

    private Instant generatedAt(UUID user) {
        return jdbc.queryForObject("select generated_at from boop_brief where created_by = ? and date = ?",
            java.sql.Timestamp.class, user, DAY).toInstant();
    }

    private static void await(BooleanSupplier done) throws InterruptedException {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(10);
        while (!done.getAsBoolean()) {
            assertThat(System.nanoTime()).as("done within 10 s").isLessThan(deadline);
            Thread.sleep(50);
        }
    }
}
