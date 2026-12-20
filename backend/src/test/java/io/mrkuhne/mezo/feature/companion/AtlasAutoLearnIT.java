package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.AtlasDecisionEngineIT.ScriptedEmbedding;
import io.mrkuhne.mezo.feature.companion.AtlasDecisionEngineIT.ScriptedLlm;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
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
 * Atlas 2.3 (mezo-r36n9.485.7): with {@code auto-learn} and {@code explicit-remember} on, the safest new facts persist
 * without a yes (stamped, out of the inbox), everything sensitive, unsure or changing still waits for one, „jegyezd
 * meg” persists the turn's own facts (health too, and on a replay), a replayed job never auto-learns, and a revoked
 * fact never comes back — word for word or paraphrased. Invented examples only.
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
    // above the policy's own cap of 3, so the policy's cap is what the cap test sees (production: 3 = both caps)
    "mezo.companion.extraction.max-candidates-per-turn=5"
})
class AtlasAutoLearnIT extends AbstractIntegrationTest {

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

    private static String item(String fact, String category, String owner, String quote, String explicitness,
                               String sensitivity, String topic, String confidence) {
        return "{\"fact\":\"" + fact + "\",\"category\":\"" + category + "\",\"owner\":\"" + owner + "\","
                + "\"subject\":\"self\",\"modality\":\"asserted\",\"explicitness\":\"" + explicitness + "\","
                + "\"quote\":\"" + quote + "\",\"duration\":\"durable\",\"sensitivity\":\"" + sensitivity + "\","
                + "\"topic\":\"" + topic + "\",\"confidence\":\"" + confidence + "\"}";
    }

    private static String safe(String fact, String quote) {
        return item(fact, "train", "mocor", quote, "explicit", "none", "edzes", "high");
    }

    /** One real user message per turn: a relearn hides its message (forget-v2), so the turn needs a row. */
    private void say(UUID user, String said, String... items) {
        llm.answer.set("[" + String.join(",", items) + "]");
        UUID message = messages.message(conversations.conversation(user), AiMessageEntity.ROLE_USER, said).getId();
        extraction.extractFromTurn(user, message, said, "Rendben.");
    }

    private List<LearnedFactEntity> pending(UUID user) {
        return learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user);
    }

    private List<KnowledgeFactEntity> facts(UUID user) {
        return factRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user);
    }

    @Test
    void testAutoLearn_shouldPersistTheSafestNewFactStampedAndOutOfTheInbox() {
        UUID user = users.populateUser("atlas-23-auto@test.local");

        say(user, "Reggelente hatkor futok a parkban.", safe("Reggelente hatkor futok a parkban",
                "reggelente hatkor futok a parkban"));

        assertThat(pending(user)).isEmpty();
        assertThat(candidates.listPending(user)).isEmpty();
        assertThat(facts(user)).singleElement().satisfies(f -> {
            assertThat(f.getFactText()).isEqualTo("Reggelente hatkor futok a parkban");
            assertThat(f.getAutoLearnedKind()).isEqualTo(KnowledgeFactEntity.AUTO_LEARNED);
            assertThat(f.getAutoLearnedAt()).isNotNull();
            assertThat(f.getSource()).isEqualTo(KnowledgeFactEntity.SOURCE_CHAT);
            assertThat(f.getSensitivity()).isEqualTo("none");
        });
        LearnedFactEntity row = learnedFactRepository
                .findByCreatedByAndUserDecisionIsNotNullAndCreatedAtGreaterThanEqualAndCreatedAtLessThanAndDeletedFalse(
                        user, java.time.Instant.EPOCH, java.time.Instant.now().plusSeconds(60)).getFirst();
        assertThat(row.getUserDecision()).isEqualTo(LearnedFactEntity.DECISION_AUTO);
        assertThat(row.getPromotedFactId()).isEqualTo(facts(user).getFirst().getId());
        assertThat(row.getDecision()).isEqualTo("CREATE");
        // the owner is told, not asked: no „vár jóváhagyásra” notification for it
        assertThat(jdbc.queryForObject("select count(*) from app_notification where created_by = ? and kind = ?",
                Integer.class, user, "fact_candidate")).isZero();
    }

    @Test
    void testAutoLearn_shouldRefuseHealthEvenWhenModelSaysNone() {
        UUID user = users.populateUser("atlas-23-health@test.local");

        say(user, "Fáj a jobb térdem futás után.", item("Fáj a jobb térdem futás után", "health", "mocor",
                "fáj a jobb térdem futás után", "explicit", "none", "edzes", "high"));

        assertThat(facts(user)).isEmpty();
        assertThat(pending(user)).singleElement().satisfies(c -> assertThat(c.getSensitivity()).isEqualTo("health"));
    }

    @Test
    void testAutoLearn_shouldWaitForAYes_whenUnsureInferredOrAboutRelationships() {
        UUID user = users.populateUser("atlas-23-unsure@test.local");

        say(user, "Talán a reggeli edzés jobb nekem. A feleségemmel vasárnap kirándulunk.",
                item("A reggeli edzés jobb nekem", "train", "mocor", "talán a reggeli edzés jobb nekem", "explicit",
                        "none", "edzes", "medium"),
                item("Reggeli típus vagyok", "life", "mezo", "", "inferred", "none", "egyeb", "high"),
                item("A feleségemmel vasárnap kirándulunk", "life", "mezo", "a feleségemmel vasárnap kirándulunk",
                        "explicit", "none", "szabadido", "high"));

        assertThat(facts(user)).isEmpty();
        assertThat(pending(user)).hasSize(3);
    }

    @Test
    void testAutoLearn_shouldStopAtThreePerTurn() {
        UUID user = users.populateUser("atlas-23-cap@test.local");
        String said = "Reggel futok. Délben úszom. Este jógázom. Hétvégén biciklizek.";

        say(user, said, safe("Reggel futok", "reggel futok"), safe("Délben úszom", "délben úszom"),
                safe("Este jógázom", "este jógázom"), safe("Hétvégén biciklizek", "hétvégén biciklizek"));

        assertThat(facts(user)).hasSize(3).allSatisfy(f -> assertThat(f.getAutoLearnedKind()).isEqualTo("auto"));
        assertThat(pending(user)).singleElement()
                .satisfies(c -> assertThat(c.getCandidateText()).isEqualTo("Hétvégén biciklizek"));
    }

    @Test
    void testAutoLearn_shouldNeverActOnAChangeOfExistingKnowledge() {
        UUID user = users.populateUser("atlas-23-change@test.local");
        embedding.byKeyword.put("Duna", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("ajnalban", ScriptedEmbedding.at(0.86));
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Reggel úszom a Duna uszodában", "train", 1);
        llm.labels.put("Hajnalban úszom", "REFINEMENT");

        say(user, "Hajnalban úszom.", safe("Hajnalban úszom", "hajnalban úszom"));

        assertThat(pending(user)).singleElement().satisfies(c -> assertThat(c.getDecision()).isEqualTo("REFINE"));
        assertThat(factRepository.findById(live.getId()).orElseThrow().getFactText())
                .isEqualTo("Reggel úszom a Duna uszodában");
    }

    @Test
    void testAutoLearn_shouldNeverAutoLearnFromAReplayedJob() {
        UUID user = users.populateUser("atlas-23-replay@test.local");
        llm.answer.set("[" + safe("Reggelente hatkor futok", "reggelente hatkor futok") + "]");

        extraction.extractFromTurn(user, null, "Reggelente hatkor futok.", "Rendben.", true, true);

        assertThat(facts(user)).isEmpty();
        assertThat(pending(user)).hasSize(1);
    }

    @Test
    void testRemember_shouldPersistHealthInferredAndUnsureFacts_evenOnAReplay() {
        UUID user = users.populateUser("atlas-23-remember@test.local");
        llm.answer.set("[" + item("Fáj a térdem lépcsőzés után", "health", "deru", "fáj a térdem lépcsőzés után",
                "inferred", "health", "egeszseg", "low") + "]");

        extraction.extractFromTurn(user, null, "Jegyezd meg: fáj a térdem lépcsőzés után.", "Rendben.", true, true);

        assertThat(pending(user)).isEmpty();
        assertThat(facts(user)).singleElement().satisfies(f -> {
            assertThat(f.getAutoLearnedKind()).isEqualTo(KnowledgeFactEntity.AUTO_REMEMBERED);
            assertThat(f.getSensitivity()).isEqualTo("health");
        });
    }

    @Test
    void testRemember_shouldCoverOnlyTheSentenceTheRequestPointsAt() {
        UUID user = users.populateUser("atlas-23-remember-scope@test.local");

        say(user, "Jegyezd meg, hogy kedden edzek. Amúgy cukorbeteg vagyok.",
                safe("Kedden edzek", "kedden edzek"),
                item("Cukorbeteg vagyok", "health", "deru", "cukorbeteg vagyok", "explicit", "health", "egeszseg",
                        "high"));

        assertThat(facts(user)).singleElement().satisfies(f -> {
            assertThat(f.getFactText()).isEqualTo("Kedden edzek");
            assertThat(f.getAutoLearnedKind()).isEqualTo(KnowledgeFactEntity.AUTO_REMEMBERED);
        });
        assertThat(pending(user)).singleElement().satisfies(c -> {
            assertThat(c.getCandidateText()).isEqualTo("Cukorbeteg vagyok");
            assertThat(c.getSensitivity()).isEqualTo("health");
        });
    }

    @Test
    void testRemember_shouldKeepAHealthFactOfTheRequestSentenceItself() {
        UUID user = users.populateUser("atlas-23-remember-health@test.local");

        say(user, "Kedden edzek. Jegyezd meg, hogy cukorbeteg vagyok.",
                item("Cukorbeteg vagyok", "health", "deru", "cukorbeteg vagyok", "explicit", "health", "egeszseg",
                        "high"));

        assertThat(pending(user)).isEmpty();
        assertThat(facts(user)).singleElement().satisfies(f ->
                assertThat(f.getAutoLearnedKind()).isEqualTo(KnowledgeFactEntity.AUTO_REMEMBERED));
    }

    @Test
    void testRemember_shouldPointAtThePreviousSentenceWhenTheRequestIsBare() {
        UUID user = users.populateUser("atlas-23-remember-bare@test.local");

        say(user, "Kedden edzek. Ezt jegyezd meg. Amúgy cukorbeteg vagyok.",
                safe("Kedden edzek", "kedden edzek"),
                item("Cukorbeteg vagyok", "health", "deru", "cukorbeteg vagyok", "explicit", "health", "egeszseg",
                        "high"));

        assertThat(facts(user)).singleElement().satisfies(f -> assertThat(f.getFactText()).isEqualTo("Kedden edzek"));
        assertThat(pending(user)).singleElement()
                .satisfies(c -> assertThat(c.getCandidateText()).isEqualTo("Cukorbeteg vagyok"));
    }

    @Test
    void testRemember_shouldStillDropWhatIsNotTheUsersOwnClaim() {
        UUID user = users.populateUser("atlas-23-remember-other@test.local");

        say(user, "Jegyezd meg: Lili utálja a hétfőt.", "{\"fact\":\"Utálom a hétfőt\",\"category\":\"life\","
                + "\"owner\":\"mezo\",\"subject\":\"other\",\"modality\":\"asserted\",\"explicitness\":\"explicit\","
                + "\"quote\":\"lili utálja a hétfőt\",\"duration\":\"durable\",\"sensitivity\":\"none\","
                + "\"topic\":\"egyeb\",\"confidence\":\"high\"}");

        assertThat(facts(user)).isEmpty();
        assertThat(pending(user)).isEmpty();
    }

    @Test
    void testRemember_shouldKeepAChangeAsAProposal() {
        UUID user = users.populateUser("atlas-23-remember-change@test.local");
        embedding.byKeyword.put("Duna", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("ajnalban", ScriptedEmbedding.at(0.86));
        knowledgeFacts.fact(user, "Reggel úszom a Duna uszodában", "train", 1);
        llm.labels.put("Hajnalban úszom", "REFINEMENT");

        say(user, "Jegyezd meg: hajnalban úszom.", safe("Hajnalban úszom", "hajnalban úszom"));

        assertThat(pending(user)).singleElement().satisfies(c -> assertThat(c.getDecision()).isEqualTo("REFINE"));
    }

    @Test
    void testRevoke_shouldNeverRelearnTheFact_wordForWordOrParaphrased() {
        UUID user = users.populateUser("atlas-23-revoke@test.local");
        embedding.byKeyword.put("hatkor futok", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("hat órakor kocogok", ScriptedEmbedding.at(0.95));
        say(user, "Reggelente hatkor futok.", safe("Reggelente hatkor futok", "reggelente hatkor futok"));
        KnowledgeFactEntity learned = facts(user).getFirst();
        assertThat(learned.getAutoLearnedKind()).isEqualTo("auto");

        forget.forgetFact(user, learned.getId()); // „Visszavonom” on the chip = DELETE /fact/{id}

        say(user, "Reggelente hatkor futok.", safe("Reggelente hatkor futok", "reggelente hatkor futok"));
        say(user, "Reggel hat órakor kocogok.", safe("Reggel hat órakor kocogok", "reggel hat órakor kocogok"));
        assertThat(facts(user)).isEmpty();
        assertThat(pending(user)).isEmpty();
    }

    @Test
    void testAutoLearn_shouldWaitForAYes_whenTheParaphraseGuardCannotRun() {
        UUID user = users.populateUser("atlas-23-outage-guard@test.local");
        embedding.byKeyword.put("hatkor futok", ScriptedEmbedding.at(1.0));
        say(user, "Reggelente hatkor futok.", safe("Reggelente hatkor futok", "reggelente hatkor futok"));
        forget.forgetFact(user, facts(user).getFirst().getId());
        // the forget's own vector is stored after its commit — the outage starts once it is there
        org.awaitility.Awaitility.await().atMost(java.time.Duration.ofSeconds(10)).until(() -> Boolean.TRUE.equals(
                jdbc.queryForObject("select exists (select 1 from memory_forget_veto where created_by = ? "
                        + "and embedding is not null)", Boolean.class, user)));
        embedding.fails.set(true); // the provider is down: a restatement of the forgotten fact cannot be recognised

        say(user, "Reggel hat órakor kocogok.", safe("Reggel hat órakor kocogok", "reggel hat órakor kocogok"));

        assertThat(facts(user)).as("never learned without a yes while the guard is blind").isEmpty();
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText)
                .containsExactly("Reggel hat órakor kocogok");
    }

    @Test
    void testAutoLearn_shouldWaitForAYes_whenNeighboursCannotBeCompared() {
        UUID user = users.populateUser("atlas-23-outage-lookup@test.local");
        say(user, "Reggelente hatkor futok a parkban.", safe("Reggelente hatkor futok a parkban",
                "reggelente hatkor futok a parkban"));
        embedding.fails.set(true);

        say(user, "Esténként úszni járok.", safe("Esténként úszni járok", "esténként úszni járok"));

        assertThat(facts(user)).extracting(KnowledgeFactEntity::getFactText)
                .containsExactly("Reggelente hatkor futok a parkban");
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText)
                .containsExactly("Esténként úszni járok");
    }

    @Test
    void testAutoLearn_shouldWaitForAYes_whenCloseToAForgottenFactButUnderTheVeto() {
        UUID user = users.populateUser("atlas-23-near-veto@test.local");
        embedding.byKeyword.put("hatkor futok", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("hajnalban kocogok", ScriptedEmbedding.at(0.75)); // a real paraphrase: under 0.88
        say(user, "Reggelente hatkor futok.", safe("Reggelente hatkor futok", "reggelente hatkor futok"));
        forget.forgetFact(user, facts(user).getFirst().getId());
        org.awaitility.Awaitility.await().atMost(java.time.Duration.ofSeconds(10)).until(() -> Boolean.TRUE.equals(
                jdbc.queryForObject("select exists (select 1 from memory_forget_veto where created_by = ? "
                        + "and embedding is not null)", Boolean.class, user)));

        say(user, "Mostanában hajnalban kocogok.", safe("Mostanában hajnalban kocogok", "mostanában hajnalban kocogok"));

        assertThat(facts(user)).as("near a forgotten fact: never learned without a yes").isEmpty();
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText)
                .containsExactly("Mostanában hajnalban kocogok");
    }

    @Test
    void testAutoLearn_shouldWaitForAYes_whenNearKnownKnowledgeTheEngineCalledNew() {
        UUID user = users.populateUser("atlas-23-novelty@test.local");
        embedding.byKeyword.put("Duna", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("folyóparton", ScriptedEmbedding.at(0.70)); // under the judge band: CREATE
        say(user, "Reggelente a Duna-parton futok.", safe("Reggelente a Duna-parton futok",
                "reggelente a duna-parton futok"));

        say(user, "Hajnalban a folyóparton kocogok.", safe("Hajnalban a folyóparton kocogok",
                "hajnalban a folyóparton kocogok"));

        assertThat(facts(user)).extracting(KnowledgeFactEntity::getFactText)
                .containsExactly("Reggelente a Duna-parton futok");
        assertThat(pending(user)).extracting(LearnedFactEntity::getCandidateText)
                .containsExactly("Hajnalban a folyóparton kocogok");
    }
}
