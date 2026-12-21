package io.mrkuhne.mezo.feature.companion.service.synthesis;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.service.MemorySourceRepairService;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.feature.companion.repository.MemorySynthesisStateQuery;
import io.mrkuhne.mezo.feature.companion.repository.PeriodSummaryRepository;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryService;
import io.mrkuhne.mezo.feature.companion.service.PeriodSummaryService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Atlas 3.2 (mezo-r36n9.485.10, {@code background-synthesis}): summaries follow late data. Each night, for the last
 * {@code synthesis-budget.refresh-days} finished days of one user, the digest of the day's data is compared with the
 * one stored on its summary:
 *
 * <ul>
 *   <li>no summary yet and the day has data → written (as the write-once job did, now also for a day older than the
 *       catch-up window);</li>
 *   <li>a summary with no stored digest (written before 3.2) → the digest is stored, nothing is rewritten: the first
 *       night only takes stock;</li>
 *   <li>the digest differs → the summary is hidden and written again from what the day holds now — at most
 *       {@code refresh-per-night} per user and night, oldest first; the rest waits for the following nights;</li>
 *   <li>the day has no data left → its summary is hidden (it narrates things that are gone).</li>
 * </ul>
 *
 * A week or month rung that exists is rebuilt when what it is condensed from changed (ledger step per rung), once all
 * of its days are up to date. A paused day is neither digested nor rewritten. The whole pass holds the owner's forget
 * lock ({@link ForgetPropagationQuery#underOwnerLock}): a forget and a refresh never interleave, and a rewritten
 * summary is built only from what the forget left. Deliberately not transactional: every step commits on its own,
 * and a summary is hidden by SQL before {@link DailySummaryService#generate} looks for it in a fresh transaction.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class SummaryRefreshService {

    /** Canonical items suppressed after a hidden summary; the nightly repair takes any remainder. */
    private static final int SUPPRESS_BUDGET = 500;

    /** What one night did for one user. {@code pending}: changed days left for the following nights. */
    public record Outcome(int written, int refreshed, int stocked, int retired, int pending, int rungs) {
    }

    private final AtlasMemoryProperties atlas;
    private final CompanionProperties properties;
    private final DailySummaryService dailySummaries;
    private final PeriodSummaryService periodSummaries;
    private final DailySummaryRepository dailySummaryRepository;
    private final PeriodSummaryRepository periodSummaryRepository;
    private final ForgetPropagationQuery forgetQuery;
    private final MemorySynthesisStateQuery ledger;
    private final MemorySourceRepairService sourceRepair;
    private final MemoryEmbeddingWriter embeddingWriter;
    private final LearningPauseService learningPause;

    /** One user's nightly pass over the days up to {@code yesterday}. */
    public Outcome run(UUID userId, LocalDate yesterday) {
        Outcome[] outcome = new Outcome[1];
        forgetQuery.underOwnerLock(userId, () -> outcome[0] = refresh(userId, yesterday));
        return outcome[0];
    }

    private Outcome refresh(UUID userId, LocalDate yesterday) {
        int catchUp = properties.summary().catchUpDays();
        LocalDate catchUpFrom = yesterday.minusDays(catchUp - 1L);
        LocalDate from = yesterday.minusDays(Math.max(catchUp, atlas.synthesisBudget().refreshDays()) - 1L);
        int budget = atlas.synthesisBudget().refreshPerNight();
        int written = 0;
        int refreshed = 0;
        int stocked = 0;
        int retired = 0;
        Set<LocalDate> pending = new TreeSet<>();
        Set<LocalDate> changed = new TreeSet<>();
        for (LocalDate date = from; !date.isAfter(yesterday); date = date.plusDays(1)) {
            try {
                if (learningPause.isPausedDay(userId, date)) {
                    continue; // mezo-rrjxe: a paused day is neither digested nor written
                }
                boolean inCatchUp = !date.isBefore(catchUpFrom);
                DailySummaryEntity row = dailySummaryRepository.findByCreatedByAndSummaryDate(userId, date).orElse(null);
                String digest = dailySummaries.inputDigest(userId, date);
                if (row == null) {
                    if (digest == null) {
                        continue;
                    }
                    if (!inCatchUp && budget <= 0) {
                        pending.add(date);
                        continue;
                    }
                    if (write(userId, date)) {
                        written++;
                        changed.add(date);
                        budget -= inCatchUp ? 0 : 1;
                    }
                } else if (digest == null) {
                    hide(userId, date);
                    retired++;
                    changed.add(date);
                } else if (row.getInputDigest() == null) {
                    ledger.stockDailyDigest(userId, row.getId(), digest);
                    stocked++;
                    heal(row, inCatchUp);
                } else if (row.getInputDigest().equals(digest)) {
                    heal(row, inCatchUp);
                } else if (budget > 0) {
                    hide(userId, date);
                    write(userId, date);
                    refreshed++;
                    budget--;
                    changed.add(date);
                } else {
                    pending.add(date);
                }
            } catch (Exception e) {
                log.warn("Summary refresh failed for user {} on {} — the next night retries it", userId, date, e);
            }
        }
        int rungs = refreshRungs(userId, from, yesterday, pending, changed);
        if (written + refreshed + stocked + retired + rungs + pending.size() > 0) {
            log.info("Summary refresh for user {} in {}..{}: {} written, {} rewritten, {} stocked, {} retired,"
                            + " {} rung(s) rebuilt, {} day(s) left for the next night", userId, from, yesterday, written,
                    refreshed, stocked, retired, rungs, pending.size());
        }
        return new Outcome(written, refreshed, stocked, retired, pending.size(), rungs);
    }

    /** The write-once job's self-heal, kept: an existing summary of the catch-up window is re-offered to the embedder. */
    private void heal(DailySummaryEntity row, boolean inCatchUp) {
        if (inCatchUp) {
            embeddingWriter.writeSummary(row);
        }
    }

    private boolean write(UUID userId, LocalDate date) {
        DailySummaryEntity summary = dailySummaries.generate(userId, date);
        if (summary == null) {
            return false;
        }
        embeddingWriter.writeSummary(summary);
        return true;
    }

    /** The forget path's own two steps: the row is hidden, then every item whose source is now gone is suppressed. */
    private void hide(UUID userId, LocalDate date) {
        forgetQuery.staleDailySummaries(userId, List.of(date));
        embeddingWriter.retireDailySummary(userId, date); // the legacy vector goes with the row, not at some later heal
        sourceRepair.suppressOrphans(userId, SUPPRESS_BUDGET);
    }

    /** Existing week rungs covering the window, then the months of those weeks; a rung waits while a day of it is pending. */
    private int refreshRungs(UUID userId, LocalDate from, LocalDate yesterday, Set<LocalDate> pending,
                             Set<LocalDate> changedDays) {
        Set<LocalDate> weeks = new LinkedHashSet<>();
        for (LocalDate date = from; !date.isAfter(yesterday); date = date.plusDays(1)) {
            weeks.add(date.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)));
        }
        int rebuilt = 0;
        Set<LocalDate> changedWeeks = new TreeSet<>();
        Set<LocalDate> months = new LinkedHashSet<>();
        for (LocalDate week : weeks) {
            months.add(week.withDayOfMonth(1));
            LocalDate weekEnd = week.plusDays(6);
            if (pending.stream().anyMatch(day -> !day.isBefore(week) && !day.isAfter(weekEnd))) {
                continue;
            }
            boolean inputChanged = changedDays.stream().anyMatch(day -> !day.isBefore(week) && !day.isAfter(weekEnd));
            if (rung(userId, PeriodSummaryEntity.GRANULARITY_WEEK, week, inputChanged)) {
                rebuilt++;
                changedWeeks.add(week);
            }
        }
        for (LocalDate month : months) {
            LocalDate monthEnd = month.withDayOfMonth(month.lengthOfMonth());
            boolean inputChanged = changedWeeks.stream().anyMatch(week -> !week.isBefore(month) && !week.isAfter(monthEnd));
            if (rung(userId, PeriodSummaryEntity.GRANULARITY_MONTH, month, inputChanged)) {
                rebuilt++;
            }
        }
        return rebuilt;
    }

    /**
     * One existing rung: rebuilt when its input differs from what the ledger recorded. A rung with no ledger row
     * (written before 3.2) only takes stock — unless its input changed in this very run, then it is rebuilt.
     */
    private boolean rung(UUID userId, String granularity, LocalDate start, boolean inputChangedNow) {
        try {
            boolean month = PeriodSummaryEntity.GRANULARITY_MONTH.equals(granularity);
            if (periodSummaryRepository.findByCreatedByAndGranularityAndPeriodStart(userId, granularity, start).isEmpty()) {
                return false; // rungs are created by the consolidation job on its own schedule
            }
            String step = month ? MemorySynthesisStateQuery.STEP_MONTH : MemorySynthesisStateQuery.STEP_WEEK;
            String scope = start.toString();
            String payload = month ? periodSummaries.monthPayload(userId, start) : periodSummaries.weekPayload(userId, start);
            ForgetPropagationQuery.Period period = new ForgetPropagationQuery.Period(granularity, start);
            if (payload == null) {
                forgetQuery.hidePeriod(userId, period);
                forgetQuery.dropStalePeriod(userId, period);
                ledger.forget(userId, step, scope);
                return true;
            }
            String digest = SynthesisDigest.of(payload);
            Optional<String> seen = ledger.lastSeen(userId, step, scope);
            if (seen.isEmpty() && !inputChangedNow) {
                ledger.record(userId, step, scope, digest);
                return false;
            }
            if (seen.isPresent() && seen.get().equals(digest)) {
                return false;
            }
            // generate first, swap in one transaction: a failed or blank model answer leaves the old rung (and its
            // ledger digest, so the next night asks again)
            PeriodSummaryEntity rebuilt = periodSummaries.regenerate(userId, granularity, start);
            if (rebuilt == null) {
                return false;
            }
            embeddingWriter.writePeriodSummary(rebuilt);
            return true;
        } catch (Exception e) {
            log.warn("Rung refresh failed for user {} {} {} — the next night retries it", userId, granularity, start, e);
            return false;
        }
    }
}
