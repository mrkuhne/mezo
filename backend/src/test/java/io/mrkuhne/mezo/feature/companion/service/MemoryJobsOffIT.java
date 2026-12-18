package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 2.4 (mezo-r36n9.485.8): with {@code durable-jobs} off (the production state) nothing changes — no
 * {@code memory_job} row is written, the old after-commit listener extracts as before, and the sweep does nothing.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.extraction.enabled=true",
    "mezo.companion.atlas.durable-jobs=false"
})
class MemoryJobsOffIT extends AbstractIntegrationTest {

    @Autowired private ApplicationEventPublisher events;
    @Autowired private TransactionTemplate tx;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private MemoryJobRecovery recovery;
    @Autowired private LearnedFactRepository learnedFacts;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;

    @Test
    void testSwitchOff_shouldWriteNoJob_andExtractTheOldWay() {
        UUID owner = users.populateUser("atlas-24-off@test.local");
        var conversation = conversations.conversation(owner);
        AiMessageEntity user = messages.message(conversation, "user",
                "Kedden úszom. [fake-facts:[{\"fact\":\"Kedden úszom.\",\"category\":\"train\",\"owner\":\"mocor\"}]]");
        AiMessageEntity answer = messages.message(conversation, "assistant", "Rendben.");

        tx.executeWithoutResult(status -> events.publishEvent(new ChatTurnCompleted(owner, user.getId(),
                user.getContent(), answer.getId(), answer.getContent(), false, false)));

        await().atMost(Duration.ofSeconds(10)).untilAsserted(() -> assertThat(
                learnedFacts.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(owner))
                .isNotEmpty());
        assertThat(jdbc.queryForObject("select count(*) from memory_job", Integer.class)).isZero();
        assertThat(recovery.sweep(Instant.now().plus(Duration.ofHours(1)))).isZero();
    }
}
