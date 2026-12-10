package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.entity.ClaimConfidenceHistoryEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimEvidenceEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimFeedbackEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.awaitility.Awaitility;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.321 („Szakértők”, owner decision #222): after the answer commits, the experts' views it built on land on
 * the answer row as {@code council_claim} disclosure items — beside the follow-ups, neither overwriting the other.
 * Not @Transactional: the after-commit step only runs on a real commit.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
        "mezo.companion.conversation.enabled=true",
        "mezo.companion.memory-platform.serving-mode=OLD"})
class CouncilAttributionIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private ConversationService conversationService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private CharacterDimensionRepository dimensionRepository;
    @Autowired private CharacterClaimRepository claimRepository;

    private UUID conversation(UUID user) {
        return conversationService.create(user, CreateConversationRequest.builder()
                .channel(CreateConversationRequest.ChannelEnum.BOOP).build()).getId();
    }

    private UUID seedClaim(UUID owner, String text) {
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
        return claimRepository.save(claim).getId();
    }

    private static List<RecalledMemoriesEnvelope.Item> council(AiMessageEntity row) {
        return row.getRecalledMemories() == null ? List.of() : row.getRecalledMemories().items().stream()
                .filter(i -> CouncilAttribution.KIND.equals(i.kind())).toList();
    }

    @Test
    void testSendMessage_shouldStoreTheUsedViewsBesideTheFollowUps() {
        UUID user = databasePopulator.populateUser("council-attr-" + UUID.randomUUID() + "@test.local");
        UUID claimId = seedClaim(user, "Rövid éjszaka után az esti edzés rendre rövidebb.");

        MessageResponse answer = chatService.sendMessage(user, conversation(user), SendMessageRequest.builder()
                .content("Miért voltam fáradt az edzésen?").mode(SendMessageRequest.ModeEnum.THINKING).build());

        Awaitility.await().atMost(Duration.ofSeconds(10)).untilAsserted(() -> {
            AiMessageEntity row = messageRepository.findById(answer.getId()).orElseThrow();
            assertThat(council(row)).singleElement().satisfies(item -> {
                assertThat(item.refId()).isEqualTo(claimId);
                assertThat(item.label()).isEqualTo("Szomnológus");
                assertThat(item.gist()).isEqualTo("Rövid éjszaka után az esti edzés rendre rövidebb.");
            });
            assertThat(row.getFollowUps()).isNotEmpty();
        });
    }

    @Test
    void testSendMessage_shouldStoreNoViews_whenNoneUsedOrFastOrEmptyDossier() {
        UUID user = databasePopulator.populateUser("council-none-" + UUID.randomUUID() + "@test.local");
        UUID empty = databasePopulator.populateUser("council-empty-" + UUID.randomUUID() + "@test.local");
        seedClaim(user, "Rövid éjszaka után az esti edzés rendre rövidebb.");
        UUID conversation = conversation(user);

        MessageResponse none = chatService.sendMessage(user, conversation, SendMessageRequest.builder()
                .content("Mi a terv ma? [fake-council-none]").mode(SendMessageRequest.ModeEnum.THINKING).build());
        MessageResponse fast = chatService.sendMessage(user, conversation, SendMessageRequest.builder()
                .content("Gyorsan: mennyit aludtam?").mode(SendMessageRequest.ModeEnum.FAST).build());
        MessageResponse noDossier = chatService.sendMessage(empty, conversation(empty), SendMessageRequest.builder()
                .content("Miért voltam fáradt?").mode(SendMessageRequest.ModeEnum.THINKING).build());

        Awaitility.await().during(Duration.ofMillis(800)).atMost(Duration.ofSeconds(3)).untilAsserted(() -> {
            assertThat(council(messageRepository.findById(none.getId()).orElseThrow())).isEmpty();
            assertThat(council(messageRepository.findById(fast.getId()).orElseThrow())).isEmpty();
            assertThat(council(messageRepository.findById(noDossier.getId()).orElseThrow())).isEmpty();
        });
    }
}
