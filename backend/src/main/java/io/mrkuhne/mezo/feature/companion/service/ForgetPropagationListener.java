package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphPromotionService;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.service.MemorySourceRepairService;
import io.mrkuhne.mezo.feature.companion.profile.service.ProfileAssembler;
import io.mrkuhne.mezo.feature.companion.quarterly.service.Quarters;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Atlas 1.3 (mezo-r36n9.485.3, {@code forget-v2}): a forget reaches every derived copy right after it commits, not at
 * the next night. In order: the forgotten texts' veto vectors (relearn guard); the daily and period summaries of the
 * forgotten days are hidden; every memory item whose source is now gone or forgotten is suppressed with its vectors
 * (this also catches the hidden summaries' items); the summaries are written again from what remains (a stale week or
 * month rung is replaced: see {@link ForgetPropagationQuery#dropStalePeriod}); the graph
 * reconciles; the profile is rebuilt. Each step is fail-open and on its own — the nightly jobs (summary catch-up,
 * source repair, graph maintenance, profile) still heal whatever a step missed.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ForgetPropagationListener {

    /** Items suppressed per forget; the nightly repair takes any remainder. */
    static final int SUPPRESS_BUDGET = 500;

    private final AtlasMemoryProperties atlas;
    private final ForgetPropagationQuery query;
    private final ForgetVetoVectors vetoVectors;
    private final MemorySourceRepairService sourceRepair;
    private final DailySummaryService dailySummaries;
    private final PeriodSummaryService periodSummaries;
    private final MemoryEmbeddingWriter embeddingWriter;
    private final LearningPauseService learningPause;
    private final OwnerToday ownerToday;
    private final ObjectProvider<GraphPromotionService> graph;
    private final ObjectProvider<ProfileAssembler> profile;
    /** Atlas 2.4 (durable-jobs): the forget's job is claimed and run here; the recovery sweep replays a lost one. */
    private final MemoryJobs memoryJobs;
    private final MemoryPlatformProperties platform;
    /** Atlas 3.3: earlier wordings that restate the forgotten text go with it. */
    private final io.mrkuhne.mezo.feature.companion.service.history.FactRevisions factRevisions;
    private final io.mrkuhne.mezo.feature.companion.repository.ContextManifestRepository contextManifests;

    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onForgotten(MemoryForgottenEvent event) {
        if (!atlas.forgetV2()) {
            return;
        }
        UUID user = event.userId();
        try {
            if (memoryJobs.runFresh(MemoryJobs.FORGET_PROPAGATION, event.forgetId(),
                    () -> query.underOwnerLock(user, () -> propagate(user, event.days(), event.vetoTexts(), true)))) {
                return;
            }
        } catch (RuntimeException e) {
            log.warn("Forget propagation job could not start for user {} — the recovery sweep retries it", user, e);
            return;
        }
        try {
            query.underOwnerLock(user, () -> propagate(user, event.days(), event.vetoTexts(), false));
        } catch (RuntimeException e) {
            log.warn("Forget propagation could not run for user {} — the nightly job heals it", user, e);
        }
    }

    /**
     * Atlas 2.4 ({@code durable-jobs}): the recovery sweep's replay of a forget whose after-commit hop was lost. The
     * days and the forget's veto ids come from the job (never the texts); the vetoes among them still without a vector
     * of the serving generation are embedded. Every step is idempotent.
     */
    void replay(UUID user, Set<LocalDate> forgottenDays, List<UUID> vetoIds) {
        if (!atlas.forgetV2()) {
            return;
        }
        query.underOwnerLock(user, () -> propagate(user, forgottenDays,
                query.vetoKeysWithoutVector(user, vetoIds, platform.servingEmbeddingVersion()), true));
    }

    /**
     * @param strict a durable job runs this (fresh or replayed): a failed "veto vectors" step is rethrown AFTER every
     *     other step ran, so the job is recorded {@code failed} and retried with backoff — no nightly job embeds a veto
     *     (Atlas memória review A5). Not strict (no job): swallow and log as before.
     */
    private void propagate(UUID user, Set<LocalDate> forgottenDays, List<String> vetoTexts, boolean strict) {
        RuntimeException vetoFailure = null;
        try {
            vetoVectors.embed(user, vetoTexts);
        } catch (RuntimeException e) {
            log.warn("Forget propagation step 'veto vectors' failed for user {} — {}", user,
                    strict ? "the job is recorded as failed and retried" : "no job to retry it: the exact-text veto still holds, "
                            + "a paraphrase may come back until the forget is repeated", e);
            vetoFailure = e;
        }
        // Atlas 3.3: after the veto vectors exist — an earlier wording of ANY fact that says the forgotten thing in
        // other words is removed (the forgotten fact's own revisions went in the forget's transaction)
        step(user, "fact history", () -> factRevisions.heal(user, true));
        List<LocalDate> days = attempt(user, "stale daily summaries",
                () -> query.staleDailySummaries(user, forgottenDays));
        List<ForgetPropagationQuery.Period> periods = attempt(user, "stale period summaries",
                () -> query.stalePeriodSummaries(user, forgottenDays));
        step(user, "suppress memory items", () -> sourceRepair.suppressOrphans(user, SUPPRESS_BUDGET));
        if (atlas.singleStore()) { // 5.2b: with one store the forgotten source's legacy row is removed here
            step(user, "legacy rows of suppressed sources", () -> query.dropLegacyRowsOfSuppressedSources(user));
        }
        step(user, "context manifests", () -> contextManifests.removeGone(user)); // Atlas 4.1: after the suppression
        for (LocalDate day : days) {
            step(user, "regenerate daily summary " + day, () -> {
                DailySummaryEntity summary = dailySummaries.generate(user, day);
                if (summary != null) {
                    embeddingWriter.writeSummary(summary);
                }
            });
        }
        for (ForgetPropagationQuery.Period period : periods) {
            step(user, "regenerate " + period.granularity() + " " + period.periodStart(), () -> {
                query.dropStalePeriod(user, period);
                PeriodSummaryEntity rung = PeriodSummaryEntity.GRANULARITY_MONTH.equals(period.granularity())
                        ? periodSummaries.generateMonth(user, period.periodStart())
                        : periodSummaries.generateWeek(user, period.periodStart());
                if (rung != null) {
                    embeddingWriter.writePeriodSummary(rung);
                }
            });
        }
        graph.ifAvailable(g -> step(user, "graph reconcile", () -> g.reconcile(user)));
        LocalDate today = ownerToday.today();
        if (!learningPause.isPausedDay(user, today)) {
            profile.ifAvailable(p -> step(user, "profile rebuild", () -> p.rebuild(user, Quarters.startOf(today))));
        }
        if (strict && vetoFailure != null) {
            throw vetoFailure;
        }
    }

    private static void step(UUID user, String name, Runnable work) {
        try {
            work.run();
        } catch (RuntimeException e) {
            log.warn("Forget propagation step '{}' failed for user {} — the nightly job heals it", name, user, e);
        }
    }

    private static <T> List<T> attempt(UUID user, String name, java.util.function.Supplier<List<T>> work) {
        try {
            return work.get();
        } catch (RuntimeException e) {
            log.warn("Forget propagation step '{}' failed for user {} — the nightly job heals it", name, user, e);
            return List.of();
        }
    }
}
