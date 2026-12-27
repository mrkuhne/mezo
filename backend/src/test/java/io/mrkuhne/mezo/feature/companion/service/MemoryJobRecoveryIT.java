package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryJobQuery;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 2.4 (mezo-r36n9.485.8): the kill-test. The after-commit hop is "lost" — both post-turn listeners are inert
 * mocks, as after a restart between the turn's commit and its async hop — and the recovery sweep must produce the
 * turn's proposals exactly once; a second run of the same job writes nothing (no second MERGE / REINFORCE); a forget
 * or a pause between the turn and the replay makes the replay learn nothing; a model that keeps failing ends the job
 * {@code abandoned} after five attempts, each only after its backoff (clock-driven: the sweep takes the instant).
 * Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.extraction.enabled=true",
    "mezo.companion.atlas.durable-jobs=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.forget-v2=true"
})
class MemoryJobRecoveryIT extends AbstractIntegrationTest {

    /** The lost hop: the listeners exist (so the jobs are written) but never run. */
    @MockitoBean private FactExtractionListener factListener;
    @MockitoBean private PersonFactExtractionListener personFactListener;
    /** Atlas memória review A5: delegates to the fake until a test makes it fail. */
    @org.springframework.test.context.bean.override.mockito.MockitoSpyBean
    private io.mrkuhne.mezo.feature.companion.EmbeddingPort embeddingPort;

    /** Review 2026-12-27, B2: delegates to the real service until a test makes the hiding fail. */
    @org.springframework.test.context.bean.override.mockito.MockitoSpyBean
    private ChatForgetService chatForget;
    @Autowired private ForgetVetoVectors vetoVectors;

    @Autowired private MemoryJobRecovery recovery;
    @Autowired private MemoryJobs jobs;
    @Autowired private MemoryJobQuery jobQuery;
    @Autowired private FactExtractionService extraction;
    @Autowired private ForgetService forget;
    @Autowired private ApplicationEventPublisher events;
    @Autowired private TransactionTemplate tx;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private LearnedFactRepository learnedFacts;
    @Autowired private KnowledgeFactRepository knowledgeFacts;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private PausePopulator pauses;
    @Autowired private ScriptedLlm llm;

    static class ScriptedLlm extends FakeCompanionLlm {
        final AtomicReference<String> answer = new AtomicReference<>("[]");
        final AtomicBoolean fails = new AtomicBoolean();
        final AtomicInteger extractionCalls = new AtomicInteger();

        @Override public String complete(String system, String message) {
            if (system.contains(FactExtractionService.EXTRACTION_MARKER)) {
                extractionCalls.incrementAndGet();
                if (fails.get()) {
                    throw new IllegalStateException("model down");
                }
                return answer.get();
            }
            return super.complete(system, message);
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean @Primary ScriptedLlm scriptedLlm() { return new ScriptedLlm(); }
    }

    @BeforeEach
    void reset() {
        llm.answer.set("[]");
        llm.fails.set(false);
        llm.extractionCalls.set(0);
    }

    private static String item(String fact, String quote) {
        return "{\"fact\":\"" + fact + "\",\"category\":\"train\",\"owner\":\"mocor\",\"subject\":\"self\","
                + "\"modality\":\"asserted\",\"explicitness\":\"explicit\",\"quote\":\"" + quote + "\","
                + "\"duration\":\"durable\",\"sensitivity\":\"none\",\"topic\":\"edzes\",\"confidence\":\"high\"}";
    }

    /** A committed turn whose after-commit hop is lost: the rows exist, the event ran its BEFORE_COMMIT writer. */
    private AiMessageEntity committedTurn(UUID owner, String said) {
        AiConversationEntity conversation = conversations.conversation(owner);
        AiMessageEntity user = messages.message(conversation, "user", said);
        AiMessageEntity answer = messages.message(conversation, "assistant", "Rendben, megjegyzem.");
        tx.executeWithoutResult(status -> events.publishEvent(new ChatTurnCompleted(owner, user.getId(), said,
                answer.getId(), answer.getContent(), false, false)));
        return user;
    }

    private List<LearnedFactEntity> pending(UUID owner) {
        return learnedFacts.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(owner);
    }

    private MemoryJobQuery.Job job(String kind, UUID source) {
        return jobQuery.find(kind, source).orElseThrow();
    }

    @Test
    void testRecovery_shouldProduceTheTurnsProposalsExactlyOnce_whenTheAfterCommitHopWasLost() {
        UUID owner = users.populateUser("atlas-24-kill@test.local");
        llm.answer.set("[" + item("Kedden úszom.", "kedden úszom") + "]");
        AiMessageEntity turn = committedTurn(owner, "Kedden úszom.");
        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.PENDING);
        assertThat(job(MemoryJobs.PERSON_FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.PENDING);

        Instant now = Instant.now();
        assertThat(recovery.sweep(now)).as("a fresh pending job still belongs to its hop").isZero();
        assertThat(recovery.sweep(now.plus(Duration.ofMinutes(3)))).isEqualTo(2);

        assertThat(pending(owner)).singleElement()
                .satisfies(c -> assertThat(c.getCandidateText()).isEqualTo("Kedden úszom."));
        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.DONE);
        assertThat(job(MemoryJobs.PERSON_FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.DONE);

        assertThat(recovery.sweep(now.plus(Duration.ofMinutes(20)))).as("a done job is never replayed").isZero();
        assertThat(pending(owner)).hasSize(1);
        assertThat(llm.extractionCalls.get()).isEqualTo(1);
    }

    @Test
    void testReplay_shouldNeitherMergeNorReinforceTwice_whenTwoRunsOfOneJobOverlap() {
        UUID owner = users.populateUser("atlas-24-twice@test.local");
        KnowledgeFactEntity live = factPopulator.fact(owner, "Reggel futok", "train", 1);
        llm.answer.set("[" + item("Reggel futok", "reggel futok") + "," + item("Este jógázom.", "este jógázom") + "]");
        AiMessageEntity turn = committedTurn(owner, "Reggel futok, este jógázom.");
        // a runner holds the job (as the fast path, or a replay of a crashed one, would)
        assertThat(jobQuery.claimPending(MemoryJobs.FACT_EXTRACTION, turn.getId(), Instant.now())).isPresent();

        extraction.extractFromTurn(owner, turn.getId(), turn.getContent(), "Rendben.", true);
        extraction.extractFromTurn(owner, turn.getId(), turn.getContent(), "Rendben.", true);

        assertThat(knowledgeFacts.findById(live.getId()).orElseThrow().getReinforcementCount()).isEqualTo(2);
        assertThat(pending(owner)).singleElement().satisfies(c -> {
            assertThat(c.getCandidateText()).isEqualTo("Este jógázom.");
            assertThat(c.getSupportCount()).isEqualTo(1);
        });
        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.DONE);
    }

    @Test
    void testRecovery_shouldLearnNothing_whenTheTurnWasForgottenBeforeTheReplay() {
        UUID owner = users.populateUser("atlas-24-forgotten@test.local");
        llm.answer.set("[" + item("Kedden úszom.", "kedden úszom") + "]");
        AiMessageEntity turn = committedTurn(owner, "Kedden úszom.");
        jdbc.update("update ai_message set extraction_blocked = true where id = ?", turn.getId()); // the forget's mark

        recovery.sweep(Instant.now().plus(Duration.ofMinutes(3)));

        assertThat(pending(owner)).isEmpty();
        assertThat(llm.extractionCalls.get()).isZero();
        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.DONE);
    }

    @Test
    void testRecovery_shouldLearnNothing_whenTheTurnIsGoneBeforeTheReplay() {
        UUID owner = users.populateUser("atlas-24-gone@test.local");
        llm.answer.set("[" + item("Kedden úszom.", "kedden úszom") + "]");
        AiMessageEntity turn = committedTurn(owner, "Kedden úszom.");
        jdbc.update("update ai_message set is_deleted = true where id = ?", turn.getId());

        recovery.sweep(Instant.now().plus(Duration.ofMinutes(3)));

        assertThat(pending(owner)).isEmpty();
        assertThat(llm.extractionCalls.get()).isZero();
    }

    @Test
    void testRecovery_shouldLearnNothing_whenLearningIsPausedAtTheReplay() {
        UUID owner = users.populateUser("atlas-24-paused@test.local");
        llm.answer.set("[" + item("Kedden úszom.", "kedden úszom") + "]");
        AiMessageEntity turn = committedTurn(owner, "Kedden úszom.");
        pauses.open(owner, Instant.now().minusSeconds(1));

        recovery.sweep(Instant.now().plus(Duration.ofMinutes(3)));

        assertThat(pending(owner)).isEmpty();
        assertThat(llm.extractionCalls.get()).isZero();
        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.DONE);
    }

    @Test
    void testRecovery_shouldAbandonAfterFiveAttempts_eachOnlyAfterItsBackoff() {
        UUID owner = users.populateUser("atlas-24-abandon@test.local");
        llm.fails.set(true);
        AiMessageEntity turn = committedTurn(owner, "Kedden úszom.");
        Instant t = Instant.now().plus(Duration.ofMinutes(3));

        recovery.sweep(t);
        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId())).satisfies(j -> {
            assertThat(j.status()).isEqualTo(MemoryJobQuery.FAILED);
            assertThat(j.attempts()).isEqualTo(1);
        });
        // a sweep every 30 seconds for an hour: only the due attempts run (1, 5, 30 minutes after each failure)
        for (int s = 1; s <= 120; s++) {
            recovery.sweep(t.plusSeconds(30L * s));
        }
        assertThat(llm.extractionCalls.get()).as("attempts in the first hour").isEqualTo(4);
        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).attempts()).isEqualTo(4);

        recovery.sweep(t.plus(Duration.ofHours(4)));
        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId())).satisfies(j -> {
            assertThat(j.status()).isEqualTo(MemoryJobQuery.ABANDONED);
            assertThat(j.attempts()).isEqualTo(5);
        });
        recovery.sweep(t.plus(Duration.ofDays(2)));
        assertThat(llm.extractionCalls.get()).as("no attempt after abandon").isEqualTo(5);
        String error = jdbc.queryForObject("select last_error from memory_job where kind = ? and source_id = ?",
                String.class, MemoryJobs.FACT_EXTRACTION, turn.getId());
        assertThat(error).isEqualTo("SystemRuntimeErrorException");
    }

    private UUID vetoId(UUID owner, String text) {
        return jdbc.queryForObject("select id from memory_forget_veto where created_by = ? and veto_key = ?", UUID.class,
                owner, io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity.factTextVetoKey(text));
    }

    private boolean hasVector(UUID vetoId) {
        return Boolean.TRUE.equals(jdbc.queryForObject("select embedding is not null from memory_forget_veto where id = ?",
                Boolean.class, vetoId));
    }

    @Test
    void testWriter_shouldRecordTheForgetsVetoIdsAndDays_neverItsText() {
        UUID owner = users.populateUser("atlas-24-forget-writer@test.local");
        forget.vetoFactText(owner, "Csütörtökön futok");
        UUID forgetted = vetoId(owner, "Csütörtökön futok");
        MemoryForgottenEvent event = new MemoryForgottenEvent(owner,
                java.util.Set.of(java.time.LocalDate.of(2026, 12, 1)), List.of("Csütörtökön futok"));

        tx.executeWithoutResult(status -> events.publishEvent(event));

        String payload = jdbc.queryForObject("select payload::text from memory_job where source_id = ?", String.class,
                event.forgetId());
        assertThat(payload).contains(forgetted.toString()).contains("2026-12-01").doesNotContain("futok");
    }

    @Test
    void testRecovery_shouldReplayALostForget_embeddingOnlyItsOwnVetoes_neverARejection() {
        UUID owner = users.populateUser("atlas-24-forget@test.local");
        forget.vetoFactText(owner, "Kedden úszom");      // an inbox rejection: never gets a vector
        forget.vetoFactText(owner, "Csütörtökön futok"); // the lost forget's veto
        UUID rejection = vetoId(owner, "Kedden úszom");
        UUID forgotten = vetoId(owner, "Csütörtökön futok");
        UUID forgetId = UUID.randomUUID();
        tx.executeWithoutResult(status -> jobs.enqueue(owner, MemoryJobs.FORGET_PROPAGATION, forgetId, null,
                "{\"days\":[],\"vetoIds\":[\"" + forgotten + "\"]}"));

        recovery.sweep(Instant.now().plus(Duration.ofMinutes(3)));

        assertThat(job(MemoryJobs.FORGET_PROPAGATION, forgetId).status()).isEqualTo(MemoryJobQuery.DONE);
        assertThat(hasVector(forgotten)).isTrue();
        assertThat(hasVector(rejection)).isFalse();
    }

    @Test
    void testForget_shouldFailTheJobNotFinishItDone_whenTheVetoEmbeddingFails_andHealOnTheSweep() {
        UUID owner = users.populateUser("atlas-a5-veto-embed@test.local");
        String text = "Péntekenként evezek [fake-embed:1 0]";
        forget.vetoFactText(owner, text);
        UUID veto = vetoId(owner, text);
        org.mockito.Mockito.doThrow(new IllegalStateException("embedding down")).when(embeddingPort)
                .embedDocuments(org.mockito.ArgumentMatchers.anyList());
        MemoryForgottenEvent event = new MemoryForgottenEvent(owner, java.util.Set.of(), List.of(text));

        tx.executeWithoutResult(status -> events.publishEvent(event));

        org.awaitility.Awaitility.await().atMost(Duration.ofSeconds(20)).untilAsserted(() ->
                assertThat(job(MemoryJobs.FORGET_PROPAGATION, event.forgetId()).status()).isEqualTo(MemoryJobQuery.FAILED));
        assertThat(hasVector(veto)).isFalse();

        org.mockito.Mockito.reset(embeddingPort); // the port recovers
        recovery.sweep(Instant.now().plus(Duration.ofMinutes(3)));

        assertThat(job(MemoryJobs.FORGET_PROPAGATION, event.forgetId()).status()).isEqualTo(MemoryJobQuery.DONE);
        assertThat(hasVector(veto)).isTrue();
    }

    @Test
    void testRecovery_shouldRunALostForgetBeforeAnOlderLostTurn() {
        UUID owner = users.populateUser("atlas-24-forget-first@test.local");
        AiMessageEntity turn = committedTurn(owner, "Szia!");
        UUID forgetId = UUID.randomUUID();
        tx.executeWithoutResult(status -> jobs.enqueue(owner, MemoryJobs.FORGET_PROPAGATION, forgetId, null,
                "{\"days\":[]}"));
        Instant now = Instant.now().plus(Duration.ofMinutes(3));

        List<UUID> due = jobQuery.due(now, now.minus(Duration.ofMinutes(2)), now.minus(Duration.ofMinutes(10)), 5, 10);

        assertThat(due.getFirst()).isEqualTo(job(MemoryJobs.FORGET_PROPAGATION, forgetId).id());
        assertThat(due).contains(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).id());
    }

    @Test
    void testRecovery_shouldReclaimAJobWhoseRunnerDied() {
        UUID owner = users.populateUser("atlas-24-stale@test.local");
        llm.answer.set("[" + item("Kedden úszom.", "kedden úszom") + "]");
        AiMessageEntity turn = committedTurn(owner, "Kedden úszom.");
        assertThat(jobQuery.claimPending(MemoryJobs.FACT_EXTRACTION, turn.getId(), Instant.now())).isPresent();

        assertThat(recovery.sweep(Instant.now().plus(Duration.ofMinutes(5)))).as("a running job is not stale yet")
                .isEqualTo(1); // only the person job
        recovery.sweep(Instant.now().plus(Duration.ofMinutes(11)));

        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId())).satisfies(j -> {
            assertThat(j.status()).isEqualTo(MemoryJobQuery.DONE);
            assertThat(j.attempts()).isEqualTo(2);
        });
        assertThat(pending(owner)).hasSize(1);
    }

    @Test
    void testRecovery_shouldAbandonAJobWhoseRunnerDiedOnTheLastAttempt() {
        UUID owner = users.populateUser("atlas-24-exhausted@test.local");
        AiMessageEntity turn = committedTurn(owner, "Kedden úszom.");
        jdbc.update("update memory_job set status = 'running', attempts = 5 where source_id = ?", turn.getId());

        recovery.sweep(Instant.now().plus(Duration.ofMinutes(11)));

        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.ABANDONED);
        assertThat(llm.extractionCalls.get()).isZero();
    }

    @Test
    void testFirstWrite_shouldLetOnlyOneOfTwoConcurrentWritersWrite() throws Exception {
        UUID owner = users.populateUser("atlas-24-race@test.local");
        AiMessageEntity turn = committedTurn(owner, "Szia!");
        jobQuery.claimPending(MemoryJobs.FACT_EXTRACTION, turn.getId(), Instant.now());
        java.util.concurrent.CountDownLatch firstHolds = new java.util.concurrent.CountDownLatch(1);
        java.util.concurrent.ExecutorService pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            java.util.concurrent.Future<Boolean> first = pool.submit(() -> tx.execute(status -> {
                boolean wrote = jobs.firstWrite(MemoryJobs.FACT_EXTRACTION, turn.getId());
                firstHolds.countDown();
                sleep(500); // the second writer now waits on the row lock
                return wrote;
            }));
            firstHolds.await();
            java.util.concurrent.Future<Boolean> second = pool.submit(() -> tx.execute(
                    status -> jobs.firstWrite(MemoryJobs.FACT_EXTRACTION, turn.getId())));

            assertThat(first.get()).isTrue();
            assertThat(second.get()).isFalse();
        } finally {
            pool.shutdownNow();
        }
    }

    private static void sleep(long millis) {
        try {
            Thread.sleep(millis);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }

    @Test
    void testRecovery_shouldPurgeDoneJobsAfterFourteenDays() {
        UUID owner = users.populateUser("atlas-24-purge@test.local");
        AiMessageEntity turn = committedTurn(owner, "Szia!");
        Instant t = Instant.now().plus(Duration.ofMinutes(3));
        recovery.sweep(t);
        assertThat(jobQuery.find(MemoryJobs.FACT_EXTRACTION, turn.getId())).isPresent();

        recovery.sweep(t.plus(Duration.ofDays(15)));

        assertThat(jdbc.queryForObject("select count(*) from memory_job where created_by = ?", Integer.class, owner))
                .isZero();
    }
    /**
     * Review 2026-12-27, B2 (mezo-r36n9.485.47): a message that restates forgotten knowledge is hidden as part of the
     * turn's job. When the hiding fails, the job must not be done: the next sweep runs the turn again and hides it.
     */
    @Test
    void testRecovery_shouldRunTheTurnAgain_whenHidingAMessageThatRestatesForgottenKnowledgeFailed() {
        UUID owner = users.populateUser("atlas-b2-relearn@test.local");
        String text = "Péntekenként evezek [fake-embed:1 0]";
        forget.vetoFactText(owner, text);
        assertThat(vetoVectors.embed(owner, List.of(text))).isEqualTo(1);
        llm.answer.set("[" + item(text, "péntekenként evezek") + "]");
        AiMessageEntity turn = committedTurn(owner, "Péntekenként evezek.");
        org.mockito.Mockito.doThrow(new IllegalStateException("database blip")).when(chatForget)
                .forgetRelearned(org.mockito.ArgumentMatchers.any(), org.mockito.ArgumentMatchers.any());

        Instant now = Instant.now();
        recovery.sweep(now.plus(Duration.ofMinutes(3)));

        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).status())
                .as("the restating message is still readable: the job is not finished").isEqualTo(MemoryJobQuery.FAILED);
        assertThat(blocked(turn)).isFalse();

        org.mockito.Mockito.reset(chatForget); // the database recovers
        recovery.sweep(now.plus(Duration.ofMinutes(30)));

        assertThat(job(MemoryJobs.FACT_EXTRACTION, turn.getId()).status()).isEqualTo(MemoryJobQuery.DONE);
        assertThat(blocked(turn)).as("the restating message is forgotten").isTrue();
        assertThat(pending(owner)).isEmpty();
    }

    private boolean blocked(AiMessageEntity message) {
        return Boolean.TRUE.equals(jdbc.queryForObject("select extraction_blocked from ai_message where id = ?",
                Boolean.class, message.getId()));
    }

}
