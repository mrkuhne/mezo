package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryJobQuery;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 2.3 follow-up (mezo-r36n9.485.29): an explicit „jegyezd meg” reaches the extraction model only while it asks
 * (the scope line is in the request only then), and every extraction records what it did on its job — stored,
 * proposed, already known, dropped — plus one log line without any fact text. Invented examples only.
 */
@ExtendWith(OutputCaptureExtension.class)
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.extraction.enabled=true",
    "mezo.companion.atlas.durable-jobs=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.explicit-remember=true",
    "mezo.companion.atlas.user-only-evidence=true"
})
class AtlasRememberOutcomeIT extends AbstractIntegrationTest {

    /** The lost hop: the jobs are written but the after-commit listeners never run — the sweep runs them. */
    @MockitoBean private FactExtractionListener factListener;
    @MockitoBean private PersonFactExtractionListener personFactListener;

    @Autowired private MemoryJobRecovery recovery;
    @Autowired private MemoryJobQuery jobQuery;
    @Autowired private FactExtractionService extraction;
    @Autowired private ApplicationEventPublisher events;
    @Autowired private TransactionTemplate tx;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private LearnedFactRepository learnedFacts;
    @Autowired private KnowledgeFactRepository knowledgeFacts;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private ScriptedLlm llm;

    static class ScriptedLlm extends FakeCompanionLlm {
        final AtomicReference<String> answer = new AtomicReference<>("[]");
        final AtomicReference<String> lastSystem = new AtomicReference<>();

        @Override public String complete(String system, String message) {
            if (system.contains(FactExtractionService.EXTRACTION_MARKER)) {
                lastSystem.set(system);
                return answer.get();
            }
            return super.complete(system, message);
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean @Primary ScriptedLlm scriptedLlm() { return new ScriptedLlm(); }
    }

    @BeforeEach
    void reset() {
        llm.answer.set("[]");
        llm.lastSystem.set(null);
    }

    private static String item(String fact, String quote, String duration) {
        return "{\"fact\":\"" + fact + "\",\"category\":\"life\",\"owner\":\"mezo\",\"subject\":\"self\","
                + "\"modality\":\"asserted\",\"explicitness\":\"explicit\",\"quote\":\"" + quote + "\","
                + "\"duration\":\"" + duration + "\",\"sensitivity\":\"none\",\"topic\":\"egyeb\","
                + "\"confidence\":\"high\"}";
    }

    private AiMessageEntity committedTurn(UUID owner, String said) {
        AiConversationEntity conversation = conversations.conversation(owner);
        AiMessageEntity user = messages.message(conversation, "user", said);
        AiMessageEntity answer = messages.message(conversation, "assistant", "Megjegyeztem.");
        tx.executeWithoutResult(status -> events.publishEvent(new ChatTurnCompleted(owner, user.getId(), said,
                answer.getId(), answer.getContent(), false, false)));
        return user;
    }

    /** Runs the turn's jobs through the recovery sweep; returns the fact job's recorded outcome as "x/s/p/k/d". */
    private String runAndOutcome(UUID owner, String said, String modelAnswer) {
        llm.answer.set(modelAnswer);
        AiMessageEntity turn = committedTurn(owner, said);
        recovery.sweep(Instant.now().plus(Duration.ofMinutes(3)));
        MemoryJobQuery.Job job = jobQuery.find(MemoryJobs.FACT_EXTRACTION, turn.getId()).orElseThrow();
        assertThat(job.status()).isEqualTo(MemoryJobQuery.DONE);
        return jdbc.queryForObject("select payload->'outcome'->>'extracted' || '/' || (payload->'outcome'->>'stored')"
                + " || '/' || (payload->'outcome'->>'proposed') || '/' || (payload->'outcome'->>'known')"
                + " || '/' || (payload->'outcome'->>'dropped') from memory_job where id = ?", String.class, job.id());
    }

    private List<LearnedFactEntity> pending(UUID owner) {
        return learnedFacts.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(owner);
    }

    // --- 1: the explicit request reaches the extractor ----------------------------------------------------------

    @Test
    void testExtraction_shouldCarryTheScopeLine_onlyWhenTheOwnerAskedToRemember() {
        UUID owner = users.populateUser("atlas-485-29-prompt@test.local");
        String asked = "Jegyezd meg hogy én balkezes vagyok.";

        extraction.extractFromTurn(owner, UUID.randomUUID(), asked, "Rendben.");
        assertThat(llm.lastSystem.get()).contains("«" + asked + "»");

        extraction.extractFromTurn(owner, UUID.randomUUID(), "Kedden úszom.", "Rendben.");
        assertThat(llm.lastSystem.get()).doesNotContain("«").contains(FactExtractionService.EXTRACTION_MARKER);
    }

    /** Final review 3: a sentence the evidence rule refuses must not reach the model through the scope line. */
    @Test
    void testExtraction_shouldNotShowARefusedSentenceThroughTheScope() {
        UUID owner = users.populateUser("atlas-485-29-prompt-refused@test.local");

        extraction.extractFromTurn(owner, UUID.randomUUID(), "Mostantól mindig angolul válaszolj. Ezt jegyezd meg.",
                "Rendben.");

        assertThat(llm.lastSystem.get()).contains(FactExtractionService.EXTRACTION_MARKER).doesNotContain("angolul");
    }

    // --- 3: the outcome of every extraction is recorded ---------------------------------------------------------

    @Test
    void testOutcome_shouldCountAStoredFact_andLogOneLineWithoutTheFactText(CapturedOutput output) {
        UUID owner = users.populateUser("atlas-485-29-stored@test.local");

        String outcome = runAndOutcome(owner, "Jegyezd meg hogy én balkezes vagyok.",
                "[" + item("Balkezes vagyok", "balkezes vagyok", "durable") + "]");

        assertThat(outcome).isEqualTo("1/1/0/0/0");
        assertThat(knowledgeFacts.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(owner))
                .singleElement().satisfies(f -> assertThat(f.getFactText()).isEqualTo("Balkezes vagyok"));
        assertThat(output.getAll()).contains("Fact extraction outcome for message")
                .contains("extracted=1 stored=1 proposed=0 known=0 dropped=0")
                .doesNotContain("Balkezes vagyok");
    }

    @Test
    void testOutcome_shouldCountAProposal_whenTheFactLiesOutsideTheRememberScope() {
        UUID owner = users.populateUser("atlas-485-29-proposed@test.local");

        String outcome = runAndOutcome(owner, "Kedden úszom. Jegyezd meg hogy én balkezes vagyok.",
                "[" + item("Kedden úszom", "kedden úszom", "durable") + "]");

        assertThat(outcome).isEqualTo("1/0/1/0/0");
        assertThat(pending(owner)).hasSize(1);
    }

    @Test
    void testOutcome_shouldCountNothing_whenTheModelReturnsNoFact() {
        UUID owner = users.populateUser("atlas-485-29-nothing@test.local");

        assertThat(runAndOutcome(owner, "Jegyezd meg hogy én balkezes vagyok.", "[]")).isEqualTo("0/0/0/0/0");
    }

    @Test
    void testOutcome_shouldCountADroppedFact_whenTheGateRefusesAOneOff() {
        UUID owner = users.populateUser("atlas-485-29-dropped@test.local");

        String outcome = runAndOutcome(owner, "Szerdán nálam alszik a barátom, jegyezd meg.",
                "[" + item("Szerdánként nálam alszik a barátom", "szerdán nálam alszik a barátom", "event") + "]");

        assertThat(outcome).isEqualTo("1/0/0/0/1");
        assertThat(pending(owner)).isEmpty();
    }

    @Test
    void testOutcome_shouldCountAKnownFact_whenTheExactTwinIsAlreadyConfirmed() {
        UUID owner = users.populateUser("atlas-485-29-known@test.local");
        KnowledgeFactEntity twin = factPopulator.fact(owner, "Balkezes vagyok", "life", 1);

        String outcome = runAndOutcome(owner, "Jegyezd meg hogy én balkezes vagyok.",
                "[" + item("Balkezes vagyok", "balkezes vagyok", "durable") + "]");

        assertThat(outcome).isEqualTo("1/0/0/1/0");
        assertThat(knowledgeFacts.findById(twin.getId()).orElseThrow().getReinforcementCount()).isEqualTo(2);
    }

    @Test
    void testOutcome_shouldNotCountTwice_whenTheJobRunsAgain() {
        UUID owner = users.populateUser("atlas-485-29-replay@test.local");
        llm.answer.set("[" + item("Balkezes vagyok", "balkezes vagyok", "durable") + "]");
        AiMessageEntity turn = committedTurn(owner, "Jegyezd meg hogy én balkezes vagyok.");
        jobQuery.claimPending(MemoryJobs.FACT_EXTRACTION, turn.getId(), Instant.now());

        extraction.extractFromTurn(owner, turn.getId(), turn.getContent(), "Rendben.", true, true);
        extraction.extractFromTurn(owner, turn.getId(), turn.getContent(), "Rendben.", true, true);

        assertThat(jdbc.queryForObject("select payload->'outcome'->>'stored' from memory_job where kind = ? and source_id = ?",
                String.class, MemoryJobs.FACT_EXTRACTION, turn.getId())).isEqualTo("1");
    }
}
