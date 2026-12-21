package io.mrkuhne.mezo.feature.companion.history;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.FactRevisionQuery;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryJob;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactSupersession;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService;
import io.mrkuhne.mezo.feature.companion.service.history.FactRevisions;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.ClassPathResource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 3.3 (mezo-r36n9.485.11), {@code change-history} ON: an in-place rewrite (an accepted correction or
 * refinement, the editor) leaves exactly one earlier wording; a fact's history is its revisions plus the facts it
 * replaced; an ended fact is history itself; and forgetting — a fact, or a text — takes the earlier wordings with
 * it, on the write side and on the read side. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.techcore.cron.daily-summary-job.enabled=true",
    "mezo.companion.atlas.change-history=true",
    "mezo.companion.atlas.current-rule=true"
})
class FactHistoryIT extends AbstractIntegrationTest {

    @Autowired private FactCandidateService candidates;
    @Autowired private KnowledgeFactService factService;
    @Autowired private FactHistoryService history;
    @Autowired private FactRevisions revisions;
    @Autowired private FactSupersession supersession;
    @Autowired private ForgetService forget;
    @Autowired private DailySummaryJob nightly;
    @Autowired private KnowledgeFactRepository facts;
    @Autowired private LearnedFactRepository learned;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private TransactionTemplate tx;

    // ---- recording

    @Test
    void testAcceptCorrect_shouldLeaveExactlyOneRevision_andAReplayWritesNoSecond() {
        UUID user = users.populateUser("atlas-33-correct@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Kedden jár agyagozni.", "life", 1);
        LearnedFactEntity proposal = targeted(user, fact, "CORRECT", "Szerdán jár agyagozni.");

        accept(user, proposal);

        assertThat(revisionRows(fact.getId())).singleElement().satisfies(row -> {
            assertThat(row.get("text_before")).isEqualTo("Kedden jár agyagozni.");
            assertThat(row.get("change_kind")).isEqualTo("corrected");
            assertThat(row.get("source_candidate_id")).isEqualTo(proposal.getId());
            assertThat(row.get("created_by")).isEqualTo(user);
        });
        // a replay of the same proposal on the same fact (a retried accept): nothing twice
        KnowledgeFactEntity again = facts.findById(fact.getId()).orElseThrow();
        again.setFactText("Kedden jár agyagozni.");
        boolean written = tx.execute(s -> revisions.record(user, again, "Szerdán jár agyagozni.",
                FactRevisionQuery.KIND_CORRECTED, proposal.getId()));
        assertThat(written).isFalse();
        assertThat(revisionRows(fact.getId())).hasSize(1);
    }

    @Test
    void testAcceptRefine_shouldLeaveOneRefinedRevision_withTheStartAsItStood() {
        UUID user = users.populateUser("atlas-33-refine@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Szeret túrázni.", "life", 2);
        fact.setValidFrom(LocalDate.of(2026, 3, 1));
        facts.saveAndFlush(fact);
        LearnedFactEntity proposal = targeted(user, fact, "REFINE", "Szeret túrázni, főleg a Mátrában.");

        accept(user, proposal);

        assertThat(revisionRows(fact.getId())).singleElement().satisfies(row -> {
            assertThat(row.get("change_kind")).isEqualTo("refined");
            assertThat(row.get("text_before")).isEqualTo("Szeret túrázni.");
            assertThat(row.get("valid_from_before").toString()).isEqualTo("2026-03-01");
        });
        assertThat(facts.findById(fact.getId()).orElseThrow().getFactText())
                .isEqualTo("Szeret túrázni, főleg a Mátrában.");
    }

    @Test
    void testEditor_shouldLeaveOneRevisionPerRealRewrite_andNoneForAnUnchangedText() {
        UUID user = users.populateUser("atlas-33-edit@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Hétfőn otthonról dolgozik.", "life", 1);

        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Hétfőn és pénteken otthonról dolgozik.").build());
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("  hétfőn és  pénteken otthonról dolgozik. ").build());
        factService.update(user, fact.getId(), UpdateFactRequest.builder().includeInPrompt(false).build());
        factService.update(user, fact.getId(), UpdateFactRequest.builder()
                .category(UpdateFactRequest.CategoryEnum.TRAIN).build());

        assertThat(revisionRows(fact.getId())).singleElement().satisfies(row -> {
            assertThat(row.get("text_before")).isEqualTo("Hétfőn otthonról dolgozik.");
            assertThat(row.get("change_kind")).isEqualTo("edited");
            assertThat(row.get("source_candidate_id")).isNull();
        });
    }

    @Test
    void testHistory_shouldListTwoRewritesOfOneDayNewestFirst() {
        UUID user = users.populateUser("atlas-33-sameday@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Első változat.", "life", 1);

        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Második változat.").build());
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Harmadik változat.").build());

        assertThat(history.historyOf(user, facts.findById(fact.getId()).orElseThrow()).earlier())
                .extracting(FactHistoryService.Version::text)
                .containsExactly("Második változat.", "Első változat.");
    }

    // ---- the backfill changeset

    @Test
    void testBackfill_shouldCopyOnlyAcceptedProposals_andBeIdempotent() throws Exception {
        UUID user = users.populateUser("atlas-33-backfill@test.local");
        KnowledgeFactEntity live = knowledgeFacts.fact(user, "Reggel fut.", "train", 1);
        KnowledgeFactEntity gone = knowledgeFacts.fact(user, "Este úszik.", "train", 1);
        LearnedFactEntity accepted = decided(user, live, "CORRECT", "accept", "Délben fut.");
        LearnedFactEntity auto = decided(user, live, "REFINE", "auto", "Reggel öt kilométert futott.");
        decided(user, live, "CORRECT", "reject", "Soha nem fut.");
        decided(user, live, "CORRECT", null, "Még el nem döntött javítás.");
        decided(user, gone, "CORRECT", "accept", "Este evezett.");
        LearnedFactEntity deleted = decided(user, live, "REFINE", "accept", "Törölt javaslat szövege.");
        jdbc.update("update learned_fact set is_deleted = true where id = ?", deleted.getId());
        jdbc.update("update knowledge_fact set is_deleted = true where id = ?", gone.getId());
        String backfill = new ClassPathResource(
                "db/changelog/1.1.0/script/202612211510_mezo-r36n9.485.11_fact_revision_backfill.sql")
                .getContentAsString(StandardCharsets.UTF_8);

        jdbc.execute(backfill);
        jdbc.execute(backfill);

        List<Map<String, Object>> rows = jdbc.queryForList(
                "select * from knowledge_fact_revision where created_by = ? order by text_before", user);
        assertThat(rows).extracting(r -> r.get("text_before"), r -> r.get("change_kind"), r -> r.get("source_candidate_id"))
                .containsExactly(
                        org.assertj.core.groups.Tuple.tuple("Délben fut.", "corrected", accepted.getId()),
                        org.assertj.core.groups.Tuple.tuple("Reggel öt kilométert futott.", "refined", auto.getId()));
        assertThat(rows).allSatisfy(r -> assertThat(r.get("fact_id")).isEqualTo(live.getId()));
    }

    // ---- reading

    @Test
    void testHistory_shouldListRevisionsAndReplacedFactsNewestFirst_eachWithHowItChanged() {
        UUID user = users.populateUser("atlas-33-chain@test.local");
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity first = knowledgeFacts.fact(user, "A cél a tízkilométeres futás.", "train", 1);
        first.setValidFrom(today.minusDays(200));
        facts.saveAndFlush(first);
        KnowledgeFactEntity second = knowledgeFacts.fact(user, "A cél a félmaraton.", "train", 1);
        second.setValidFrom(today.minusDays(90));
        facts.saveAndFlush(second);
        KnowledgeFactEntity third = knowledgeFacts.fact(user, "A cél a maraton tavaszal.", "train", 1);
        third.setValidFrom(today.minusDays(20));
        facts.saveAndFlush(third);
        tx.executeWithoutResult(s -> {
            supersession.supersede(user, facts.findById(first.getId()).orElseThrow(), second.getId(), today.minusDays(90));
            supersession.supersede(user, facts.findById(second.getId()).orElseThrow(), third.getId(), today.minusDays(20));
        });
        factService.update(user, third.getId(), UpdateFactRequest.builder().factText("A cél a maraton tavasszal.").build());

        FactHistoryService.History past = history.historyOf(user, facts.findById(third.getId()).orElseThrow());

        assertThat(past.ended()).isFalse();
        assertThat(past.endedHow()).isNull();
        assertThat(past.earlier()).extracting(FactHistoryService.Version::text, FactHistoryService.Version::how)
                .containsExactly(
                        org.assertj.core.groups.Tuple.tuple("A cél a maraton tavaszal.", "edited"),
                        org.assertj.core.groups.Tuple.tuple("A cél a félmaraton.", "replaced"),
                        org.assertj.core.groups.Tuple.tuple("A cél a tízkilométeres futás.", "replaced"));
        FactHistoryService.Version half = past.earlier().get(1);
        assertThat(half.from()).isEqualTo(today.minusDays(90));
        assertThat(half.until()).isEqualTo(today.minusDays(21));
        assertThat(half.factId()).isEqualTo(second.getId());
        // a replaced fact is a version of its successor, and has its own past
        assertThat(history.historyOf(user, facts.findById(second.getId()).orElseThrow()).earlier())
                .extracting(FactHistoryService.Version::text).containsExactly("A cél a tízkilométeres futás.");
        assertThat(history.pasts(user)).extracting(p -> p.fact().getId()).containsExactly(third.getId());
    }

    @Test
    void testHistory_shouldTellClosedFromExpired_andNeverCallAReplacedFactEnded() {
        UUID user = users.populateUser("atlas-33-ended@test.local");
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity closed = knowledgeFacts.fact(user, "Csütörtökön zongoraórára jár.", "life", 1);
        LearnedFactEntity archive = targeted(user, closed, "ARCHIVE", "Már nem jár zongoraórára.");
        jdbc.update("update learned_fact set created_at = now() - interval '5 days' where id = ?", archive.getId());
        accept(user, archive);
        KnowledgeFactEntity expired = knowledgeFacts.fact(user, "Két hétig a nagymamánál lakik.", "life", 1);
        expired.setValidFrom(today.minusDays(30));
        expired.setValidTo(today.minusDays(16));
        facts.saveAndFlush(expired);
        KnowledgeFactEntity open = knowledgeFacts.fact(user, "Szombaton piacra megy.", "life", 1);
        KnowledgeFactEntity endsToday = knowledgeFacts.fact(user, "Ma van az utolsó napja a tanfolyamon.", "life", 1);
        endsToday.setValidTo(today);
        facts.saveAndFlush(endsToday);

        Map<UUID, FactHistoryService.History> all = history.historiesOf(user,
                facts.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user));

        assertThat(all.get(closed.getId())).satisfies(h -> {
            assertThat(h.ended()).isTrue();
            assertThat(h.endedHow()).isEqualTo("closed");
        });
        assertThat(all.get(expired.getId())).satisfies(h -> {
            assertThat(h.ended()).isTrue();
            assertThat(h.endedHow()).isEqualTo("expired");
        });
        assertThat(all.get(open.getId()).ended()).isFalse();
        assertThat(all.get(endsToday.getId()).ended()).isFalse(); // the last valid day is still current
    }

    @Test
    void testFactApi_shouldCarryTheHistoryFields() {
        UUID user = users.populateUser("atlas-33-api@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Vasárnap süt kenyeret.", "fuel", 1);
        fact.setValidFrom(LocalDate.of(2026, 5, 4));
        facts.saveAndFlush(fact);

        KnowledgeFactResponse edited = factService.update(user, fact.getId(),
                UpdateFactRequest.builder().factText("Vasárnap kovászos kenyeret süt.").build());

        assertThat(edited.getHistory()).singleElement().satisfies(entry -> {
            assertThat(entry.getText()).isEqualTo("Vasárnap süt kenyeret.");
            assertThat(entry.getHow().getValue()).isEqualTo("edited");
            assertThat(entry.getFrom()).isEqualTo(LocalDate.of(2026, 5, 4));
            assertThat(entry.getUntil()).isEqualTo(ownerToday.today());
        });
        KnowledgeFactResponse listed = factService.list(user).getFirst();
        assertThat(listed.getValidFrom()).isEqualTo(LocalDate.of(2026, 5, 4));
        assertThat(listed.getValidTo()).isNull();
        assertThat(listed.getEnded()).isFalse();
        assertThat(listed.getEndedHow()).isNull();
        assertThat(listed.getHistory()).hasSize(1);
    }

    // ---- forgetting

    @Test
    void testForgetFact_shouldHardDeleteItsRevisions() {
        UUID user = users.populateUser("atlas-33-forget@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "A régi munkahelye a nyomda volt.", "life", 1);
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Most a könyvtárban dolgozik.").build());
        KnowledgeFactEntity other = knowledgeFacts.fact(user, "Biciklivel jár.", "life", 1);
        factService.update(user, other.getId(), UpdateFactRequest.builder().factText("Rollerrel jár.").build());

        forget.forgetFact(user, fact.getId());

        assertThat(revisionRows(fact.getId())).isEmpty();
        assertThat(revisionRows(other.getId())).hasSize(1);
        assertThat(history.pasts(user)).extracting(p -> p.fact().getId()).containsExactly(other.getId());
    }

    @Test
    void testForgetSuccessor_shouldReleaseThePredecessorFromHistory_andForgetPredecessorShouldDropIt() {
        UUID user = users.populateUser("atlas-33-forget-chain@test.local");
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity old = knowledgeFacts.fact(user, "Albérletben lakik a belvárosban.", "life", 1);
        KnowledgeFactEntity now = knowledgeFacts.fact(user, "Saját lakásban lakik a kertvárosban.", "life", 1);
        tx.executeWithoutResult(s -> supersession.supersede(user, facts.findById(old.getId()).orElseThrow(), now.getId(), today.minusDays(3)));
        assertThat(history.historyOf(user, facts.findById(now.getId()).orElseThrow()).earlier()).hasSize(1);

        forget.forgetFact(user, old.getId()); // the earlier version itself is forgotten

        assertThat(history.historyOf(user, facts.findById(now.getId()).orElseThrow()).earlier()).isEmpty();
        assertThat(history.pasts(user)).isEmpty();
    }

    @Test
    void testForgottenText_shouldNotSurviveAsAnEarlierWording() {
        UUID user = users.populateUser("atlas-33-veto@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Péntekenként pókerezik.", "life", 1);
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Péntekenként társasozik.").build());
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Péntekenként társasozik a barátaival.").build());
        assertThat(revisionRows(fact.getId())).hasSize(2);

        tx.executeWithoutResult(s -> forget.vetoFactText(user, "péntekenként   Pókerezik."));

        assertThat(revisionRows(fact.getId())).extracting(r -> r.get("text_before"))
                .containsExactly("Péntekenként társasozik.");
        // a forgotten wording is never recorded again as an earlier one
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Péntekenként pókerezik.").build());
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Péntekenként sakkozik.").build());
        assertThat(revisionRows(fact.getId())).extracting(r -> r.get("text_before"))
                .doesNotContain("Péntekenként pókerezik.");
        assertThat(history.historyOf(user, facts.findById(fact.getId()).orElseThrow()).earlier())
                .extracting(FactHistoryService.Version::text).doesNotContain("Péntekenként pókerezik.");
    }

    @Test
    void testReadSide_shouldLeaveOutAVetoedPredecessor_evenBeforeAnyCleanup() {
        UUID user = users.populateUser("atlas-33-readveto@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, "Régen dohányzott.", "life", 1);
        KnowledgeFactEntity now = knowledgeFacts.fact(user, "Nem dohányzik.", "life", 1);
        tx.executeWithoutResult(s -> supersession.supersede(user, facts.findById(old.getId()).orElseThrow(), now.getId(), ownerToday.today()));
        // the veto row alone (as a chat forget of the text writes it), the replaced row still there
        jdbc.update("insert into memory_forget_veto (id, created_by, domain, veto_key) values (gen_random_uuid(), ?, 'fact_text', ?)",
                user, "régen dohányzott.");

        assertThat(history.historyOf(user, facts.findById(now.getId()).orElseThrow()).earlier()).isEmpty();
    }

    @Test
    void testNightlyHeal_shouldRemoveTheRevisionsOfADeletedFact() {
        UUID user = users.populateUser("atlas-33-heal@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Kutyát sétáltat reggel.", "life", 1);
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText("Kutyát sétáltat este.").build());
        jdbc.update("update knowledge_fact set is_deleted = true where id = ?", fact.getId()); // a delete that skipped the forget path

        nightly.runFor(user, LocalDate.now().minusDays(1));

        assertThat(revisionRows(fact.getId())).isEmpty();
    }

    @Test
    void testHistory_shouldNeverCrossOwners() {
        UUID mine = users.populateUser("atlas-33-mine@test.local");
        UUID theirs = users.populateUser("atlas-33-theirs@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(theirs, "Kertészkedik.", "life", 1);
        factService.update(theirs, fact.getId(), UpdateFactRequest.builder().factText("Kertészkedik hétvégén.").build());

        assertThat(history.historiesOf(mine, List.of(facts.findById(fact.getId()).orElseThrow()))).isEmpty();
        assertThat(history.pasts(mine)).isEmpty();
        assertThat(revisions.heal(mine, false)).isZero();
        assertThat(revisionRows(fact.getId())).hasSize(1);
    }

    // ---- helpers

    private List<Map<String, Object>> revisionRows(UUID factId) {
        return jdbc.queryForList("select * from knowledge_fact_revision where fact_id = ? order by changed_at", factId);
    }

    /** An open proposal of the decision engine on {@code target}. */
    private LearnedFactEntity targeted(UUID user, KnowledgeFactEntity target, String decision, String text) {
        LearnedFactEntity candidate = new LearnedFactEntity();
        candidate.setCreatedBy(user);
        candidate.setCandidateText(text);
        candidate.setCategory(target.getCategory());
        candidate.setDecision(decision);
        candidate.setTargetFactId(target.getId());
        return learned.saveAndFlush(candidate);
    }

    /** A proposal as 2.2 left it after a decision: {@code previous_text} holds what the fact said before. */
    private LearnedFactEntity decided(UUID user, KnowledgeFactEntity target, String decision, String userDecision,
            String previousText) {
        LearnedFactEntity candidate = targeted(user, target, decision, "javaslat: " + previousText);
        candidate.setUserDecision(userDecision);
        candidate.setPreviousText(previousText);
        return learned.saveAndFlush(candidate);
    }

    private void accept(UUID user, LearnedFactEntity candidate) {
        candidates.decide(user, candidate.getId(), FactDecisionRequest.builder()
                .decision(FactDecisionRequest.DecisionEnum.ACCEPT).build());
    }
}
