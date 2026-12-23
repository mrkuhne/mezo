package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactCandidateResponse;
import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.FactRelationJudge;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Atlas 2.2 (mezo-r36n9.485.6): with {@code decision-engine} on, every extracted candidate gets one code-decided
 * action — a repeat merges or reinforces instead of duplicating, an ambiguous neighbour costs exactly one relation
 * call per turn (none without one), the model calls run outside any transaction, an embedding outage falls back to
 * exact + lexical, and accepting CORRECT / REFINE / ARCHIVE acts on the existing fact. Vectors are scripted per
 * keyword so the cosine bands are exact. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.decision-engine=true"
})
class AtlasDecisionEngineIT extends AbstractIntegrationTest {

    @Autowired private FactExtractionService extraction;
    @Autowired private FactCandidateService candidates;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private DatabasePopulator users;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private OwnerToday ownerToday;
    @Autowired private ScriptedLlm llm;
    @Autowired private ForgetService forget;
    @Autowired private ScriptedEmbedding embedding;

    /** Extraction answers the test's array; the relation call answers per pair from {@link #labels}. */
    static class ScriptedLlm extends FakeCompanionLlm {
        final AtomicReference<String> answer = new AtomicReference<>("[]");
        final Map<String, String> labels = new LinkedHashMap<>();
        final AtomicBoolean relationFails = new AtomicBoolean();
        final AtomicInteger relationCalls = new AtomicInteger();
        final List<Boolean> transactionDuringCall = new CopyOnWriteArrayList<>();
        final AtomicReference<String> lastRelationMessage = new AtomicReference<>();

        @Override public String complete(String system, String message) {
            if (system.contains(FactExtractionService.EXTRACTION_MARKER)) {
                transactionDuringCall.add(TransactionSynchronizationManager.isActualTransactionActive());
                return answer.get();
            }
            if (system.startsWith(FactRelationJudge.RELATION_MARKER)) {
                transactionDuringCall.add(TransactionSynchronizationManager.isActualTransactionActive());
                relationCalls.incrementAndGet();
                lastRelationMessage.set(message);
                if (relationFails.get()) {
                    throw new IllegalStateException("relation model down");
                }
                List<String> out = new ArrayList<>();
                for (String block : message.split("\n\n")) {
                    String[] lines = block.split("\n");
                    String newText = lines[1].substring("ÚJ: ".length());
                    out.add("{\"pair\":\"" + lines[0] + "\",\"relation\":\"" + labels.getOrDefault(newText, "COEXISTS")
                            + "\"}");
                }
                return "[" + String.join(",", out) + "]";
            }
            return super.complete(system, message);
        }

        void reset() {
            answer.set("[]");
            labels.clear();
            relationFails.set(false);
            relationCalls.set(0);
            transactionDuringCall.clear();
            lastRelationMessage.set(null);
        }
    }

    /** A text naming a keyword gets that keyword's vector (exact cosines); every other text the fake's. */
    static class ScriptedEmbedding implements EmbeddingPort {
        final Map<String, float[]> byKeyword = new LinkedHashMap<>();
        final AtomicBoolean fails = new AtomicBoolean();
        private final FakeEmbeddingAdapter fake;

        ScriptedEmbedding(FakeEmbeddingAdapter fake) {
            this.fake = fake;
        }

        @Override public List<float[]> embedDocuments(List<String> texts) {
            if (fails.get()) {
                throw new IllegalStateException("embedding provider down");
            }
            return texts.stream().map(this::vector).toList();
        }

        @Override public float[] embedQuery(String text) {
            return vector(text);
        }

        private float[] vector(String text) {
            for (Map.Entry<String, float[]> e : byKeyword.entrySet()) {
                if (text.contains(e.getKey())) {
                    return e.getValue();
                }
            }
            return fake.embedDocuments(List.of(text)).getFirst();
        }

        /** A unit vector at {@code cosine} to the first axis (the anchor fact's vector is cosine 1). */
        static float[] at(double cosine) {
            float[] v = new float[DIMENSIONS];
            v[0] = (float) cosine;
            v[1] = (float) Math.sqrt(1 - cosine * cosine);
            return v;
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean @Primary ScriptedLlm scriptedLlm() { return new ScriptedLlm(); }

        @Bean @Primary ScriptedEmbedding scriptedEmbedding(FakeEmbeddingAdapter fake) {
            return new ScriptedEmbedding(fake);
        }
    }

    @BeforeEach
    void reset() {
        llm.reset();
        embedding.byKeyword.clear();
        embedding.fails.set(false);
    }

    private static String item(String fact, String category, String quote) {
        return "{\"fact\":\"" + fact + "\",\"category\":\"" + category + "\",\"owner\":\"mocor\",\"subject\":\"self\","
                + "\"modality\":\"asserted\",\"explicitness\":\"explicit\",\"quote\":\"" + quote + "\","
                + "\"duration\":\"durable\",\"sensitivity\":\"none\",\"topic\":\"edzes\",\"confidence\":\"high\"}";
    }

    private List<LearnedFactEntity> say(UUID user, String said, String fact) {
        llm.answer.set("[" + item(fact, "train", said.toLowerCase()) + "]");
        extraction.extractFromTurn(user, null, said, "Rendben.");
        return learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user);
    }

    private FactCandidateResponse accept(UUID user, LearnedFactEntity candidate) {
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        return candidates.decide(user, candidate.getId(), accept);
    }

    @Test
    void testExtract_shouldCreateWithoutARelationCall_whenNothingIsNear() {
        UUID user = users.populateUser("atlas-22-create@test.local");
        knowledgeFacts.fact(user, "Szeretem a lecsót", "fuel", 1);

        List<LearnedFactEntity> pending = say(user, "Reggel úszom.", "Reggel úszom.");

        assertThat(pending).singleElement().satisfies(c -> {
            assertThat(c.getDecision()).isEqualTo("CREATE");
            assertThat(c.getDecisionReason()).isEqualTo("new");
            assertThat(c.getSupportCount()).isEqualTo(1);
        });
        assertThat(llm.relationCalls.get()).isZero();
    }

    @Test
    void testExtract_shouldRunTheExtractionAndTheRelationCallOutsideATransaction() {
        UUID user = users.populateUser("atlas-22-tx@test.local");
        embedding.byKeyword.put("Duna", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("ajnalban", ScriptedEmbedding.at(0.86));
        knowledgeFacts.fact(user, "Reggel úszom a Duna uszodában", "train", 1);
        llm.labels.put("Hajnalban úszom.", "REFINEMENT");

        List<LearnedFactEntity> pending = say(user, "Hajnalban úszom.", "Hajnalban úszom.");

        assertThat(llm.relationCalls.get()).isEqualTo(1);
        assertThat(llm.transactionDuringCall).hasSize(2).containsOnly(false);
        assertThat(pending).singleElement().satisfies(c -> {
            assertThat(c.getDecision()).isEqualTo("REFINE");
            assertThat(c.getDecisionReason()).isEqualTo("vector:0.86+label:REFINEMENT");
            assertThat(c.getTargetFactId()).isNotNull();
        });
    }

    /** mezo-r36n9.485.32: a forgotten wording the owner wrote back into a living fact is that fact, not a tombstone. */
    @Test
    void testExtract_shouldReinforceALivingFact_thatSaysAForgottenWordingAgain() {
        UUID user = users.populateUser("atlas-22-back@test.local");
        forget.vetoFactText(user, "Reggel úszom.");
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Reggel úszom.", "train", 1);

        assertThat(say(user, "Reggel úszom.", "Reggel úszom.")).isEmpty();

        assertThat(factRepository.findById(live.getId()).orElseThrow().getReinforcementCount()).isEqualTo(2);
    }

    @Test
    void testExtract_shouldReinforceAStrongParaphraseOfALiveFact_withoutAskingTheModel() {
        UUID user = users.populateUser("atlas-22-reinforce@test.local");
        embedding.byKeyword.put("Duna uszodában", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("Duna-uszodába", ScriptedEmbedding.at(0.97));
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Reggel úszom a Duna uszodában", "train", 1);

        List<LearnedFactEntity> pending = say(user, "Reggelente a Duna-uszodába járok úszni.",
                "Reggelente a Duna-uszodába járok úszni.");

        assertThat(pending).isEmpty();
        assertThat(llm.relationCalls.get()).isZero();
        assertThat(factRepository.findById(live.getId()).orElseThrow().getReinforcementCount()).isEqualTo(2);
    }

    @Test
    void testExtract_shouldAskInsteadOfReinforcing_whenTheNumbersDiffer() {
        UUID user = users.populateUser("atlas-22-numbers@test.local");
        embedding.byKeyword.put("hetente 3", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("hetente 5", ScriptedEmbedding.at(0.98));
        knowledgeFacts.fact(user, "Futok hetente 3 alkalommal", "train", 1);
        llm.labels.put("Futok hetente 5 alkalommal.", "TEMPORAL_CHANGE");

        List<LearnedFactEntity> pending = say(user, "Mostanában futok hetente 5 alkalommal.",
                "Futok hetente 5 alkalommal.");

        assertThat(llm.relationCalls.get()).isEqualTo(1);
        assertThat(pending).singleElement().satisfies(c -> {
            assertThat(c.getDecision()).isEqualTo("SUPERSEDE");
            assertThat(c.getReplacesFactId()).isNotNull();
        });
    }

    @Test
    void testExtract_shouldMergeARepeatIntoThePendingProposal_insteadOfDuplicatingIt() {
        UUID user = users.populateUser("atlas-22-merge@test.local");
        embedding.byKeyword.put("jógázom", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("jógára", ScriptedEmbedding.at(0.88));
        say(user, "Kedden jógázom.", "Kedden jógázom.");
        say(user, "Kedden jógázom.", "Kedden jógázom."); // exact repeat
        llm.labels.put("Keddenként jógára járok.", "SAME");

        List<LearnedFactEntity> pending = say(user, "Keddenként jógára járok.", "Keddenként jógára járok.");

        assertThat(pending).singleElement().satisfies(c -> {
            assertThat(c.getCandidateText()).isEqualTo("Kedden jógázom.");
            assertThat(c.getSupportCount()).isEqualTo(3);
        });
    }

    @Test
    void testEmbeddingOutage_shouldFallBackToExactAndLexical_withoutLosingACandidate() {
        UUID user = users.populateUser("atlas-22-outage@test.local");
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Reggel úszom a Duna uszodában", "train", 1);
        embedding.fails.set(true);
        llm.labels.put("Reggelente úszom a Duna uszodában.", "SAME");

        List<LearnedFactEntity> afterParaphrase = say(user, "Reggelente úszom a Duna uszodában.",
                "Reggelente úszom a Duna uszodában.");
        List<LearnedFactEntity> afterNew = say(user, "Este jógázom.", "Este jógázom.");

        assertThat(afterParaphrase).isEmpty(); // lexical overlap → the relation call said SAME → reinforced
        assertThat(factRepository.findById(live.getId()).orElseThrow().getReinforcementCount()).isEqualTo(2);
        assertThat(afterNew).singleElement().satisfies(c -> assertThat(c.getDecision()).isEqualTo("CREATE"));
    }

    @Test
    void testRelationFailure_shouldAskTheOwner() {
        UUID user = users.populateUser("atlas-22-relfail@test.local");
        embedding.byKeyword.put("Duna", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("ajnalban", ScriptedEmbedding.at(0.85));
        knowledgeFacts.fact(user, "Reggel úszom a Duna uszodában", "train", 1);
        llm.relationFails.set(true);

        List<LearnedFactEntity> pending = say(user, "Hajnalban úszom.", "Hajnalban úszom.");

        assertThat(pending).singleElement().satisfies(c -> {
            assertThat(c.getDecision()).isEqualTo("REQUEST_CONFIRMATION");
            assertThat(c.getDecisionReason()).isEqualTo("relation:failed");
        });
    }

    @Test
    void testAcceptCorrect_shouldRewriteTheFactInPlace_keepingItsPreviousText() {
        UUID user = users.populateUser("atlas-22-correct@test.local");
        embedding.byKeyword.put("Budán", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("Pesten", ScriptedEmbedding.at(0.9));
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Budán lakom", "life", 1);
        llm.labels.put("Pesten lakom, nem Budán.", "CORRECTION");
        llm.answer.set("[" + item("Pesten lakom, nem Budán.", "life", "pesten lakom, nem budán") + "]");
        extraction.extractFromTurn(user, null, "Pesten lakom, nem Budán.", "Rendben.");
        LearnedFactEntity proposal = learnedFactRepository
                .findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user).getFirst();
        assertThat(proposal.getDecision()).isEqualTo("CORRECT");
        assertThat(candidates.listPending(user)).singleElement()
                .satisfies(r -> assertThat(r.getRelationLine()).isEqualTo("Ezt pontosítja: Budán lakom"));

        FactCandidateResponse decided = accept(user, proposal);

        assertThat(decided.getPromotedFactId()).isEqualTo(live.getId());
        KnowledgeFactEntity after = factRepository.findById(live.getId()).orElseThrow();
        assertThat(after.getFactText()).isEqualTo("Pesten lakom, nem Budán.");
        assertThat(after.getReinforcementCount()).isEqualTo(1);
        assertThat(after.getTopic()).isEqualTo("edzes"); // the candidate's labels travel with its sentence
        assertThat(after.getConfidence()).isEqualTo("high");
        assertThat(after.getDuration()).isEqualTo("durable");
        assertThat(learnedFactRepository.findById(proposal.getId()).orElseThrow().getPreviousText())
                .isEqualTo("Budán lakom");
        assertThat(factRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user))
                .hasSize(1);

        forget.forgetFact(user, live.getId()); // forget-v2 is off here: the old wording still goes with the fact

        assertThat(learnedFactRepository.findById(proposal.getId()).orElseThrow().getPreviousText()).isNull();
    }

    @Test
    void testAcceptArchive_shouldStopTheFactAtOnce_whenItBeganToday() {
        UUID user = users.populateUser("atlas-22-archive-today@test.local");
        embedding.byKeyword.put("teát", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("teázom", ScriptedEmbedding.at(0.84));
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Este teát iszom", "fuel", 1);
        llm.labels.put("Már nem teázom.", "ENDS");
        llm.answer.set("[" + item("Már nem teázom.", "fuel", "már nem teázom") + "]");
        extraction.extractFromTurn(user, null, "Már nem teázom.", "Rendben.");
        LearnedFactEntity proposal = learnedFactRepository
                .findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user).getFirst();
        assertThat(proposal.getDecision()).isEqualTo("ARCHIVE");

        accept(user, proposal);

        KnowledgeFactEntity after = factRepository.findById(live.getId()).orElseThrow();
        assertThat(after.getValidTo()).isEqualTo(ownerToday.today().minusDays(1));
        assertThat(after.getValidFrom()).isEqualTo(after.getValidTo());
        assertThat(CurrentFactRule.isCurrent(after, ownerToday.today())).isFalse();
    }

    @Test
    void testAcceptArchive_shouldEndTheFactTheDayBeforeAndMintNothing() {
        UUID user = users.populateUser("atlas-22-archive@test.local");
        embedding.byKeyword.put("kávét", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("kávézom", ScriptedEmbedding.at(0.84));
        KnowledgeFactEntity live = knowledgeFacts.factAt(user, "Reggel kávét iszom", "fuel",
                java.time.Instant.now().minus(java.time.Duration.ofDays(30)));
        llm.labels.put("Már nem kávézom.", "ENDS");
        llm.answer.set("[" + item("Már nem kávézom.", "fuel", "már nem kávézom") + "]");
        extraction.extractFromTurn(user, null, "Már nem kávézom.", "Rendben.");
        LearnedFactEntity proposal = learnedFactRepository
                .findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user).getFirst();
        assertThat(proposal.getDecision()).isEqualTo("ARCHIVE");
        assertThat(candidates.listPending(user)).singleElement()
                .satisfies(r -> assertThat(r.getRelationLine()).isEqualTo("Ezt zárja le: Reggel kávét iszom"));

        FactCandidateResponse decided = accept(user, proposal);

        assertThat(decided.getPromotedFactId()).isNull();
        assertThat(factRepository.findById(live.getId()).orElseThrow().getValidTo())
                .isEqualTo(ownerToday.today().minusDays(1));
        assertThat(factRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user))
                .hasSize(1);
    }

    @Test
    void testSupersedeFromALabel_shouldShowTheLineAndSupersedeOnAccept() {
        UUID user = users.populateUser("atlas-22-supersede@test.local");
        embedding.byKeyword.put("önyvelő", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("anár", ScriptedEmbedding.at(0.82));
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Könyvelő vagyok", "life", 1);
        llm.labels.put("Tanár vagyok.", "TEMPORAL_CHANGE");
        llm.answer.set("[" + item("Tanár vagyok.", "life", "tanár vagyok") + "]");
        extraction.extractFromTurn(user, null, "Tanár vagyok.", "Rendben.");
        LearnedFactEntity proposal = learnedFactRepository
                .findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user).getFirst();
        assertThat(candidates.listPending(user)).singleElement().satisfies(r -> {
            assertThat(r.getReplacesText()).isEqualTo("Könyvelő vagyok");
            assertThat(r.getRelationLine()).isEqualTo("Ezt váltja: Könyvelő vagyok");
        });

        UUID promoted = accept(user, proposal).getPromotedFactId();

        assertThat(factRepository.findById(live.getId()).orElseThrow().getSupersededBy()).isEqualTo(promoted);
    }
}
