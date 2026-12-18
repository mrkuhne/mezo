package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryJobQuery;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 2.4 (mezo-r36n9.485.8): the live path with {@code durable-jobs} on — the after-commit listener claims the
 * turn's job, runs it and marks it done; a failed model call leaves it {@code failed} for the recovery sweep, which
 * then finishes it. A paused turn gets no job at all. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.extraction.enabled=true",
    "mezo.companion.atlas.durable-jobs=true"
})
class MemoryJobFastPathIT extends AbstractIntegrationTest {

    @Autowired private ApplicationEventPublisher events;
    @Autowired private TransactionTemplate tx;
    @Autowired private MemoryJobQuery jobQuery;
    @Autowired private MemoryJobRecovery recovery;
    @Autowired private LearnedFactRepository learnedFacts;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private ScriptedLlm llm;
    @Autowired private MemoryJobs jobs;
    @Autowired private FactExtractionService extraction;
    @Autowired private io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator facts;
    @Autowired private io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository knowledgeFacts;

    static class ScriptedLlm extends FakeCompanionLlm {
        final AtomicBoolean fails = new AtomicBoolean();

        @Override public String complete(String system, String message) {
            if (system.contains(FactExtractionService.EXTRACTION_MARKER)) {
                if (fails.get()) {
                    throw new IllegalStateException("model down");
                }
                return "[{\"fact\":\"Kedden úszom.\",\"category\":\"train\",\"owner\":\"mocor\"}]";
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
        llm.fails.set(false);
    }

    private AiMessageEntity turn(UUID owner, boolean paused) {
        AiConversationEntity conversation = conversations.conversation(owner);
        AiMessageEntity user = messages.message(conversation, "user", "Kedden úszom.");
        AiMessageEntity answer = messages.message(conversation, "assistant", "Rendben.");
        tx.executeWithoutResult(status -> events.publishEvent(new ChatTurnCompleted(owner, user.getId(),
                user.getContent(), answer.getId(), answer.getContent(), false, paused)));
        return user;
    }

    private String status(UUID source) {
        return jobQuery.find(MemoryJobs.FACT_EXTRACTION, source).map(MemoryJobQuery.Job::status).orElse(null);
    }

    @Test
    void testFastPath_shouldClaimRunAndFinishTheTurnsJob() {
        UUID owner = users.populateUser("atlas-24-fast@test.local");

        AiMessageEntity turn = turn(owner, false);

        await().atMost(Duration.ofSeconds(10)).untilAsserted(() -> {
            assertThat(status(turn.getId())).isEqualTo(MemoryJobQuery.DONE);
            assertThat(learnedFacts.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(owner))
                    .singleElement().satisfies(c -> assertThat(c.getCandidateText()).isEqualTo("Kedden úszom."));
        });
        assertThat(jobQuery.find(MemoryJobs.FACT_EXTRACTION, turn.getId()).orElseThrow().attempts()).isEqualTo(1);
    }

    @Test
    void testFastPath_shouldLeaveAFailedJobForTheSweep_whichThenFinishesIt() {
        UUID owner = users.populateUser("atlas-24-fast-fail@test.local");
        llm.fails.set(true);

        AiMessageEntity turn = turn(owner, false);

        await().atMost(Duration.ofSeconds(10))
                .untilAsserted(() -> assertThat(status(turn.getId())).isEqualTo(MemoryJobQuery.FAILED));
        llm.fails.set(false);
        recovery.sweep(Instant.now().plus(Duration.ofMinutes(2)));
        assertThat(status(turn.getId())).isEqualTo(MemoryJobQuery.DONE);
        assertThat(learnedFacts.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(owner))
                .hasSize(1);
    }

    @Test
    void testWriter_shouldWriteNoJob_forAPausedTurn() {
        UUID owner = users.populateUser("atlas-24-fast-paused@test.local");

        AiMessageEntity turn = turn(owner, true);

        assertThat(jobQuery.find(MemoryJobs.FACT_EXTRACTION, turn.getId())).isEmpty();
        assertThat(jobQuery.find(MemoryJobs.PERSON_FACT_EXTRACTION, turn.getId())).isEmpty();
    }

    @Test
    void testReplay_shouldNotReinforceTwice_onThePreEngineWritePath() {
        UUID owner = users.populateUser("atlas-24-legacy-twice@test.local");
        var live = facts.fact(owner, "Kedden úszom.", "train", 1);
        AiConversationEntity conversation = conversations.conversation(owner);
        AiMessageEntity user = messages.message(conversation, "user", "Kedden úszom.");
        tx.executeWithoutResult(status -> jobs.enqueue(owner, MemoryJobs.FACT_EXTRACTION, user.getId(), null, null));
        jobQuery.claimPending(MemoryJobs.FACT_EXTRACTION, user.getId(), Instant.now());

        extraction.extractFromTurn(owner, user.getId(), user.getContent(), "Rendben.", true);
        extraction.extractFromTurn(owner, user.getId(), user.getContent(), "Rendben.", true);

        assertThat(knowledgeFacts.findById(live.getId()).orElseThrow().getReinforcementCount()).isEqualTo(2);
    }
}
