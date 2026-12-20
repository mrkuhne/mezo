package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/** Atlas memória review A1 with {@code forget-v2} OFF (the default): forgetting a fact leaves its source turn alone. */
@ActiveProfiles("companion-fake")
class ForgetSourceTurnOffIT extends AbstractIntegrationTest {

    @Autowired private ForgetService forgetService;
    @Autowired private FactCandidateService candidateService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private LearnedFactPopulator candidates;
    @Autowired private JdbcTemplate jdbc;

    @Test
    void testForgetFact_shouldNotBlockTheSourceTurn_whenForgetV2IsOff() {
        UUID user = users.populateUser("a1-off@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "Reggelente úszom.");
        LearnedFactEntity candidate = candidates.candidate(user, "Reggelente úszol", "life", said.getId());
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        candidateService.decide(user, candidate.getId(), accept);
        UUID factId = jdbc.queryForObject("select promoted_fact_id from learned_fact where id = ?", UUID.class,
                candidate.getId());

        forgetService.forgetFact(user, factId);

        assertThat(messageRepository.findById(said.getId()).orElseThrow().isExtractionBlocked()).isFalse();
    }
}
