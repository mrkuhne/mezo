package io.mrkuhne.mezo.feature.companion;

import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactCandidateResponse;
import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.PersonalRecordService;
import io.mrkuhne.mezo.feature.companion.service.TurnMemoryService;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 1.2 (mezo-r36n9.485.2): with {@code supersede-on-correction} and {@code current-rule} on, the extractor may
 * propose which current fact a new one replaces (code validates the label), the Tudás candidate says „ezt váltja",
 * accepting supersedes the old fact (muted, linked, validity closed) and rejecting changes nothing. The fake LLM
 * answers extraction with the {@code [fake-facts:<json>]} sentinel of the turn, so the labels are deterministic:
 * a user with one current fact is offered it as F1.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true"
})
class AtlasSupersedeOnCorrectionIT extends AbstractIntegrationTest {

    @Autowired private FactExtractionService extraction;
    @Autowired private FactCandidateService candidates;
    @Autowired private KnowledgeFactService facts;
    @Autowired private PersonalRecordService records;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;
    @Autowired private TurnMemoryService turnMemory;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;

    private UUID user;
    private KnowledgeFactEntity old;

    private void givenAnOldKneeFact(String email) {
        user = users.populateUser(email);
        old = factPopulator.fact(user, "Fáj a jobb térdem futás után", "health", 1);
    }

    private LearnedFactEntity extract(String fact, String category, String replaces) {
        String item = "{\"fact\":\"" + fact + "\",\"category\":\"" + category + "\""
                + (replaces == null ? "" : ",\"replaces\":\"" + replaces + "\"") + "}";
        extraction.extractFromTurn(user, null, "A térdem rendbe jött. [fake-facts:[" + item + "]]", "Örülök!");
        return learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user)
                .getFirst();
    }

    private FactCandidateResponse decide(LearnedFactEntity candidate, FactDecisionRequest.DecisionEnum decision) {
        FactDecisionRequest request = new FactDecisionRequest();
        request.setDecision(decision);
        return candidates.decide(user, candidate.getId(), request);
    }

    @Test
    void testExtract_shouldStoreTheValidatedReplacement_andShowItOnTheCandidate() {
        givenAnOldKneeFact("atlas-12-propose@test.local");

        LearnedFactEntity candidate = extract("A térdem teljesen rendbe jött", "health", "F1");

        assertThat(candidate.getReplacesFactId()).isEqualTo(old.getId());
        assertThat(candidates.listPending(user)).singleElement()
                .satisfies(r -> assertThat(r.getReplacesText()).isEqualTo("Fáj a jobb térdem futás után"));
    }

    /** Atlas 2.1 Task 1 (mezo-r36n9.485.20): the chat chip under the answer says what the proposal replaces too. */
    @Test
    void testTurnMemory_shouldShowWhatTheProposalReplaces() {
        givenAnOldKneeFact("atlas-21-chip@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        String text = "A térdem rendbe jött. [fake-facts:[{\"fact\":\"A térdem teljesen rendbe jött\","
                + "\"category\":\"health\",\"replaces\":\"F1\"}]]";
        AiMessageEntity said = messages.message(conversation, "user", text);
        extraction.extractFromTurn(user, said.getId(), text, "Örülök!");

        assertThat(turnMemory.turnMemory(user, conversation.getId(), said.getId()).getProposed()).singleElement()
                .satisfies(r -> assertThat(r.getReplacesText()).isEqualTo("Fáj a jobb térdem futás után"));
    }

    @Test
    void testAccept_shouldSupersedeTheReplacedFact_andDropItFromThePrompt() {
        givenAnOldKneeFact("atlas-12-accept@test.local");
        LearnedFactEntity candidate = extract("A térdem teljesen rendbe jött", "health", "F1");

        decide(candidate, FactDecisionRequest.DecisionEnum.ACCEPT);

        KnowledgeFactEntity successor = factRepository
                .findByIdAndCreatedByAndDeletedFalse(learnedFactRepository.findById(candidate.getId()).orElseThrow()
                        .getPromotedFactId(), user).orElseThrow();
        KnowledgeFactEntity replaced = factRepository.findById(old.getId()).orElseThrow();
        assertThat(successor.getValidFrom()).isEqualTo(ownerToday.today());
        assertThat(replaced.getSupersededBy()).isEqualTo(successor.getId());
        assertThat(replaced.getMutedReason()).isEqualTo(KnowledgeFactEntity.MUTED_SUPERSEDED);
        assertThat(replaced.getValidTo()).isEqualTo(ownerToday.today().minusDays(1));
        assertThat(facts.renderPromptBlock(user))
                .contains("A térdem teljesen rendbe jött")
                .doesNotContain("Fáj a jobb térdem");
        // the record tool: the old fact only on a history read (date window), marked historical
        assertThat(records.read(user, "knowledge_fact", null, null, null, null, null, 0, 0, OpenAreas.ALL))
                .contains("rendbe jött").doesNotContain("Fáj a jobb térdem");
        assertThat(records.read(user, "knowledge_fact", null, null, ownerToday.today().minusYears(1).toString(),
                ownerToday.today().toString(), null, 0, 0, OpenAreas.ALL))
                .contains("Fáj a jobb térdem").contains("historical");
    }

    /** Review finding: going back to the replaced value mints a new candidate — it never reinforces the successor. */
    @Test
    void testExtract_shouldProposeAgain_whenTheUserGoesBackToTheReplacedValue() {
        givenAnOldKneeFact("atlas-12-back@test.local");
        decide(extract("A térdem teljesen rendbe jött", "health", "F1"), FactDecisionRequest.DecisionEnum.ACCEPT);
        KnowledgeFactEntity successor = factRepository.findById(
                factRepository.findById(old.getId()).orElseThrow().getSupersededBy()).orElseThrow();
        int reinforcementBefore = successor.getReinforcementCount();

        LearnedFactEntity again = extract("Fáj a jobb térdem futás után", "health", "F1");

        assertThat(again.getCandidateText()).isEqualTo("Fáj a jobb térdem futás után");
        assertThat(again.getReplacesFactId()).isEqualTo(successor.getId());
        assertThat(factRepository.findById(successor.getId()).orElseThrow().getReinforcementCount())
                .isEqualTo(reinforcementBefore);
    }

    /** Review focus 4: a correction the owner rejects leaves the old fact current. */
    @Test
    void testReject_shouldLeaveTheReplacedFactCurrent() {
        givenAnOldKneeFact("atlas-12-reject@test.local");
        LearnedFactEntity candidate = extract("A térdem teljesen rendbe jött", "health", "F1");

        decide(candidate, FactDecisionRequest.DecisionEnum.REJECT);

        KnowledgeFactEntity kept = factRepository.findById(old.getId()).orElseThrow();
        assertThat(kept.getSupersededBy()).isNull();
        assertThat(kept.getValidTo()).isNull();
        assertThat(kept.isIncludeInPrompt()).isTrue();
        assertThat(facts.renderPromptBlock(user)).contains("Fáj a jobb térdem");
    }

    @Test
    void testExtract_shouldIgnoreALabelThatWasNotOffered() {
        givenAnOldKneeFact("atlas-12-foreign@test.local");

        assertThat(extract("A térdem teljesen rendbe jött", "health", "F9").getReplacesFactId()).isNull();
    }

    @Test
    void testExtract_shouldIgnoreAReplacementOfAnotherCategory() {
        givenAnOldKneeFact("atlas-12-category@test.local");

        assertThat(extract("Futóedzést tartok kedden", "train", "F1").getReplacesFactId()).isNull();
    }

    @Test
    void testExtract_shouldNotOfferAnotherUsersFacts() {
        givenAnOldKneeFact("atlas-12-owner-a@test.local");
        UUID other = users.populateUser("atlas-12-owner-b@test.local");
        user = other; // B has no facts, so nothing is offered and A's fact can never be named

        assertThat(extract("A térdem teljesen rendbe jött", "health", "F1").getReplacesFactId()).isNull();
    }

    @Test
    void testAccept_shouldSupersedeNothing_whenTheReplacedFactIsNoLongerCurrent() {
        givenAnOldKneeFact("atlas-12-stale@test.local");
        LearnedFactEntity candidate = extract("A térdem teljesen rendbe jött", "health", "F1");
        KnowledgeFactEntity mutedMeanwhile = factRepository.findById(old.getId()).orElseThrow();
        mutedMeanwhile.setValidTo(ownerToday.today().minusDays(10)); // its validity ended meanwhile
        factRepository.save(mutedMeanwhile);

        decide(candidate, FactDecisionRequest.DecisionEnum.ACCEPT);

        KnowledgeFactEntity untouched = factRepository.findById(old.getId()).orElseThrow();
        assertThat(untouched.getSupersededBy()).isNull();
        assertThat(untouched.getValidTo()).isEqualTo(ownerToday.today().minusDays(10));
    }

    /** Review focus 1 through a real reader: an undated (pre-1.2) fact stays in the prompt with the rule on. */
    @Test
    void testCurrentRule_shouldKeepUndatedFactInThePrompt() {
        givenAnOldKneeFact("atlas-12-undated@test.local");
        assertThat(old.getValidFrom()).isNull();

        assertThat(facts.renderPromptBlock(user)).contains("Fáj a jobb térdem");
    }

    @Test
    void testCurrentRule_shouldDropAnExpiredFactFromThePrompt() {
        givenAnOldKneeFact("atlas-12-expired@test.local");
        old.setValidTo(ownerToday.today().minusDays(1));
        factRepository.save(old);

        assertThat(facts.renderPromptBlock(user)).doesNotContain("Fáj a jobb térdem");
    }
}
