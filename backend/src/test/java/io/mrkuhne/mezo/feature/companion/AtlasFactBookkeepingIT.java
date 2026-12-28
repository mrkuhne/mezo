package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.FactSupersession;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 5.3 (mezo-r36n9.485.26, .28): a fact's own validity end survives being replaced and released, a correction that
 * ends before the fact began can be accepted, two overlapping writes never store one fact twice, and full ties rank the
 * same way every time. Not transactional: the overlaps need real, separate transactions. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.decision-engine=true"
})
class AtlasFactBookkeepingIT extends AbstractIntegrationTest {

    @Autowired private FactExtractionService extraction;
    @Autowired private FactCandidateService candidates;
    @Autowired private FactSupersession supersession;
    @Autowired private ForgetService forget;
    @Autowired private KnowledgeFactService facts;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private LearnedFactPopulator candidatePopulator;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;
    @Autowired private TransactionTemplate tx;
    @Autowired private JdbcTemplate jdbc;

    @Test
    void testSupersede_shouldNotProlongAFactThatHadAlreadyEnded_andUnmuteShouldGiveItsOwnEndBack() {
        UUID user = users.populateUser("atlas53-own-end@test.local");
        LocalDate ended = ownerToday.today().minusDays(40);
        KnowledgeFactEntity old = fact(user, "Heti kétszer jógázik.", ownerToday.today().minusDays(200), ended);
        KnowledgeFactEntity fresh = fact(user, "Heti egyszer jógázik.", ownerToday.today().minusDays(5), null);

        replace(user, old, fresh, ownerToday.today().minusDays(5));

        assertThat(reload(old).getValidTo()).as("it had ended before it was replaced").isEqualTo(ended);

        facts.update(user, old.getId(), UpdateFactRequest.builder().includeInPrompt(true).build());

        assertThat(reload(old).getValidTo()).as("its own end is not the supersession's to clear").isEqualTo(ended);
        assertThat(reload(old).getSupersededBy()).isNull();
    }

    @Test
    void testRelease_shouldGiveBackAFutureEnd_whenTheSuccessorIsForgotten() {
        UUID user = users.populateUser("atlas53-future-end@test.local");
        LocalDate planned = ownerToday.today().plusDays(30);
        KnowledgeFactEntity old = fact(user, "A nyári tábor idején reggel fut.", ownerToday.today().minusDays(20), planned);
        KnowledgeFactEntity fresh = fact(user, "A tábor idején este fut.", ownerToday.today(), null);
        replace(user, old, fresh, ownerToday.today());
        assertThat(reload(old).getValidTo()).isEqualTo(ownerToday.today().minusDays(1));

        forget.forgetFact(user, fresh.getId());

        assertThat(reload(old).getValidTo()).isEqualTo(planned);
        assertThat(reload(old).getSupersededBy()).isNull();
    }

    /** A supersession's own end still goes with the link (Atlas 1.2). */
    @Test
    void testUnmute_shouldClearTheEndTheSupersessionWrote() {
        UUID user = users.populateUser("atlas53-written-end@test.local");
        KnowledgeFactEntity old = fact(user, "Reggelire zabkását eszik.", ownerToday.today().minusDays(60), null);
        KnowledgeFactEntity fresh = fact(user, "Reggelire rántottát eszik.", ownerToday.today(), null);
        replace(user, old, fresh, ownerToday.today());

        facts.update(user, old.getId(), UpdateFactRequest.builder().includeInPrompt(true).build());

        assertThat(reload(old).getValidTo()).isNull();
    }

    @Test
    void testUnmute_shouldKeepAMergedFactsOwnEnd() {
        UUID user = users.populateUser("atlas53-merged-end@test.local");
        LocalDate planned = ownerToday.today().plusDays(10);
        KnowledgeFactEntity a = fact(user, "Januárban húsmentesen étkezik.", ownerToday.today().minusDays(3), planned);
        KnowledgeFactEntity b = fact(user, "Januárban nem eszik húst.", ownerToday.today().minusDays(3), null);
        LearnedFactEntity merge = candidatePopulator.mergeCandidate(user, "Januárban húsmentes.", "fuel",
                List.of(a.getId(), b.getId()));
        candidates.decide(user, merge.getId(), decision(FactDecisionRequest.DecisionEnum.ACCEPT));
        assertThat(reload(a).getMutedReason()).isEqualTo(KnowledgeFactEntity.MUTED_MERGED);

        facts.update(user, a.getId(), UpdateFactRequest.builder().includeInPrompt(true).build());

        assertThat(reload(a).getValidTo()).isEqualTo(planned);
    }

    /** .485.46 B4: the undo of a merge takes this fact's share out of the merged one. */
    @Test
    void testUnmute_shouldTakeItsReinforcementOutOfTheMergedFact() {
        UUID user = users.populateUser("atlas53-merged-count@test.local");
        KnowledgeFactEntity a = fact(user, "Januárban húsmentesen étkezik.", ownerToday.today().minusDays(3), null);
        KnowledgeFactEntity b = fact(user, "Januárban nem eszik húst.", ownerToday.today().minusDays(3), null);
        jdbc.update("update knowledge_fact set reinforcement_count = 2 where id = ?", a.getId());
        jdbc.update("update knowledge_fact set reinforcement_count = 3 where id = ?", b.getId());
        LearnedFactEntity merge = candidatePopulator.mergeCandidate(user, "Januárban húsmentes.", "fuel",
                List.of(a.getId(), b.getId()));
        candidates.decide(user, merge.getId(), decision(FactDecisionRequest.DecisionEnum.ACCEPT));
        UUID merged = reload(a).getSupersededBy();
        int folded = jdbc.queryForObject("select reinforcement_count from knowledge_fact where id = ?", Integer.class, merged);

        facts.update(user, a.getId(), UpdateFactRequest.builder().includeInPrompt(true).build());

        assertThat(jdbc.queryForObject("select reinforcement_count from knowledge_fact where id = ?", Integer.class, merged))
                .isEqualTo(folded - 2);
    }

    @Test
    void testAcceptCorrection_shouldMoveTheStartBack_whenItEndsBeforeTheFactBegan() {
        UUID user = users.populateUser("atlas53-clamp@test.local");
        KnowledgeFactEntity target = fact(user, "Minden kedden sakkozik.", ownerToday.today().minusDays(4), null);
        LearnedFactEntity correction = candidatePopulator.candidate(user, "Tavaly keddenként sakkozott.", null);
        correction.setDecision("CORRECT");
        correction.setTargetFactId(target.getId());
        correction.setValidTo(ownerToday.today().minusDays(100));
        learnedFactRepository.saveAndFlush(correction);

        candidates.decide(user, correction.getId(), decision(FactDecisionRequest.DecisionEnum.ACCEPT));

        KnowledgeFactEntity corrected = reload(target);
        assertThat(corrected.getFactText()).isEqualTo("Tavaly keddenként sakkozott.");
        assertThat(corrected.getValidTo()).isEqualTo(ownerToday.today().minusDays(100));
        assertThat(corrected.getValidFrom()).isEqualTo(ownerToday.today().minusDays(100));
    }

    @Test
    void testDecide_shouldMintOneFact_whenTheSameAcceptArrivesTwiceAtOnce() throws Exception {
        UUID user = users.populateUser("atlas53-double-accept@test.local");
        for (int round = 0; round < 5; round++) {
            String text = "Kvarcdupla " + round + ". hangszeren tanul.";
            UUID candidate = candidatePopulator.candidate(user, text, null).getId();

            List<Throwable> failures = together(
                    () -> candidates.decide(user, candidate, decision(FactDecisionRequest.DecisionEnum.ACCEPT)),
                    () -> candidates.decide(user, candidate, decision(FactDecisionRequest.DecisionEnum.ACCEPT)));

            assertThat(factTexts(user)).filteredOn(text::equals).as("round %s", round).hasSize(1);
            assertThat(failures).as("the second tap is told it was decided").hasSize(1);
        }
    }

    /** Two turns say the same sentence at once: both decided it was new, only one may store it. */
    @Test
    void testExtract_shouldProposeOnce_whenTwoOverlappingTurnsSayTheSame() throws Exception {
        UUID user = users.populateUser("atlas53-overlap@test.local");
        for (int round = 0; round < 5; round++) {
            String text = "Kvarcátfedés " + round + ". tanfolyamra jár";
            String turn = text + ". [fake-facts:[{\"fact\":\"" + text + "\",\"category\":\"life\"}]]";

            assertThat(together(
                    () -> extraction.extractFromTurn(user, null, turn, "Rendben."),
                    () -> extraction.extractFromTurn(user, null, turn, "Rendben."))).isEmpty();

            assertThat(jdbc.queryForObject("select count(*) from learned_fact where created_by = ? and candidate_text = ?",
                    Integer.class, user, text)).as("round %s", round).isEqualTo(1);
        }
    }

    /** mezo-r36n9.485.28 c: equal strength and equal age must still give one order. */
    @Test
    void testRankedPromptFacts_shouldOrderFullTiesById() {
        UUID user = users.populateUser("atlas53-ties@test.local");
        Instant at = Instant.parse("2026-05-01T08:00:00Z");
        List<UUID> ids = new ArrayList<>();
        for (int i = 0; i < 8; i++) {
            ids.add(factPopulator.factAt(user, "Kvarcdöntetlen " + i, "life", at).getId());
        }

        assertThat(facts.rankedPromptFacts(user)).extracting(KnowledgeFactEntity::getId)
                .containsExactlyElementsOf(ids.stream().sorted().toList());
    }

    private List<Throwable> together(Callable<?> first, Callable<?> second) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CyclicBarrier start = new CyclicBarrier(2);
        try {
            List<Future<Object>> running = new ArrayList<>();
            for (Callable<?> work : List.of(first, second)) {
                running.add(pool.submit(() -> {
                    start.await(10, TimeUnit.SECONDS);
                    return work.call();
                }));
            }
            List<Throwable> failures = new ArrayList<>();
            for (Future<Object> one : running) {
                try {
                    one.get(30, TimeUnit.SECONDS);
                } catch (java.util.concurrent.ExecutionException e) {
                    failures.add(e.getCause());
                }
            }
            return failures;
        } finally {
            pool.shutdownNow();
        }
    }

    private void replace(UUID user, KnowledgeFactEntity old, KnowledgeFactEntity fresh, LocalDate from) {
        tx.executeWithoutResult(status ->
                supersession.supersede(user, factRepository.findById(old.getId()).orElseThrow(), fresh.getId(), from));
    }

    private KnowledgeFactEntity fact(UUID user, String text, LocalDate from, LocalDate to) {
        KnowledgeFactEntity fact = factPopulator.fact(user, text, "life", 1);
        fact.setValidFrom(from);
        fact.setValidTo(to);
        return factRepository.saveAndFlush(fact);
    }

    private KnowledgeFactEntity reload(KnowledgeFactEntity fact) {
        return factRepository.findById(fact.getId()).orElseThrow();
    }

    private List<String> factTexts(UUID user) {
        return factRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user).stream()
                .map(KnowledgeFactEntity::getFactText).toList();
    }

    private static FactDecisionRequest decision(FactDecisionRequest.DecisionEnum decision) {
        FactDecisionRequest request = new FactDecisionRequest();
        request.setDecision(decision);
        return request;
    }
}
