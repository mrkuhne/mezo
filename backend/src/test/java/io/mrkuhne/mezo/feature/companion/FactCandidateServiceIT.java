package io.mrkuhne.mezo.feature.companion;

import io.mrkuhne.mezo.api.dto.FactCandidateResponse;
import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryForgetVetoRepository;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** The V1.2 pending inbox + the accept/refine/reject decision (L2 confirm — never silent). */
@Transactional
@ActiveProfiles("companion-fake")
class FactCandidateServiceIT extends AbstractIntegrationTest {

    @Autowired private FactCandidateService factCandidateService;
    @Autowired private KnowledgeFactRepository knowledgeFactRepository;
    @Autowired private LearnedFactPopulator learnedFactPopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private FactExtractionService factExtractionService;
    @Autowired private MemoryForgetVetoRepository vetoRepository;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private AiConversationPopulator conversationPopulator;
    @Autowired private AiMessagePopulator messagePopulator;
    @Autowired private io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository messageRepository;

    private FactDecisionRequest decision(String decision, String refinedText) {
        return FactDecisionRequest.builder()
                .decision(FactDecisionRequest.DecisionEnum.fromValue(decision))
                .refinedText(refinedText).build();
    }

    @Test
    void testListPending_shouldReturnUndecidedNewestFirstOwnerScoped_whenMixedCandidates() {
        UUID owner = databasePopulator.populateUser("candidate-list@test.local");
        UUID stranger = databasePopulator.populateUser("candidate-stranger@test.local");
        learnedFactPopulator.candidate(owner, "régi tény", "life", null);
        LearnedFactEntity decided = learnedFactPopulator.candidate(owner, "eldöntött tény", "life", null);
        decided.setUserDecision(LearnedFactEntity.DECISION_REJECT);
        learnedFactPopulator.candidate(owner, "új tény", "train", null);
        learnedFactPopulator.candidate(stranger, "idegen tény", "life", null);

        List<FactCandidateResponse> pending = factCandidateService.listPending(owner);

        assertThat(pending).extracting(FactCandidateResponse::getCandidateText)
                .containsExactly("új tény", "régi tény");
    }

    /** mezo-r36n9.606: his own words are what a chat fact rests on, so the card can show them. */
    @Test
    void testListPending_shouldShowHisOwnWordsUnderAChatFact_whenAQuoteWasStored() {
        UUID owner = databasePopulator.populateUser("candidate-quote@test.local");
        AiMessageEntity said = messagePopulator.message(conversationPopulator.conversation(owner),
                AiMessageEntity.ROLE_USER, "A tejtől mindig megfájdul a hasam.");
        AiMessageEntity blocked = messagePopulator.message(conversationPopulator.conversation(owner),
                AiMessageEntity.ROLE_USER, "Nem szeretem a halat, és félek a víztől.");
        blocked.setExtractionBlocked(true);
        messageRepository.saveAndFlush(blocked);
        quoted(owner, "Laktózérzékeny vagyok.", "a tejtől mindig megfájdul a hasam", said);
        quoted(owner, "Kerülöm a tejet.", "a tejtől rosszul szokott lenni", said);
        quoted(owner, "Nem szeretem a halat.", "nem szeretem a halat", blocked);
        learnedFactPopulator.candidate(owner, "Szeretek futni.", "train", null);

        List<FactCandidateResponse> pending = factCandidateService.listPending(owner);

        assertThat(pending).extracting(FactCandidateResponse::getEvidence)
                .as("a paraphrase and a message he had forgotten are not quoted")
                .containsExactlyInAnyOrder("Ezt írtad: „a tejtől mindig megfájdul a hasam”", null, null, null);
    }

    private void quoted(UUID owner, String text, String quote, AiMessageEntity message) {
        LearnedFactEntity candidate = learnedFactPopulator.candidate(owner, text, "health", null);
        candidate.setEvidenceQuote(quote);
        candidate.setDerivedFromMessageId(message.getId());
        learnedFactRepository.saveAndFlush(candidate);
    }

    @Test
    void testDecide_shouldPromoteIntoKnowledgeFact_whenAccepted() {
        UUID userId = databasePopulator.populateUser("candidate-accept@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "Laktózérzékeny", "health", null);

        FactCandidateResponse decided = factCandidateService.decide(
                userId, candidate.getId(), decision("accept", null));

        assertThat(decided.getUserDecision()).isEqualTo("accept");
        assertThat(decided.getPromotedFactId()).isNotNull();
        KnowledgeFactEntity promoted = knowledgeFactRepository.findById(decided.getPromotedFactId()).orElseThrow();
        assertThat(promoted.getFactText()).isEqualTo("Laktózérzékeny");
        assertThat(promoted.getCategory()).isEqualTo("health");
        assertThat(promoted.getSource()).isEqualTo(KnowledgeFactEntity.SOURCE_CHAT);
        assertThat(promoted.isIncludeInPrompt()).isTrue();
        assertThat(promoted.getReinforcementCount()).isZero();
        assertThat(promoted.getCreatedBy()).isEqualTo(userId);
        assertThat(promoted.getOwner()).isEqualTo(candidate.getOwner());
    }

    @Test
    void testDecide_shouldHideCandidateButKeepItUndecided_whenSnoozed() {
        UUID userId = databasePopulator.populateUser("candidate-snooze@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "Randizom valakivel", "life", null);

        FactCandidateResponse decided = factCandidateService.decide(userId, candidate.getId(), decision("snooze", null));

        assertThat(decided.getUserDecision()).isNull();
        assertThat(factCandidateService.listPending(userId)).isEmpty();
        assertThat(knowledgeFactRepository.findAll()).noneMatch(f -> "Randizom valakivel".equals(f.getFactText()));
    }

    @Test
    void testListPending_shouldReofferCandidate_whenSnoozeHasExpired() {
        UUID userId = databasePopulator.populateUser("candidate-snooze-due@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "Hétvégén később eszem", "fuel", null);
        candidate.setSnoozedUntil(Instant.now().minusSeconds(60));

        assertThat(factCandidateService.listPending(userId)).extracting(FactCandidateResponse::getCandidateText)
                .containsExactly("Hétvégén később eszem");
    }

    @Test
    void testDecide_shouldStillAccept_whenCandidateWasSnoozed() {
        UUID userId = databasePopulator.populateUser("candidate-snooze-accept@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "Reggel edzek", "train", null);
        factCandidateService.decide(userId, candidate.getId(), decision("snooze", null));

        FactCandidateResponse accepted = factCandidateService.decide(userId, candidate.getId(), decision("accept", null));

        assertThat(accepted.getUserDecision()).isEqualTo("accept");
        assertThat(accepted.getPromotedFactId()).isNotNull();
    }

    @Test
    void testDecide_shouldUseRefinedText_whenRefined() {
        UUID userId = databasePopulator.populateUser("candidate-refine@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "pontatlan tény", "fuel", null);

        FactCandidateResponse decided = factCandidateService.decide(
                userId, candidate.getId(), decision("refine", "Pontosított tény"));

        assertThat(decided.getUserDecision()).isEqualTo("refine");
        assertThat(decided.getRefinedText()).isEqualTo("Pontosított tény");
        KnowledgeFactEntity promoted = knowledgeFactRepository.findById(decided.getPromotedFactId()).orElseThrow();
        assertThat(promoted.getFactText()).isEqualTo("Pontosított tény");
        assertThat(promoted.getCategory()).isEqualTo("fuel");
    }

    @Test
    void testDecide_shouldThrowFieldError_whenRefineWithoutText() {
        UUID userId = databasePopulator.populateUser("candidate-refine-miss@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "tény", "life", null);

        assertThatThrownBy(() -> factCandidateService.decide(userId, candidate.getId(), decision("refine", null)))
                .isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(knowledgeFactRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId))
                .isEmpty();
    }

    @Test
    void testDecide_shouldNotCreateFact_whenRejected() {
        UUID userId = databasePopulator.populateUser("candidate-reject@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "elvetendő", "life", null);

        FactCandidateResponse decided = factCandidateService.decide(
                userId, candidate.getId(), decision("reject", null));

        assertThat(decided.getUserDecision()).isEqualTo("reject");
        assertThat(decided.getPromotedFactId()).isNull();
        assertThat(knowledgeFactRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId))
                .isEmpty();
        assertThat(factCandidateService.listPending(userId)).isEmpty();
    }

    @Test
    void testDecide_shouldThrowConflict_whenAlreadyDecided() {
        UUID userId = databasePopulator.populateUser("candidate-double@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "egyszer dönthető", "life", null);
        factCandidateService.decide(userId, candidate.getId(), decision("reject", null));

        assertThatThrownBy(() -> factCandidateService.decide(userId, candidate.getId(), decision("accept", null)))
                .isInstanceOf(SystemRuntimeErrorException.class);
    }

    @Test
    void testDecide_shouldVetoTextAndBlockReproposal_whenRejected() {
        UUID userId = databasePopulator.populateUser("s8-reject-veto@test.local");
        LearnedFactEntity candidate = learnedFactPopulator.candidate(userId, "Hajnalban szeretek futni", "train", null);

        factCandidateService.decide(userId, candidate.getId(), decision("reject", null));

        assertThat(vetoRepository.existsByCreatedByAndDomainAndVetoKeyAndDeletedFalse(userId,
                MemoryForgetVetoEntity.DOMAIN_FACT_TEXT,
                MemoryForgetVetoEntity.factTextVetoKey("Hajnalban szeretek futni"))).isTrue();
        int persisted = factExtractionService.extractFromTurn(userId, UUID.randomUUID(),
                "[fake-facts:[{\"fact\":\"hajnalban  szeretek FUTNI\",\"category\":\"train\",\"owner\":\"mocor\"}]]",
                "ok");
        assertThat(persisted).isZero();
    }

    @Test
    void testListPending_shouldCarryTheSourceMessageId_andQueryByMessage() {
        UUID userId = databasePopulator.populateUser("s8-derived@test.local");
        var conversation = conversationPopulator.conversation(userId);
        UUID messageA = messagePopulator.message(conversation, AiMessageEntity.ROLE_USER, "A üzenet").getId();
        UUID messageB = messagePopulator.message(conversation, AiMessageEntity.ROLE_USER, "B üzenet").getId();
        learnedFactPopulator.candidate(userId, "A-ból", "life", messageA);
        learnedFactPopulator.candidate(userId, "B-ből", "life", messageB);
        learnedFactPopulator.candidate(userId, "heti", "life", null);

        assertThat(factCandidateService.listPending(userId))
                .filteredOn(c -> "A-ból".equals(c.getCandidateText()))
                .extracting(FactCandidateResponse::getDerivedFromMessageId).containsExactly(messageA);
        assertThat(learnedFactRepository.findByCreatedByAndDerivedFromMessageIdInAndDeletedFalseOrderByCreatedAtAsc(
                userId, List.of(messageB)))
                .extracting(LearnedFactEntity::getCandidateText).containsExactly("B-ből");
    }

    @Test
    void testDecide_shouldThrowNotFound_whenCandidateOwnedBySomeoneElse() {
        UUID owner = databasePopulator.populateUser("candidate-owner@test.local");
        UUID stranger = databasePopulator.populateUser("candidate-thief@test.local");
        LearnedFactEntity foreign = learnedFactPopulator.candidate(stranger, "idegen", "life", null);

        assertThatThrownBy(() -> factCandidateService.decide(owner, foreign.getId(), decision("accept", null)))
                .isInstanceOf(SystemRuntimeErrorException.class);
    }
}
