package io.mrkuhne.mezo.feature.companion.profile.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.feedback.config.FeedbackLearningProperties;
import io.mrkuhne.mezo.feature.companion.feedback.entity.FeedbackRollupEntity;
import io.mrkuhne.mezo.feature.companion.feedback.entity.FeedbackRollupStatsEnvelope;
import io.mrkuhne.mezo.feature.companion.feedback.repository.FeedbackRollupRepository;
import io.mrkuhne.mezo.feature.companion.feedback.service.FeedbackLearningService;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphService;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.profile.entity.ProfileMetaEnvelope;
import io.mrkuhne.mezo.feature.companion.quarterly.service.Quarters;
import io.mrkuhne.mezo.feature.journal.entity.DecisionEntryEntity;
import io.mrkuhne.mezo.feature.journal.repository.DecisionEntryRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.FeedbackPopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Limit;
import org.springframework.test.context.ActiveProfiles;

/**
 * W4.3 (mezo-b3pp.17, spec §8.3): the weekly profile synthesis.
 *
 * <p>Package-scoped alongside {@link ProfileAssembler} (not {@code ...profile}, where the sibling
 * {@code ProfileSourceFindersIT} lives) deliberately: the review-fix pass (mezo-b3pp.17 review)
 * needs a DIRECT assertion on {@link ProfileAssembler#renderPayload}, which is package-private on
 * purpose so a test can call it without a public seam existing only for tests.
 */
@ActiveProfiles("companion-fake")
class ProfileAssemblerIT extends AbstractIntegrationTest {

    @Autowired
    private ProfileAssembler assembler;
    @Autowired
    private GraphNodeRepository nodeRepository;
    @Autowired
    private GraphService graphService;
    @Autowired
    private FeedbackRollupRepository rollupRepository;
    @Autowired
    private DecisionEntryRepository decisionRepository;
    @Autowired
    private FeedbackPopulator feedbackPopulator;
    @Autowired
    private JournalPopulator journalPopulator;
    @Autowired
    private GraphPopulator graphPopulator;
    @Autowired
    private UserPopulator userPopulator;
    @Autowired
    private FeedbackLearningService feedbackLearningService;
    @Autowired
    private FakeCompanionLlm fakeCompanionLlm;
    @Autowired
    private FeedbackLearningProperties feedbackLearningProperties;

    private UUID seedOwner() {
        return userPopulator.createUser("profile-assembler@test.local").getId();
    }

    /**
     * The anchor the WEEKLY job passes — the quarter the clock is standing in. Every test below
     * that is not about the anchor itself uses it, so those tests keep pinning exactly the
     * behaviour they pinned before the anchor became an explicit {@link ProfileAssembler#rebuild}
     * argument (mezo-b3pp.20 final review, F1).
     */
    private static LocalDate currentQuarter() {
        return Quarters.startOf(LocalDate.now());
    }

    /**
     * Seeds one up verdict AND one down-with-reason verdict, then runs the REAL {@code
     * FeedbackLearningService} rollup job — the assembler reads {@code feedback_rollup}, never
     * {@code message_feedback} directly, so a test that only writes verdicts and skips this call
     * leaves {@code feedbackSignals()} permanently at zero (review finding: this was previously the
     * case, and the whole VISSZAJELZÉSEK / ELUTASÍTÁS OKAI payload rendering went untested).
     */
    private void seedSignal(UUID owner) {
        feedbackPopulator.createVerdict(owner, "chat_message", UUID.randomUUID(), "up", null);
        feedbackPopulator.createVerdict(owner, "chat_message", UUID.randomUUID(), "down", "too_much");
        journalPopulator.createReviewedDecision(
                owner, LocalDate.of(2026, 6, 1), "Heti 3 edzés", 4, "Bevált.");
        feedbackLearningService.computeRollups(owner);
    }

    @Test
    void writes_the_singleton_profile_node_keyed_by_the_user() {
        UUID owner = seedOwner();
        seedSignal(owner);

        Optional<UUID> nodeId = assembler.rebuild(owner, currentQuarter());

        assertThat(nodeId).isPresent();
        GraphNodeEntity node = nodeRepository.findById(nodeId.orElseThrow()).orElseThrow();
        assertThat(node.getKind()).isEqualTo(GraphNodeEntity.KIND_INSIGHT);
        assertThat(node.getSourceKind()).isEqualTo(ProfileAssembler.SOURCE_PROFILE);
        assertThat(node.getSourceId()).isEqualTo(owner);
        assertThat(node.getTitle()).isEqualTo(ProfileAssembler.PROFILE_TITLE);
        assertThat(node.getStatus()).isEqualTo(GraphNodeEntity.STATUS_ACTIVE);
        assertThat(node.getSummary()).isNotBlank();
        // Review fix (mezo-b3pp.17): the meta envelope written at ProfileAssembler:112-113 was the
        // slice's only behaviour nothing would catch if broken — nothing reads meta.profile back
        // in production or tests. Pin it directly: one up + one down verdict roll up to a single
        // "surface:chat_message" effectiveness row (total = 2); decisions no longer count and no graph
        // nodes are seeded here.
        @SuppressWarnings("unchecked")
        Map<String, Object> meta = (Map<String, Object>) node.getMeta().get(ProfileMetaEnvelope.META_KEY);
        assertThat(meta).isNotNull();
        assertThat(meta.get("feedbackSignals")).isEqualTo(2);
        assertThat(meta.get("reviewedDecisions")).isEqualTo(0);
        assertThat(meta.get("graphNodes")).isEqualTo(0);
        assertThat(meta.get("generatedAt")).isNotNull();
    }

    @Test
    void rerunning_updates_the_same_row_instead_of_adding_a_second_one() {
        UUID owner = seedOwner();
        seedSignal(owner);

        UUID first = assembler.rebuild(owner, currentQuarter()).orElseThrow();
        UUID second = assembler.rebuild(owner, currentQuarter()).orElseThrow();

        assertThat(second).isEqualTo(first);
        assertThat(nodeRepository.findByCreatedByAndStatusAndDeletedFalseOrderByCreatedAtDesc(
                owner, GraphNodeEntity.STATUS_ACTIVE))
                .filteredOn(n -> ProfileAssembler.SOURCE_PROFILE.equals(n.getSourceKind()))
                .hasSize(1);
    }

    @Test
    void an_archived_profile_is_revived_by_the_next_run() {
        UUID owner = seedOwner();
        seedSignal(owner);
        UUID nodeId = assembler.rebuild(owner, currentQuarter()).orElseThrow();
        GraphNodeEntity archived = nodeRepository.findById(nodeId).orElseThrow();
        archived.setStatus(GraphNodeEntity.STATUS_ARCHIVED);
        nodeRepository.saveAndFlush(archived);

        assembler.rebuild(owner, currentQuarter());

        assertThat(nodeRepository.findById(nodeId).orElseThrow().getStatus())
                .isEqualTo(GraphNodeEntity.STATUS_ACTIVE);
    }

    /**
     * Code review finding (mezo-06o0.5, final whole-branch review): before this fix, {@code
     * ProfileAssembler.rebuild} unconditionally set {@code status=ACTIVE} after every UPSERT, a
     * fifth writer of node status never routed through {@link
     * io.mrkuhne.mezo.feature.companion.graph.service.GraphPromotionService#raiseStatus}. A user
     * who hand-archived the "Rólad tanultam" card from the Tudástár UI (which stamps {@code
     * userArchivedAt}, not just {@code status}, via {@link GraphService#archive}) had it silently
     * re-activated by the very next {@code ProfileAssemblerJob} run (Monday 03:45) — the exact P2
     * bug this branch exists to fix, still live on this one node. The FE now promises
     * ("Archiválás után nem kerül a beszélgetésbe... csak te hozhatod vissza.") that this cannot
     * happen; this test proves the backend keeps that promise.
     */
    @Test
    void a_hand_archived_profile_survives_the_next_run() {
        UUID owner = seedOwner();
        seedSignal(owner);
        UUID nodeId = assembler.rebuild(owner, currentQuarter()).orElseThrow();
        graphService.archive(owner, nodeId);
        assertThat(nodeRepository.findById(nodeId).orElseThrow().getStatus())
                .isEqualTo(GraphNodeEntity.STATUS_ARCHIVED);

        assembler.rebuild(owner, currentQuarter());

        GraphNodeEntity node = nodeRepository.findById(nodeId).orElseThrow();
        assertThat(node.getStatus()).isEqualTo(GraphNodeEntity.STATUS_ARCHIVED);
        assertThat(node.isUserArchived()).isTrue();
        // Title/summary/meta still refresh — only the status raise is skipped (the graph keeps
        // shadowing its source, per GraphPromotionService.raiseStatus's javadoc).
        assertThat(node.getSummary()).isNotBlank();
    }

    @Test
    void no_signal_means_no_profile_and_no_llm_call() {
        UUID owner = seedOwner();
        long before = fakeCompanionLlm.completeCallCount();

        assertThat(assembler.rebuild(owner, currentQuarter())).isEmpty();

        assertThat(fakeCompanionLlm.completeCallCount()).isEqualTo(before);
        assertThat(nodeRepository.findByCreatedByAndSourceKindAndSourceIdAndDeletedFalse(
                owner, ProfileAssembler.SOURCE_PROFILE, owner)).isEmpty();
    }

    /**
     * The IT-level cap assertion below only proves the SIZE of what got stored — the fake's
     * profile answer is a fixed ~130-char string, so it would pass even if {@link
     * ProfileAssembler#cap} were deleted entirely (review finding). The cap logic itself
     * (boundary, no-space text) is unit-tested directly in {@link ProfileAssemblerCapTest}; this
     * test only pins that the STORED summary never exceeds the configured budget end to end.
     */
    @Test
    void the_stored_prose_is_capped_at_the_configured_token_budget() {
        UUID owner = seedOwner();
        seedSignal(owner);

        UUID nodeId = assembler.rebuild(owner, currentQuarter()).orElseThrow();

        assertThat(nodeRepository.findById(nodeId).orElseThrow().getSummary().length())
                .isLessThanOrEqualTo(400 * 3);
    }

    /**
     * Review fix (mezo-b3pp.17): the old version of this test only pinned {@link
     * ProfileAssembler#PROFILE_MARKER} against the literal, never touching {@code
     * FakeCompanionLlm}'s private {@code PROFILE_MARKER_MIRROR}. If the mirror drifted, the fake's
     * fallthrough would return a non-blank prompt ECHO instead of the scripted profile prose, and
     * {@code assertThat(node.getSummary()).isNotBlank()} in the test above would still pass on
     * garbage. Asserting a distinctive fragment of the fake's known profile answer makes mirror
     * drift fail loudly instead of silently.
     */
    @Test
    void the_fake_llm_mirror_still_matches_the_marker() {
        assertThat(ProfileAssembler.PROFILE_MARKER).isEqualTo("ROLAD-TANULTAM");

        UUID owner = seedOwner();
        seedSignal(owner);

        UUID nodeId = assembler.rebuild(owner, currentQuarter()).orElseThrow();

        assertThat(nodeRepository.findById(nodeId).orElseThrow().getSummary())
                .contains("rövid, konkrét reggeli üzenet válik be nálad");
    }

    /**
     * Review fix (mezo-b3pp.17): a DIRECT assertion on the package-private {@link
     * ProfileAssembler#renderPayload}, fed the REAL rollup rows a completed {@code
     * computeRollups(...)} run wrote — proving the VISSZAJELZÉSEK and ELUTASÍTÁS OKAI blocks are
     * genuinely wired to {@code feedback_rollup}, not just structurally present with dead inputs.
     */
    @Test
    void renderPayload_carries_real_effectiveness_and_style_lines_from_computed_rollups() {
        UUID owner = seedOwner();
        seedSignal(owner);
        List<FeedbackRollupEntity> rollups = rollupRepository.findByCreatedByAndDeletedFalseOrderByScopeAsc(owner);
        List<DecisionEntryEntity> decisions = decisionRepository
                .findByCreatedByAndReviewedAtIsNotNullAndDeletedFalseOrderByReviewedAtDesc(owner, Limit.of(10));

        String payload = assembler.renderPayload(rollups, List.of());

        assertThat(payload).contains("VISSZAJELZÉSEK (utolsó 30 nap):");
        assertThat(payload).contains("csevegős válasz: 2 értékelés (1 tetszett): ennyiből nem vonható le minta");
        assertThat(payload).contains("ELUTASÍTÁS OKAI:");
        assertThat(payload).contains("csevegős válasz: túl sok (1) — egyetlen eset");
    }

    /** mezo-r36n9.573: neither reviewed decisions, pattern nodes nor the memory block feed the profile. */
    @Test
    void the_payload_states_the_signal_strength_and_carries_only_preferences() {
        UUID owner = seedOwner();
        journalPopulator.createReviewedDecision(owner, LocalDate.of(2026, 6, 1), "Heti 3 edzés", 4, "Bevált.");
        graphPopulator.createNode(owner, GraphNodeEntity.KIND_PATTERN, "Késői evés rontja az alvást");
        graphPopulator.createNode(owner, GraphNodeEntity.KIND_PREFERENCE, "Rövid üzeneteket kér");
        int windowDays = feedbackLearningProperties.windowDays();
        rollupRow(owner, FeedbackRollupEntity.SCOPE_SURFACE_PREFIX + "feed_message", windowDays, 5, 1);
        rollupRow(owner, FeedbackRollupEntity.SCOPE_FEED_PREFIX + "morning", windowDays, 1, 4);

        assembler.rebuild(owner, currentQuarter()).orElseThrow();

        assertThat(fakeCompanionLlm.lastUserMessage())
                .contains("hírfolyam-üzenet: 6 értékelésből 5 tetszett: jól fogadja")
                .contains("ebből reggeli üzenet: 5 értékelésből 1 tetszett: többnyire elutasítja")
                .contains("AMIT A BESZÉLGETÉSRŐL MONDOTT:\n- Rövid üzeneteket kér")
                .doesNotContain("Késői evés").doesNotContain("Heti 3 edzés").doesNotContain("DÖNTÉS")
                .doesNotContain("[Hosszú távú memória]").doesNotContain("surface:");
    }

    /** A rollup row saved directly (bypassing the real job) so a "retired window" can coexist
     *  with the live one for the same scope — {@link FeedbackLearningService} always writes the
     *  CURRENT config's {@code windowDays}, so this is the only way to get two in one test. */
    private FeedbackRollupEntity rollupRow(UUID owner, String scope, int windowDays, int up, int down) {
        FeedbackRollupEntity e = new FeedbackRollupEntity();
        e.setCreatedBy(owner);
        e.setScope(scope);
        e.setWindowDays(windowDays);
        e.setStats(FeedbackRollupStatsEnvelope.effectiveness(up, down));
        e.setComputedAt(Instant.now());
        return rollupRepository.saveAndFlush(e);
    }

    /**
     * mezo-b3pp.35 (item 3, the real latent bug): {@code feedback_rollup}'s unique key is
     * {@code (created_by, scope, window_days)} and NOTHING deletes a retired window's rows — after
     * a {@code feedback-learning.window-days} config change, the OLD window's row for a scope
     * genuinely coexists with the new one. Reading unfiltered (the pre-fix behaviour) would emit
     * TWO contradictory "surface:chat_message" lines here; filtered to the configured window it
     * must emit exactly one, and it must be the LIVE window's numbers, not the retired one's.
     */
    @Test
    void renderPayload_readsOnlyTheConfiguredWindow_whenRetiredWindowRowsExist() {
        UUID owner = seedOwner();
        seedSignal(owner);   // real job run — writes surface:chat_message at the CONFIGURED windowDays
        // a retired window's row for the SAME scope, left behind by a past config change
        rollupRow(owner, FeedbackRollupEntity.SCOPE_SURFACE_PREFIX + "chat_message", 14, 9, 9);

        List<FeedbackRollupEntity> rollups = rollupRepository
                .findByCreatedByAndWindowDaysAndDeletedFalseOrderByScopeAsc(owner, feedbackLearningProperties.windowDays());
        String payload = assembler.renderPayload(rollups, List.of());

        assertThat(payload).containsOnlyOnce("csevegős válasz: 2 értékelés");
        assertThat(payload).doesNotContain("18 értékelés");
    }

    /**
     * mezo-b3pp.35 (item 4, double counting): {@code surface:*} is the complete, non-overlapping
     * partition of every verdict, while {@code feed:*} is a REFINEMENT of a subset of it — a
     * {@code feed_message} verdict lands in both {@code surface:feed_message} AND its
     * {@code feed:<kind>} row. {@code feedbackSignals} must equal the {@code surface:*} total
     * alone, never the sum across every scope (which would double-count this exact case).
     */
    @Test
    void feedbackSignals_countsEachVerdictOnce_whenAFeedMessageIsRolledUpTwice() {
        UUID owner = seedOwner();
        int windowDays = feedbackLearningProperties.windowDays();
        rollupRow(owner, FeedbackRollupEntity.SCOPE_SURFACE_PREFIX + "feed_message", windowDays, 3, 2);
        rollupRow(owner, FeedbackRollupEntity.SCOPE_FEED_PREFIX + "morning", windowDays, 3, 2);

        UUID nodeId = assembler.rebuild(owner, currentQuarter()).orElseThrow();

        @SuppressWarnings("unchecked")
        Map<String, Object> meta = (Map<String, Object>) nodeRepository.findById(nodeId).orElseThrow()
                .getMeta().get(ProfileMetaEnvelope.META_KEY);
        // surface:feed_message alone (3 + 2 = 5) — NOT surface + feed (5 + 5 = 10)
        assertThat(meta.get("feedbackSignals")).isEqualTo(5);
    }
}
