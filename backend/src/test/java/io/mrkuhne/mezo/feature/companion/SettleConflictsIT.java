package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.FactCandidateResponse;
import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.FactMergeLedgerEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.FactMergeLedgerRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.485.25 ({@code settle-conflicts}): a proposal that contradicts a known fact replaces it on „Igen”, stands
 * beside it on „Mindkettő igaz”, and an ended fact can be made current again. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.change-history=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.settle-conflicts=true"
})
class SettleConflictsIT extends AbstractIntegrationTest {

    private static final String THREE = "Hetente háromszor úszom";
    private static final String FOUR = "Hetente négyszer úszom";
    private static final String FIVE = "Hetente ötször úszom";

    @Autowired private FactCandidateService candidates;
    @Autowired private KnowledgeFactService facts;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private FactMergeLedgerRepository mergeLedger;
    @Autowired private DatabasePopulator users;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private OwnerToday ownerToday;
    @Autowired private ForgetService forget;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private AiMessageRepository messageRepository;

    private LearnedFactEntity contradicts(UUID user, UUID target) {
        return contradicts(user, target, FIVE);
    }

    private LearnedFactEntity contradicts(UUID user, UUID target, String text) {
        LearnedFactEntity c = new LearnedFactEntity();
        c.setCreatedBy(user);
        c.setCandidateText(text);
        c.setCategory("train");
        c.setSource(LearnedFactEntity.SOURCE_CHAT);
        c.setDecision("REQUEST_CONFIRMATION");
        c.setDecisionReason("vector:0.90+label:SAME");
        c.setTargetFactId(target);
        return learnedFactRepository.saveAndFlush(c);
    }

    private FactCandidateResponse decide(UUID user, LearnedFactEntity c, String decision, String refined) {
        FactDecisionRequest request = new FactDecisionRequest();
        request.setDecision(FactDecisionRequest.DecisionEnum.fromValue(decision));
        request.setRefinedText(refined);
        return candidates.decide(user, c.getId(), request);
    }

    private List<String> currentTexts(UUID user) {
        return factRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user).stream()
                .filter(f -> CurrentFactRule.isCurrent(f, ownerToday.today()))
                .map(KnowledgeFactEntity::getFactText).toList();
    }

    private KnowledgeFactEntity ended(UUID user, String text) {
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, text, "train", 1);
        fact.setValidFrom(ownerToday.today().minusDays(60));
        fact.setValidTo(ownerToday.today().minusDays(10));
        fact.setDuration("temporary");
        return factRepository.saveAndFlush(fact);
    }

    @Test
    void testPending_shouldSayWhatYesReplaces_andOfferBoth() {
        UUID user = users.populateUser("settle-line@test.local");
        contradicts(user, knowledgeFacts.fact(user, THREE, "train", 1).getId());

        assertThat(candidates.listPending(user)).singleElement().satisfies(r -> {
            assertThat(r.getRelationLine()).isEqualTo("Ezt váltja: " + THREE);
            assertThat(r.getReplacesText()).isEqualTo(THREE);
            assertThat(r.getCanKeepBoth()).isTrue();
        });
    }

    @Test
    void testAccept_shouldReplaceTheContradictedFact_andKeepItAsHistory() {
        UUID user = users.populateUser("settle-accept@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, THREE, "train", 1);

        FactCandidateResponse decided = decide(user, contradicts(user, old.getId()), "accept", null);

        assertThat(currentTexts(user)).containsExactly(FIVE);
        KnowledgeFactEntity after = factRepository.findById(old.getId()).orElseThrow();
        assertThat(after.getSupersededBy()).isEqualTo(decided.getPromotedFactId());
        assertThat(after.isIncludeInPrompt()).isFalse();
        assertThat(facts.list(user)).filteredOn(f -> f.getFactText().equals(FIVE)).singleElement()
                .satisfies(f -> assertThat(f.getHistory()).singleElement()
                        .satisfies(h -> assertThat(h.getText()).isEqualTo(THREE)));
    }

    @Test
    void testRefine_shouldReplaceTheContradictedFact_withHisWording() {
        UUID user = users.populateUser("settle-refine@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, THREE, "train", 1);

        decide(user, contradicts(user, old.getId()), "refine", "Hetente négyszer úszom");

        assertThat(currentTexts(user)).containsExactly("Hetente négyszer úszom");
    }

    @Test
    void testKeepBoth_shouldLeaveTwoCurrentFacts_andNeverOfferToMergeThem() {
        UUID user = users.populateUser("settle-both@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, THREE, "train", 1);

        FactCandidateResponse decided = decide(user, contradicts(user, old.getId()), "keep_both", null);

        assertThat(currentTexts(user)).containsExactlyInAnyOrder(THREE, FIVE);
        assertThat(decided.getUserDecision()).isEqualTo("accept");
        assertThat(decided.getRelationLine()).isNull();
        assertThat(decided.getCanKeepBoth()).isNull();
        assertThat(mergeLedger.existsByCreatedByAndMemberKeyAndDeletedFalse(user,
                FactMergeLedgerEntity.keyOf(List.of(old.getId(), decided.getPromotedFactId())))).isTrue();
    }

    @Test
    void testKeepBoth_shouldBeRefused_whenTheProposalIsNotAConflict() {
        UUID user = users.populateUser("settle-both-wrong@test.local");
        LearnedFactEntity plain = contradicts(user, null);
        plain.setDecision("CREATE");
        learnedFactRepository.saveAndFlush(plain);

        assertThatThrownBy(() -> decide(user, plain, "keep_both", null)).isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(currentTexts(user)).isEmpty();
    }

    @Test
    void testAccept_shouldJustLearnTheSentence_whenTheNamedFactIsNoLongerCurrent() {
        UUID user = users.populateUser("settle-stale@test.local");
        KnowledgeFactEntity old = ended(user, THREE);
        LearnedFactEntity c = contradicts(user, old.getId());

        assertThat(candidates.listPending(user)).singleElement().satisfies(r -> {
            assertThat(r.getRelationLine()).isNull();
            assertThat(r.getCanKeepBoth()).isNull();
        });
        decide(user, c, "accept", null);

        assertThat(currentTexts(user)).containsExactly(FIVE);
        assertThat(factRepository.findById(old.getId()).orElseThrow().getSupersededBy()).isNull();
    }

    @Test
    void testAccept_shouldNeverTouchAnotherUsersFact() {
        UUID user = users.populateUser("settle-mine@test.local");
        UUID other = users.populateUser("settle-other@test.local");
        KnowledgeFactEntity theirs = knowledgeFacts.fact(other, THREE, "train", 1);

        decide(user, contradicts(user, theirs.getId()), "accept", null);

        assertThat(currentTexts(other)).containsExactly(THREE);
    }

    @Test
    void testAccept_shouldMeetTheFirstAnswer_whenTwoProposalsNameTheSameFact() {
        UUID user = users.populateUser("settle-two@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, THREE, "train", 1);
        LearnedFactEntity first = contradicts(user, old.getId());
        LearnedFactEntity second = contradicts(user, old.getId(), FOUR);
        decide(user, first, "accept", null);

        assertThat(candidates.listPending(user)).singleElement().satisfies(r -> {
            assertThat(r.getRelationLine()).isEqualTo("Ezt váltja: " + FIVE);
            assertThat(r.getCanKeepBoth()).isTrue();
        });
        FactCandidateResponse decided = decide(user, second, "accept", null);

        assertThat(currentTexts(user)).containsExactly(FOUR);
        assertThat(decided.getRelationLine()).as("a decided row does not say it replaces itself").isNull();
    }

    @Test
    void testKeepBoth_shouldKeepTheSuccessorApart_whenTheNamedFactWasReplacedSince() {
        UUID user = users.populateUser("settle-two-both@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, THREE, "train", 1);
        LearnedFactEntity first = contradicts(user, old.getId());
        LearnedFactEntity second = contradicts(user, old.getId(), FOUR);
        UUID five = decide(user, first, "accept", null).getPromotedFactId();

        UUID four = decide(user, second, "keep_both", null).getPromotedFactId();

        assertThat(currentTexts(user)).containsExactlyInAnyOrder(FIVE, FOUR);
        assertThat(mergeLedger.existsByCreatedByAndMemberKeyAndDeletedFalse(user,
                FactMergeLedgerEntity.keyOf(List.of(five, four)))).isTrue();
    }

    @Test
    void testAccept_shouldLeaveTheLastingFact_whenTheSentenceIsTemporary() {
        UUID user = users.populateUser("settle-temporary@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, THREE, "train", 1);
        LearnedFactEntity week = contradicts(user, old.getId(), "Ezen a héten ötször úszom");
        week.setValidTo(ownerToday.today().plusDays(3));
        week.setDuration("temporary");
        learnedFactRepository.saveAndFlush(week);

        assertThat(candidates.listPending(user)).singleElement().satisfies(r -> {
            assertThat(r.getRelationLine()).isEqualTo("Ehhez kapcsolódik: " + THREE);
            assertThat(r.getCanKeepBoth()).isNull();
        });
        decide(user, week, "accept", null);

        assertThat(currentTexts(user)).containsExactlyInAnyOrder(THREE, "Ezen a héten ötször úszom");
    }

    @Test
    void testForget_shouldHideTheTurnThatReplacedIt() {
        UUID user = users.populateUser("settle-forget@test.local");
        UUID message = messages.message(conversations.conversation(user), AiMessageEntity.ROLE_USER,
                "Már nem háromszor, hanem ötször úszom hetente.").getId();
        KnowledgeFactEntity old = knowledgeFacts.fact(user, THREE, "train", 1);
        LearnedFactEntity c = contradicts(user, old.getId());
        c.setDerivedFromMessageId(message);
        learnedFactRepository.saveAndFlush(c);
        UUID living = decide(user, c, "accept", null).getPromotedFactId();

        forget.forgetEarlierWording(user, living, THREE);

        assertThat(messageRepository.findById(message).orElseThrow().isExtractionBlocked()).isTrue();
        assertThat(currentTexts(user)).containsExactly(FIVE);
    }

    @Test
    void testDecide_shouldRefuseASecondAnswer() {
        UUID user = users.populateUser("settle-twice@test.local");
        LearnedFactEntity c = contradicts(user, knowledgeFacts.fact(user, THREE, "train", 1).getId());
        decide(user, c, "keep_both", null);

        assertThatThrownBy(() -> decide(user, c, "accept", null)).isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(currentTexts(user)).containsExactlyInAnyOrder(THREE, FIVE);
    }

    @Test
    void testReopen_shouldAnswerTheOpenProposalThatSaysTheSame() {
        UUID user = users.populateUser("settle-reopen-open@test.local");
        KnowledgeFactEntity fact = ended(user, THREE);
        contradicts(user, null, THREE);

        facts.reopen(user, fact.getId());

        assertThat(candidates.listPending(user)).isEmpty();
        assertThat(currentTexts(user)).containsExactly(THREE);
    }

    @Test
    void testReopen_shouldMakeAnEndedFactCurrentAgain_inThePromptToo() {
        UUID user = users.populateUser("settle-reopen@test.local");
        KnowledgeFactEntity fact = ended(user, THREE);
        assertThat(facts.list(user)).singleElement().satisfies(f -> {
            assertThat(f.getEnded()).isTrue();
            assertThat(f.getCanReopen()).isTrue();
        });
        assertThat(facts.renderPromptBlock(user)).doesNotContain(THREE);

        KnowledgeFactResponse reopened = facts.reopen(user, fact.getId());

        assertThat(reopened.getEnded()).isFalse();
        assertThat(reopened.getCanReopen()).isNull();
        assertThat(reopened.getValidFrom()).isEqualTo(ownerToday.today().minusDays(60));
        assertThat(currentTexts(user)).containsExactly(THREE);
        assertThat(facts.renderPromptBlock(user)).contains(THREE);
        KnowledgeFactEntity after = factRepository.findById(fact.getId()).orElseThrow();
        assertThat(after.getDuration()).isNull();
        assertThat(after.getOwnerConfirmedAt()).isNotNull();
    }

    @Test
    void testReopen_shouldChangeNothing_onASecondTap() {
        UUID user = users.populateUser("settle-reopen-twice@test.local");
        KnowledgeFactEntity fact = ended(user, THREE);
        facts.reopen(user, fact.getId());
        int once = factRepository.findById(fact.getId()).orElseThrow().getReinforcementCount();

        facts.reopen(user, fact.getId());

        assertThat(factRepository.findById(fact.getId()).orElseThrow().getReinforcementCount()).isEqualTo(once);
    }

    @Test
    void testReopen_shouldBeRefused_whenACurrentFactSaysTheSame() {
        UUID user = users.populateUser("settle-reopen-twin@test.local");
        KnowledgeFactEntity fact = ended(user, THREE);
        knowledgeFacts.fact(user, THREE.toLowerCase(), "train", 1);

        assertThatThrownBy(() -> facts.reopen(user, fact.getId())).isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(currentTexts(user)).hasSize(1);
    }

    @Test
    void testReopen_shouldBeRefused_forAnotherUsersFact() {
        UUID user = users.populateUser("settle-reopen-mine@test.local");
        UUID other = users.populateUser("settle-reopen-other@test.local");
        KnowledgeFactEntity theirs = ended(other, THREE);

        assertThatThrownBy(() -> facts.reopen(user, theirs.getId())).isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(currentTexts(other)).isEmpty();
    }
}
