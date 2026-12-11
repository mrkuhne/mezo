package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.entity.ClaimConfidenceHistoryEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimEvidenceEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimFeedbackEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphEdgeEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphPromptAssembler;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.321 (deeper chat context): on the shipped conversation-first path every question carries the experts'
 * [Karakter] dossier and the question's slice of the relationship map ([Összefüggések]) — before this they were built
 * and dropped (graph) or reachable only through a tool (dossier). Not {@code @Transactional}: the turns commit.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
        "mezo.companion.conversation.enabled=true",
        "mezo.companion.memory-platform.serving-mode=OLD"})
class ConversationDeepContextIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private AiConversationPopulator conversationPopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private GraphPopulator graphPopulator;
    @Autowired private CharacterDimensionRepository dimensionRepository;
    @Autowired private CharacterClaimRepository claimRepository;
    @Autowired private OwnerProperties ownerProperties;

    // gear-audited: conversation-first does not classify messages; the call sites carry the audited strings.
    private static SendMessageRequest request(String content) {
        return SendMessageRequest.builder().content(content).build();
    }

    private void seedClaim(UUID owner, String text) {
        CharacterDimensionEntity dimension = new CharacterDimensionEntity();
        dimension.setCreatedBy(owner);
        dimension.setKey("recovery");
        dimension.setTitle("Regeneráció");
        dimension.setKind("CORE");
        dimension.setExpertKey("szomnologus");
        dimension.setPortrait("");
        dimension.setMaturity((short) 0);
        dimension = dimensionRepository.save(dimension);
        CharacterClaimEntity claim = new CharacterClaimEntity();
        claim.setCreatedBy(owner);
        claim.setDimensionId(dimension.getId());
        claim.setText(text);
        claim.setConfidence(new BigDecimal("0.80"));
        claim.setStatus("ACTIVE");
        claim.setProposedBy("szomnologus");
        claim.setEvidence(new ClaimEvidenceEnvelope(List.of()));
        claim.setSensitive(false);
        claim.setUserFeedback(new ClaimFeedbackEnvelope(List.of()));
        claim.setConfidenceHistory(new ClaimConfidenceHistoryEnvelope(List.of()));
        claim.setUpdatedAt(Instant.now());
        claimRepository.save(claim);
    }

    @Test
    void testSendMessage_shouldCarryTheDossier_onBothPaths() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        AiConversationEntity conversation = conversationPopulator.conversation(owner);
        seedClaim(owner, "Rövid éjszaka után az esti edzés rendre rövidebb.");

        MessageResponse answer = chatService.sendMessage(owner, conversation.getId(), request("miért voltam fáradt?"));

        assertThat(answer.getContent()).contains("[Karakter").contains("Rövid éjszaka után az esti edzés rendre rövidebb.");
        var turn = chatService.prepareTurn(owner, conversation.getId(), request("és ma?"));
        // mezo-r36n9.391: the dossier changes at most nightly, so it rides the cached stable prompt (after the
        // voice), and the planner gets it too — never the per-question volatile half
        assertThat(turn.systemPrompt()).contains("[Karakter").contains("Rövid éjszaka után az esti edzés rendre rövidebb.");
        assertThat(turn.stableContext()).contains("Rövid éjszaka után az esti edzés rendre rövidebb.");
        assertThat(turn.turnContext()).doesNotContain("[Karakter");
    }

    @Test
    void testSendMessage_shouldOmitTheDossier_whenItHasNothing() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        AiConversationEntity conversation = conversationPopulator.conversation(owner);

        MessageResponse answer = chatService.sendMessage(owner, conversation.getId(), request("miért voltam fáradt?"));

        assertThat(answer.getContent()).isNotBlank().doesNotContain("[Karakter");
    }

    @Test
    void testSendMessage_shouldCarryTheGraphSlice_whenTheQuestionTouchesIt() {
        UUID userId = databasePopulator.populateUser("conv-graph@test.local");
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        GraphNodeEntity a = graphPopulator.createNode(userId, GraphNodeEntity.KIND_PATTERN, "Késői evés");
        GraphNodeEntity b = graphPopulator.createNode(userId, GraphNodeEntity.KIND_PATTERN, "Rossz alvás");
        graphPopulator.createEdge(userId, a.getId(), b.getId(), GraphEdgeEntity.KIND_TRIGGERS, "0.800");

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(),
                request("miért rossz az alvás?"));

        assertThat(answer.getContent()).contains(GraphPromptAssembler.CONNECTIONS_HEADER)
                .contains("- Késői evés → kiváltja → Rossz alvás · erős");
        var turn = chatService.prepareTurn(userId, conversation.getId(), request("a késői evés miatt?"));
        assertThat(turn.turnContext()).contains(GraphPromptAssembler.CONNECTIONS_HEADER);
    }

    @Test
    void testSendMessage_shouldOmitTheGraphSlice_whenNothingMatches() {
        UUID userId = databasePopulator.populateUser("conv-graph-none@test.local");
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        GraphNodeEntity a = graphPopulator.createNode(userId, GraphNodeEntity.KIND_PATTERN, "Késői evés");
        GraphNodeEntity b = graphPopulator.createNode(userId, GraphNodeEntity.KIND_PATTERN, "Rossz alvás");
        graphPopulator.createEdge(userId, a.getId(), b.getId(), GraphEdgeEntity.KIND_TRIGGERS, "0.800");

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(), request("mi a terv ma?"));

        assertThat(answer.getContent()).doesNotContain(GraphPromptAssembler.CONNECTIONS_HEADER);
    }
}
