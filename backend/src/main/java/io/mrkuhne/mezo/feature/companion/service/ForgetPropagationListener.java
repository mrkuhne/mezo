package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphPromotionService;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.service.MemorySourceRepairService;
import io.mrkuhne.mezo.feature.companion.profile.service.ProfileAssembler;
import io.mrkuhne.mezo.feature.companion.quarterly.service.Quarters;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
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

    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onForgotten(MemoryForgottenEvent event) {
        if (!atlas.forgetV2()) {
            return;
        }
        UUID user = event.userId();
        try {
            query.underOwnerLock(user, () -> propagate(event));
        } catch (RuntimeException e) {
            log.warn("Forget propagation could not run for user {} — the nightly job heals it", user, e);
        }
    }

    private void propagate(MemoryForgottenEvent event) {
        UUID user = event.userId();
        step(user, "veto vectors", () -> vetoVectors.embed(user, event.vetoTexts()));
        List<LocalDate> days = attempt(user, "stale daily summaries",
                () -> query.staleDailySummaries(user, event.days()));
        List<ForgetPropagationQuery.Period> periods = attempt(user, "stale period summaries",
                () -> query.stalePeriodSummaries(user, event.days()));
        step(user, "suppress memory items", () -> sourceRepair.suppressOrphans(user, SUPPRESS_BUDGET));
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
