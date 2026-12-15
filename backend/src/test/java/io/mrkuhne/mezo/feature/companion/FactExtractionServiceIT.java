package io.mrkuhne.mezo.feature.companion;

import io.mrkuhne.mezo.feature.appnotification.repository.AppNotificationRepository;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * The V1.2 post-turn extractor against the fake LLM — the fake answers extraction calls
 * (system prompt keyed on EXTRACTION_MARKER) with the [fake-facts:<json>] sentinel found
 * in the turn content, so parse/dedupe/cap logic is fully deterministic and LLM-free.
 *
 * <p>No class-level {@code @Transactional} — an emit-reachable service running under
 * {@code AppNotificationEmitter}'s {@code REQUIRES_NEW} deadlocks against an uncommitted
 * test-user row (bd mezo-gzhp.1 precedent). Isolation comes from {@code ResetDatabase} via
 * {@link AbstractIntegrationTest}.
 */
@ActiveProfiles("companion-fake")
class FactExtractionServiceIT extends AbstractIntegrationTest {

    @Autowired private FactExtractionService factExtractionService;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactRepository knowledgeFactRepository;
    @Autowired private AppNotificationRepository appNotificationRepository;
    @Autowired private KnowledgeFactPopulator knowledgeFactPopulator;
    @Autowired private LearnedFactPopulator learnedFactPopulator;
    @Autowired private AiConversationPopulator conversationPopulator;
    @Autowired private AiMessagePopulator messagePopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private PersonPopulator personPopulator;

    private List<LearnedFactEntity> pending(UUID userId) {
        return learnedFactRepository
                .findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(userId);
    }

    @Test
    void testExtractFromTurn_shouldPersistCandidates_whenLlmReturnsFacts() {
        UUID userId = databasePopulator.populateUser("extract-happy@test.local");
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        UUID messageId = messagePopulator
                .message(conversation, AiMessageEntity.ROLE_USER, "mesélek magamról").getId();
        String content = "mesélek magamról [fake-facts:[" +
                "{\"fact\":\"Laktózérzékeny\",\"category\":\"health\"}," +
                "{\"fact\":\"Reggel edz szívesen\",\"category\":\"train\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, messageId, content, "értem, felírtam");

        assertThat(persisted).isEqualTo(2);
        List<LearnedFactEntity> candidates = pending(userId);
        assertThat(candidates).extracting(LearnedFactEntity::getCandidateText)
                .containsExactlyInAnyOrder("Laktózérzékeny", "Reggel edz szívesen");
        assertThat(candidates).extracting(LearnedFactEntity::getCategory)
                .containsExactlyInAnyOrder("health", "train");
        assertThat(candidates).allSatisfy(c -> {
            assertThat(c.getDerivedFromMessageId()).isEqualTo(messageId);
            assertThat(c.getUserDecision()).isNull();
        });
        assertThat(appNotificationRepository.findByCreatedByAndReadAtIsNullAndDeletedFalse(userId))
                .filteredOn(n -> n.getKind().equals("fact_candidate"))
                .hasSize(2)
                .allSatisfy(n -> assertThat(n.getDeeplink()).isEqualTo("/mezo/rolad"));
    }

    /** Atlas 1.2 off case: with supersede-on-correction off, no fact is offered and a "replaces" answer is ignored. */
    @Test
    void testExtractFromTurn_shouldIgnoreReplaces_whenTheAtlasSwitchIsOff() {
        UUID userId = databasePopulator.populateUser("extract-replaces-off@test.local");
        knowledgeFactPopulator.fact(userId, "Fáj a jobb térdem futás után", "health", 1);
        String content = "a térdem rendbe jött [fake-facts:[" +
                "{\"fact\":\"A térdem teljesen rendbe jött\",\"category\":\"health\",\"replaces\":\"F1\"}]]";

        factExtractionService.extractFromTurn(userId, null, content, "örülök");

        assertThat(pending(userId)).singleElement()
                .satisfies(c -> assertThat(c.getReplacesFactId()).isNull());
    }

    @Test
    void testExtractFromTurn_shouldPersistTheProposedOwner_whenValid() {
        UUID userId = databasePopulator.populateUser("extract-owner-valid@test.local");
        String content = "mesélek magamról [fake-facts:[" +
                "{\"fact\":\"Hétvégén később fekszem le\",\"category\":\"health\",\"owner\":\"szunya\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "értem");

        assertThat(persisted).isEqualTo(1);
        assertThat(pending(userId).getFirst().getOwner()).isEqualTo("szunya");
    }

    @Test
    void testExtractFromTurn_shouldFallBackToCategoryDefault_whenProposedOwnerIsInvalid() {
        UUID userId = databasePopulator.populateUser("extract-owner-invalid@test.local");
        String content = "mesélek magamról [fake-facts:[" +
                "{\"fact\":\"Szeretem a zabot\",\"category\":\"fuel\",\"owner\":\"doki\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "értem");

        assertThat(persisted).isEqualTo(1);
        LearnedFactEntity candidate = pending(userId).getFirst();
        assertThat(candidate.getCandidateText()).isEqualTo("Szeretem a zabot");
        assertThat(candidate.getOwner()).isEqualTo("falat"); // invalid owner falls back to the category default
    }

    @Test
    void testExtractFromTurn_shouldDefaultOwnerToCategory_whenOwnerAbsent() {
        UUID userId = databasePopulator.populateUser("extract-owner-absent@test.local");
        String content = "mesélek magamról [fake-facts:[" +
                "{\"fact\":\"Reggel edz szívesen\",\"category\":\"train\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "értem");

        assertThat(persisted).isEqualTo(1);
        assertThat(pending(userId).getFirst().getOwner()).isEqualTo("mocor");
    }

    @Test
    void testExtractFromTurn_shouldSkipDuplicates_whenFactAlreadyConfirmedOrPending() {
        UUID userId = databasePopulator.populateUser("extract-dupe@test.local");
        knowledgeFactPopulator.fact(userId, "Laktózérzékeny", "health", 3);
        learnedFactPopulator.candidate(userId, "Reggel edz  Szívesen", "train", null);
        String content = "ismétlem magam [fake-facts:[" +
                "{\"fact\":\"laktózérzékeny\",\"category\":\"health\"}," +
                "{\"fact\":\"Reggel edz szívesen\",\"category\":\"train\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "tudom");

        assertThat(persisted).isZero();
        assertThat(pending(userId)).hasSize(1); // only the pre-seeded candidate
    }

    @Test
    void testExtractFromTurn_shouldReinforceConfirmedFact_whenDuplicateExtracted() {
        UUID userId = databasePopulator.populateUser("extract-reinforce@test.local");
        KnowledgeFactEntity fact = knowledgeFactPopulator.fact(userId, "Reggel edzik szívesebben", "train", 0);
        String content = "megint mondom [fake-facts:[" +
                "{\"fact\":\"reggel   edzik szívesebben\",\"category\":\"train\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "tudom");

        assertThat(persisted).isZero(); // no new candidate — the confirmed fact got reinforced instead
        KnowledgeFactEntity reloaded = knowledgeFactRepository.findById(fact.getId()).orElseThrow();
        assertThat(reloaded.getReinforcementCount()).isEqualTo(1);
        assertThat(reloaded.getLastReinforcedAt()).isNotNull();
        assertThat(appNotificationRepository.findByCreatedByAndReadAtIsNullAndDeletedFalse(userId))
                .anySatisfy(n -> {
                    assertThat(n.getKind()).isEqualTo("fact_reinforced");
                    assertThat(n.getDeeplink()).isEqualTo("/insights/knowledge");
                });
    }

    @Test
    void testExtractFromTurn_shouldNotReinforce_whenDuplicateOfPendingCandidate() {
        UUID userId = databasePopulator.populateUser("extract-noreinforce@test.local");
        learnedFactPopulator.candidate(userId, "esti kávé rontja az alvását", "health", null);
        String content = "ismétlés [fake-facts:[" +
                "{\"fact\":\"Esti kávé rontja az alvását\",\"category\":\"health\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "tudom");

        assertThat(persisted).isZero();
        assertThat(pending(userId)).hasSize(1); // still exactly the pre-seeded candidate, nothing reinforced
    }

    @Test
    void testExtractFromTurn_shouldCapCandidates_whenMoreThanBudget() {
        UUID userId = databasePopulator.populateUser("extract-cap@test.local");
        String content = "sok tény [fake-facts:[" +
                "{\"fact\":\"tény-1\",\"category\":\"life\"}," +
                "{\"fact\":\"tény-2\",\"category\":\"life\"}," +
                "{\"fact\":\"tény-3\",\"category\":\"life\"}," +
                "{\"fact\":\"tény-4\",\"category\":\"life\"}," +
                "{\"fact\":\"tény-5\",\"category\":\"life\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "ok");

        assertThat(persisted).isEqualTo(3); // mezo.companion.extraction.max-candidates-per-turn
    }

    @Test
    void testExtractFromTurn_shouldDropInvalidItems_whenCategoryUnknownOrFactBlank() {
        UUID userId = databasePopulator.populateUser("extract-invalid@test.local");
        String content = "vegyes [fake-facts:[" +
                "{\"fact\":\"jó tény\",\"category\":\"fuel\"}," +
                "{\"fact\":\"rossz kategória\",\"category\":\"sport\"}," +
                "{\"fact\":\"\",\"category\":\"life\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "ok");

        assertThat(persisted).isEqualTo(1);
        assertThat(pending(userId).getFirst().getCandidateText()).isEqualTo("jó tény");
    }

    @Test
    void testExtractFromTurn_shouldPersistNothing_whenLlmAnswerIsNotJson() {
        UUID userId = databasePopulator.populateUser("extract-broken@test.local");

        int persisted = factExtractionService.extractFromTurn(
                userId, null, "törött [fake-facts:not-json]", "ok");

        assertThat(persisted).isZero();
        assertThat(pending(userId)).isEmpty();
    }

    @Test
    void testExtractFromTurn_shouldPersistNothing_whenNoFactsInTurn() {
        UUID userId = databasePopulator.populateUser("extract-empty@test.local");

        int persisted = factExtractionService.extractFromTurn(userId, null, "szia", "szia Daniel");

        assertThat(persisted).isZero();
        assertThat(pending(userId)).isEmpty();
    }

    @Test
    void testExtractFromTurn_shouldDropCandidateNamingAKnownPerson_whenPeopleIsOn() {
        UUID userId = databasePopulator.populateUser("extract-person-first@test.local");
        personPopulator.createPerson(userId, "Barbi");
        String content = "mesélek [fake-facts:[" +
                "{\"fact\":\"Barbival egyre közelebb kerülünk egymáshoz\",\"category\":\"life\"}," +
                "{\"fact\":\"Szeretek reggel futni\",\"category\":\"train\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "értem");

        // mezo-d6ivw.13: the person memory owns what is about a named person — no duplicate proposal
        assertThat(persisted).isEqualTo(1);
        assertThat(pending(userId)).extracting(LearnedFactEntity::getCandidateText)
                .containsExactly("Szeretek reggel futni");
    }

    @Test
    void testExtractFromTurn_shouldKeepCandidate_whenTheNamedPersonIsOnlyACandidate() {
        UUID userId = databasePopulator.populateUser("extract-person-candidate@test.local");
        personPopulator.createCandidate(userId, "Barbi", "még nem ismert");
        String content = "mesélek [fake-facts:[" +
                "{\"fact\":\"Barbival szeretek sétálni\",\"category\":\"life\"}]]";

        int persisted = factExtractionService.extractFromTurn(userId, null, content, "értem");

        assertThat(persisted).isEqualTo(1); // only ACTIVE persons own facts (person memory grounding)
    }
}
