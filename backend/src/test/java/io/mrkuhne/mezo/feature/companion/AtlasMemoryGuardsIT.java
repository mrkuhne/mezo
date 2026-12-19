package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.AtlasDecisionEngineIT.ScriptedEmbedding;
import io.mrkuhne.mezo.feature.companion.AtlasDecisionEngineIT.ScriptedLlm;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas memória fixes B3 / B4 / B5 / B6 (mezo-r36n9.485.23), decision engine + auto-learn on: a rejected or muted
 * fact does not come back auto-learned in other words (B3), the novelty guard sees past 60 known texts and goes blind
 * above the cap (B4), a relation "same" never overrides a conflict cue (B5), and restating an ended fact does not
 * reinforce the dead one (B6). Invented examples only.
 */
@ActiveProfiles("companion-fake")
@Import(AtlasDecisionEngineIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.auto-learn=true",
    "mezo.companion.atlas.explicit-remember=true",
    "mezo.companion.extraction.max-candidates-per-turn=5"
})
class AtlasMemoryGuardsIT extends AbstractIntegrationTest {

    @Autowired private FactExtractionService extraction;
    @Autowired private FactCandidateService candidates;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private DatabasePopulator users;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private ScriptedLlm llm;
    @Autowired private ScriptedEmbedding embedding;
    @Autowired private ForgetService forget;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;

    @BeforeEach
    void reset() {
        llm.reset();
        embedding.byKeyword.clear();
        embedding.fails.set(false);
    }

    private static String item(String fact, String confidence) {
        return "{\"fact\":\"" + fact + "\",\"category\":\"train\",\"owner\":\"mocor\",\"subject\":\"self\","
                + "\"modality\":\"asserted\",\"explicitness\":\"explicit\",\"quote\":\"" + fact.toLowerCase()
                + "\",\"duration\":\"durable\",\"sensitivity\":\"none\",\"topic\":\"edzes\",\"confidence\":\""
                + confidence + "\"}";
    }

    private static String safe(String fact) {
        return item(fact, "high");
    }

    private AiMessageEntity say(UUID user, String said, String... items) {
        llm.answer.set("[" + String.join(",", items) + "]");
        AiMessageEntity message = messages.message(conversations.conversation(user), AiMessageEntity.ROLE_USER, said);
        extraction.extractFromTurn(user, message.getId(), said, "Rendben.");
        return message;
    }

    private List<LearnedFactEntity> pending(UUID user) {
        return learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user);
    }

    private List<KnowledgeFactEntity> facts(UUID user) {
        return factRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user);
    }

    private void decide(UUID user, UUID candidate, FactDecisionRequest.DecisionEnum decision) {
        FactDecisionRequest request = new FactDecisionRequest();
        request.setDecision(decision);
        candidates.decide(user, candidate, request);
    }

    /** The owner turned a proposal down: „Szeretek futni”, with the paraphrase set to cosine 0.80. */
    private UUID rejectedRun(String email) {
        UUID user = users.populateUser(email);
        embedding.byKeyword.put("futni", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("futást", ScriptedEmbedding.at(0.80));
        say(user, "Szeretek futni.", item("Szeretek futni", "medium"));
        decide(user, pending(user).getFirst().getId(), FactDecisionRequest.DecisionEnum.REJECT);
        assertThat(pending(user)).isEmpty();
        return user;
    }

    // ---- B3 ----

    @Test
    void testAutoLearn_shouldProposeInsteadOfLearning_whenAParaphraseOfARejectedProposalComes() {
        UUID user = rejectedRun("atlas-b3-rejected@test.local");

        say(user, "Szeretem a futást.", safe("Szeretem a futást"));

        assertThat(facts(user)).as("never learned in other words without a yes").isEmpty();
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText).containsExactly("Szeretem a futást");
    }

    @Test
    void testAutoLearn_shouldStillGuardARejectedProposal_whenOnlyTheRejectedRowRemains() {
        UUID user = rejectedRun("atlas-b3-rejected-row@test.local");
        jdbc.update("update memory_forget_veto set is_deleted = true where created_by = ?", user);

        say(user, "Szeretem a futást.", safe("Szeretem a futást"));

        assertThat(facts(user)).isEmpty();
        assertThat(pending(user)).hasSize(1);
    }

    @Test
    void testAutoLearn_shouldProposeInsteadOfLearning_whenAParaphraseOfAMutedFactComes() {
        UUID user = users.populateUser("atlas-b3-muted@test.local");
        embedding.byKeyword.put("futni", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("futást", ScriptedEmbedding.at(0.80));
        KnowledgeFactEntity muted = knowledgeFacts.fact(user, "Szeretek futni", "train", 0);
        muted.mute(KnowledgeFactEntity.MUTED_USER, Instant.now());
        factRepository.saveAndFlush(muted);

        say(user, "Szeretem a futást.", safe("Szeretem a futást"));

        assertThat(facts(user)).extracting(KnowledgeFactEntity::getFactText).containsExactly("Szeretek futni");
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText).containsExactly("Szeretem a futást");
    }

    @Test
    void testAutoLearn_shouldProposeInsteadOfLearning_whenAParaphraseOfAForgetWithoutVectorComes() {
        UUID user = users.populateUser("atlas-b3-forget-novector@test.local");
        embedding.byKeyword.put("futni", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("futást", ScriptedEmbedding.at(0.80));
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Szeretek futni", "train", 0);
        forget.forgetFact(user, fact.getId());
        // the forget's embedding step failed (or has not run): its veto has no vector
        jdbc.update("update memory_forget_veto set embedding = null, embedding_version = null where created_by = ?",
                user);

        say(user, "Szeretem a futást.", safe("Szeretem a futást"));

        assertThat(facts(user)).isEmpty();
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText).containsExactly("Szeretem a futást");
    }

    @Test
    void testAutoLearn_shouldLearnTheParaphrase_whenNothingWasRejectedOrMuted() {
        UUID user = users.populateUser("atlas-b3-control@test.local");
        embedding.byKeyword.put("futást", ScriptedEmbedding.at(0.80));

        say(user, "Szeretem a futást.", safe("Szeretem a futást"));

        assertThat(facts(user)).extracting(KnowledgeFactEntity::getFactText).containsExactly("Szeretem a futást");
        assertThat(pending(user)).isEmpty();
    }

    @Test
    void testExtraction_shouldKeepTheExactVeto_whenARejectedTextIsRepeatedWordForWord() {
        UUID user = rejectedRun("atlas-b3-exact@test.local");

        say(user, "Szeretek futni.", safe("Szeretek futni"));

        assertThat(facts(user)).isEmpty();
        assertThat(pending(user)).isEmpty();
    }

    // ---- B4 ----

    /** Letters only: a digit in a text would raise a conflict cue and hide the novelty guard under test. */
    private static String knownText(int i) {
        StringBuilder id = new StringBuilder();
        for (int n = i; id.length() < 3; n /= 26) {
            id.append((char) ('a' + n % 26));
        }
        return "Ismert tényszöveg " + id;
    }

    @Test
    void testAutoLearn_shouldSeeAParaphraseBeyondTheOldSixtyTexts() {
        UUID user = users.populateUser("atlas-b4-found@test.local");
        embedding.byKeyword.put("Duna", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("folyóparton", ScriptedEmbedding.at(0.70));
        for (int i = 0; i < 80; i++) {
            knowledgeFacts.fact(user, knownText(i), "life", 1);
        }
        knowledgeFacts.fact(user, "Reggel a Duna-parton futok", "train", 0); // last in the pool order, lexically unrelated

        say(user, "Hajnalban a folyóparton kocogok.", safe("Hajnalban a folyóparton kocogok"));

        assertThat(facts(user)).extracting(KnowledgeFactEntity::getFactText).doesNotContain(
                "Hajnalban a folyóparton kocogok");
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText)
                .containsExactly("Hajnalban a folyóparton kocogok");
    }

    @Test
    void testAutoLearn_shouldWaitForAYes_whenThePoolIsLargerThanTheCap() {
        UUID user = users.populateUser("atlas-b4-truncated@test.local");
        for (int i = 0; i < 401; i++) {
            knowledgeFacts.fact(user, knownText(i), "life", 1);
        }

        say(user, "Hajnalban a folyóparton kocogok.", safe("Hajnalban a folyóparton kocogok"));

        assertThat(facts(user)).hasSize(401);
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText)
                .containsExactly("Hajnalban a folyóparton kocogok");
    }

    // ---- B5 ----

    @Test
    void testDecision_shouldAskInsteadOfReinforcing_whenTheJudgeSaysSameButTheNumbersDiffer() {
        UUID user = users.populateUser("atlas-b5-cue@test.local");
        embedding.byKeyword.put("edzek", ScriptedEmbedding.at(1.0));
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Heti 5-ször edzek", "train", 1);
        llm.labels.put("Heti 3-szor edzek", "SAME");

        say(user, "Heti 3-szor edzek.", safe("Heti 3-szor edzek"));

        assertThat(factRepository.findById(live.getId()).orElseThrow().getReinforcementCount()).isEqualTo(1);
        assertThat(pending(user)).singleElement().satisfies(c -> {
            assertThat(c.getDecision()).isEqualTo("REQUEST_CONFIRMATION");
            assertThat(c.getTargetFactId()).isEqualTo(live.getId());
        });
        assertThat(candidates.listPending(user)).singleElement()
                .satisfies(r -> assertThat(r.getRelationLine()).contains("Heti 5-ször edzek"));
    }

    // ---- B6 ----

    private KnowledgeFactEntity endedFact(UUID user, String text) {
        KnowledgeFactEntity ended = knowledgeFacts.fact(user, text, "train", 2);
        ended.setValidFrom(LocalDate.now().minusDays(60));
        ended.setValidTo(LocalDate.now().minusDays(10));
        return factRepository.saveAndFlush(ended);
    }

    private long currentWithText(UUID user, String text) {
        return facts(user).stream().filter(f -> f.getFactText().equals(text))
                .filter(f -> CurrentFactRule.isCurrent(f, LocalDate.now())).count();
    }

    @Test
    void testExtraction_shouldNotReinforceAnEndedFact_whenTheSentenceIsSaidAgain() {
        UUID user = users.populateUser("atlas-b6-ended@test.local");
        KnowledgeFactEntity ended = endedFact(user, "Jógázni járok");

        say(user, "Jógázni járok.", safe("Jógázni járok"));

        KnowledgeFactEntity after = factRepository.findById(ended.getId()).orElseThrow();
        assertThat(after.getReinforcementCount()).isEqualTo(2);
        assertThat(jdbc.queryForObject("select count(*) from app_notification where created_by = ? and kind = ?"
                + " and title like 'Egy tudás megerősödött%'", Integer.class, user, "fact_reinforced")).isZero();
        assertThat(currentWithText(user, "Jógázni járok")).isEqualTo(1); // auto-learned anew, a different row
        assertThat(facts(user).stream().filter(f -> f.getFactText().equals("Jógázni járok")
                && CurrentFactRule.isCurrent(f, LocalDate.now())).findFirst().orElseThrow().getId())
                .isNotEqualTo(ended.getId());
    }

    @Test
    void testExtraction_shouldProposeAnEndedFactAnew_andAcceptLeavesExactlyOneCurrentFact() {
        UUID user = users.populateUser("atlas-b6-accept@test.local");
        endedFact(user, "Jógázni járok");

        say(user, "Jógázni járok.", item("Jógázni járok", "medium"));

        assertThat(pending(user)).singleElement().satisfies(c -> assertThat(c.getDecision()).isEqualTo("CREATE"));
        decide(user, pending(user).getFirst().getId(), FactDecisionRequest.DecisionEnum.ACCEPT);
        assertThat(currentWithText(user, "Jógázni járok")).isEqualTo(1);
    }

    @Test
    void testExtraction_shouldStillReinforceAMutedFact_whenTheSentenceIsSaidAgain() {
        UUID user = users.populateUser("atlas-b6-muted@test.local");
        KnowledgeFactEntity muted = knowledgeFacts.fact(user, "Jógázni járok", "train", 0);
        muted.mute(KnowledgeFactEntity.MUTED_USER, Instant.now());
        factRepository.saveAndFlush(muted);

        say(user, "Jógázni járok.", safe("Jógázni járok"));

        assertThat(factRepository.findById(muted.getId()).orElseThrow().getReinforcementCount()).isEqualTo(1);
    }

    @Test
    void testExtraction_shouldPreferTheCurrentTwin_whenAnEndedAndACurrentFactShareTheText() {
        UUID user = users.populateUser("atlas-b6-both@test.local");
        endedFact(user, "Jógázni járok"); // reinforcement 2 would win the old text map
        KnowledgeFactEntity current = knowledgeFacts.fact(user, "Jógázni járok", "train", 0);

        say(user, "Jógázni járok.", safe("Jógázni járok"));

        assertThat(factRepository.findById(current.getId()).orElseThrow().getReinforcementCount()).isEqualTo(1);
        assertThat(pending(user)).isEmpty();
    }
}
