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
    /** forget-complete: days, and rungs, written again by one propagation; the nightly run pays the rest. */
    private static final int REWRITES_PER_RUN = 15;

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
    /** mezo-r36n9.485.24 (forget-complete): earlier turns that restate the forgotten thing. */
    private final RestatingTurns restatingTurns;
    private final ForgetService forgetService;

    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onForgotten(MemoryForgottenEvent event) {
        if (!atlas.forgetV2()) {
            return;
        }
        UUID user = event.userId();
        try {
            if (memoryJobs.runFresh(MemoryJobs.FORGET_PROPAGATION, event.forgetId(),
                    () -> query.underOwnerLock(user, () -> propagate(user, event.days(), event.vetoTexts(),
                            vetoIds(event), event.at(), true)))) {
                return;
            }
        } catch (RuntimeException e) {
            log.warn("Forget propagation job could not start for user {} — the recovery sweep retries it", user, e);
            return;
        }
        try {
            query.underOwnerLock(user, () -> propagate(user, event.days(), event.vetoTexts(), vetoIds(event),
                    event.at(), false));
        } catch (RuntimeException e) {
            log.warn("Forget propagation could not run for user {} — the nightly job heals it", user, e);
        }
    }

    /**
     * Atlas 2.4 ({@code durable-jobs}): the recovery sweep's replay of a forget whose after-commit hop was lost. The
     * days and the forget's veto ids come from the job (never the texts); the vetoes among them still without a vector
     * of the serving generation are embedded. Every step is idempotent.
     */
    void replay(UUID user, Set<LocalDate> forgottenDays, List<UUID> vetoIds, java.time.Instant at) {
        if (!atlas.forgetV2()) {
            return;
        }
        query.underOwnerLock(user, () -> propagate(user, forgottenDays,
                query.vetoKeysWithoutVector(user, vetoIds, platform.servingEmbeddingVersion()), vetoIds, at, true));
    }

    private List<UUID> vetoIds(MemoryForgottenEvent event) {
        return !atlas.forgetCompleteActive() ? List.of() : query.vetoIds(event.userId(), event.vetoTexts().stream()
                .filter(t -> t != null && !t.isBlank())
                .map(io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity::factTextVetoKey).distinct().toList());
    }

    /**
     * mezo-r36n9.485.24 ({@code forget-complete}): the nightly run pays what a forget still owes — summaries it hid whose
     * rewrite never succeeded (the job gave up after its retries). Off: nothing.
     */
    public void payOwedSummaries(UUID user) {
        if (atlas.forgetCompleteActive()) {
            query.underOwnerLock(user, () -> rewriteHidden(user,
                    atlas.synthesisBudget().refreshPerNight(), Set.of()));
        }
    }

    /**
     * @param strict a durable job runs this (fresh or replayed): a failed "veto vectors" step is rethrown AFTER every
     *     other step ran, so the job is recorded {@code failed} and retried with backoff — no nightly job embeds a veto
     *     (Atlas memória review A5). Not strict (no job): swallow and log as before.
     */
    private void propagate(UUID user, Set<LocalDate> forgottenDays, List<String> vetoTexts, List<UUID> vetoIds,
                           java.time.Instant at, boolean strict) {
        boolean complete = atlas.forgetCompleteActive();
        RuntimeException vetoFailure = null;
        try {
            vetoVectors.embed(user, vetoTexts);
        } catch (RuntimeException e) {
            log.warn("Forget propagation step 'veto vectors' failed for user {} — {}", user,
                    strict ? "the job is recorded as failed and retried" : "no job to retry it: the exact-text veto still holds, "
                            + "a paraphrase may come back until the forget is repeated", e);
            vetoFailure = e;
        }
        RestatingTurns.Found restating = RestatingTurns.Found.NONE;
        if (complete) {
            try {
                restating = restatingTurns.find(user, vetoIds, at);
            } catch (RuntimeException e) {
                log.warn("Forget propagation step 'restating turns' failed for user {}", user, e);
                vetoFailure = vetoFailure == null ? e : vetoFailure;
            }
            forgottenDays = new java.util.HashSet<>(forgottenDays);
            forgottenDays.addAll(restating.days());
        }
        Set<LocalDate> staleDays = forgottenDays;
        // Atlas 3.3: after the veto vectors exist — an earlier wording of ANY fact that says the forgotten thing in
        // other words is removed (the forgotten fact's own revisions went in the forget's transaction)
        step(user, "fact history", () -> factRevisions.heal(user, true));
        List<LocalDate> days = attempt(user, "stale daily summaries",
                () -> query.staleDailySummaries(user, staleDays));
        List<ForgetPropagationQuery.Period> periods = attempt(user, "stale period summaries",
                () -> query.stalePeriodSummaries(user, staleDays));
        // after the hiding: a run that dies in between finds these turns again, and the hidden summaries by themselves
        List<UUID> restatingIds = restating.userMessageIds();
        if (!restatingIds.isEmpty()) {
            try {
                forgetService.forgetRestatingTurns(user, restatingIds);
            } catch (RuntimeException e) {
                log.warn("Forget propagation could not hide the restating turns of user {}", user, e);
                vetoFailure = vetoFailure == null ? e : vetoFailure;
            }
        }
        step(user, "suppress memory items", () -> sourceRepair.suppressOrphans(user, SUPPRESS_BUDGET));
        if (atlas.singleStore()) { // 5.2b: with one store the forgotten source's legacy row is removed here
            step(user, "legacy rows of suppressed sources", () -> query.dropLegacyRowsOfSuppressedSources(user));
        }
        step(user, "context manifests", () -> contextManifests.removeGone(user)); // Atlas 4.1: after the suppression
        if (complete) {
            RuntimeException owed = rewriteHidden(user, REWRITES_PER_RUN, staleDays);
            vetoFailure = vetoFailure == null ? owed : vetoFailure;
        }
        for (LocalDate day : complete ? List.<LocalDate>of() : days) {
            step(user, "regenerate daily summary " + day, () -> {
                DailySummaryEntity summary = dailySummaries.generate(user, day);
                if (summary != null) {
                    embeddingWriter.writeSummary(summary);
                }
            });
        }
        for (ForgetPropagationQuery.Period period : complete ? List.<ForgetPropagationQuery.Period>of() : periods) {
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

    /**
     * Writes again every hidden daily summary, week and month of the owner that has no living one, at most {@code budget}
     * of each — whichever run hid them. A rung waits while a day (or week) of it could not be written: condensed without
     * it, it would look finished — until that day is given up ({@link ForgetPropagationQuery#MAX_REWRITE_FAILURES}). A
     * day with nothing left, or a paused one, needs none. Returns the first failure (a blank answer counts) that touches
     * {@code mine}, the days this forget hid, or null: what an earlier forget still owes never fails this one's job.
     */
    private RuntimeException rewriteHidden(UUID user, int budget, Set<LocalDate> mine) {
        RuntimeException failure = null;
        Set<LocalDate> unwritten = new java.util.HashSet<>();
        LocalDate today = ownerToday.today();
        int left = budget;
        for (LocalDate day : query.hiddenDays(user)) {
            try {
                if (learningPause.isPausedDay(user, day) || dailySummaries.inputDigest(user, day) == null) {
                    continue;
                }
                if (left-- <= 0) {
                    unwritten.add(day);
                    continue;
                }
                DailySummaryEntity summary = dailySummaries.generate(user, day);
                if (summary == null) {
                    throw unusable();
                }
                embeddingWriter.writeSummary(summary);
            } catch (RuntimeException e) {
                log.warn("Rewriting the hidden summary of {} failed for user {} — still owed", day, user, e);
                unwritten.add(day);
                query.dayRewriteFailed(user, day, today);
                failure = failure == null && mine.contains(day) ? e : failure;
            }
        }
        left = budget;
        for (ForgetPropagationQuery.Period period : query.hiddenPeriods(user)) {
            boolean month = PeriodSummaryEntity.GRANULARITY_MONTH.equals(period.granularity());
            LocalDate start = period.periodStart();
            // a month is made of the weeks whose Monday falls in it, so an unwritten week's Monday stands for the week
            LocalDate end = month ? start.withDayOfMonth(start.lengthOfMonth()) : start.plusDays(6);
            if (unwritten.stream().anyMatch(day -> !day.isBefore(start) && !day.isAfter(end)) || left-- <= 0) {
                unwritten.add(start);
                continue;
            }
            try {
                String payload = month ? periodSummaries.monthPayload(user, start) : periodSummaries.weekPayload(user, start);
                if (payload == null) {
                    query.dropStalePeriod(user, period); // nothing left to condense
                    continue;
                }
                // the hidden row stays until its successor is saved (PeriodSummaryService#persist replaces it)
                PeriodSummaryEntity rung = month ? periodSummaries.generateMonth(user, start)
                        : periodSummaries.generateWeek(user, start);
                if (rung == null) {
                    throw unusable();
                }
                embeddingWriter.writePeriodSummary(rung);
            } catch (RuntimeException e) {
                log.warn("Rewriting the hidden {} {} failed for user {} — still owed", period.granularity(), start, user, e);
                unwritten.add(start);
                query.periodRewriteFailed(user, period, today);
                failure = failure == null && mine.stream().anyMatch(day -> !day.isBefore(start) && !day.isAfter(end))
                        ? e : failure;
            }
        }
        return failure;
    }

    private static RuntimeException unusable() {
        return new io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException(io.mrkuhne.mezo.techcore.exception
                .SystemMessage.error("COMPANION_MEMORY_JOB_MODEL_FAILED").build());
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
