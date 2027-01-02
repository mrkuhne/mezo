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
 *   <li>a summary with no stored digest, or one of an older form → the digest is stored, nothing is rewritten: the first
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
        Set<LocalDate> removed = new TreeSet<>();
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
                } else if (digest == null && !DailySummaryService.isCurrentForm(row.getInputDigest())) {
                    heal(row, inCatchUp); // the older form also counted what is no log: no reason to take it away
                } else if (digest == null) {
                    removed.add(date); // before the hide: a half-done one must not leave the week telling the day
                    hide(userId, date);
                    retired++;
                } else if (!DailySummaryService.isCurrentForm(row.getInputDigest())) {
                    ledger.stockDailyDigest(userId, row.getId(), row.getInputDigest(), digest);
                    stocked++;
                    heal(row, inCatchUp);
                } else if (row.getInputDigest().equals(digest)) {
                    heal(row, inCatchUp);
                } else if (budget > 0) {
                    changed.add(date); // before the write: a failed one still leaves the week's input changed
                    hide(userId, date);
                    write(userId, date);
                    refreshed++;
                    budget--;
                } else {
                    pending.add(date);
                }
            } catch (Exception e) {
                log.warn("Summary refresh failed for user {} on {} — the next night retries it", userId, date, e);
            }
        }
        int rungs = refreshRungs(userId, from, yesterday, pending, changed, removed);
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

    /**
     * The legacy vector first, then the row, then every item whose source is now gone. The steps commit apart: a
     * failure after the first leaves the row, so the next night comes back to the day and finishes.
     */
    private void hide(UUID userId, LocalDate date) {
        embeddingWriter.retireDailySummary(userId, date);
        forgetQuery.staleDailySummaries(userId, List.of(date));
        sourceRepair.suppressOrphans(userId, SUPPRESS_BUDGET);
    }

    /**
     * Existing week rungs covering the window, then the months of those weeks, plus every rung still owed a rebuild
     * from an earlier night (also outside the window). A rung waits while a day of it is pending, a month also while
     * a week of it is owed. A rung that tells a day whose data is gone is dropped first, whatever happens after.
     */
    private int refreshRungs(UUID userId, LocalDate from, LocalDate yesterday, Set<LocalDate> pending,
                             Set<LocalDate> changedDays, Set<LocalDate> removedDays) {
        removedDays.forEach(day -> {
            LocalDate week = day.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
            dropAndOwe(userId, PeriodSummaryEntity.GRANULARITY_WEEK, week);
            dropAndOwe(userId, PeriodSummaryEntity.GRANULARITY_MONTH, week.withDayOfMonth(1));
        });
        Set<LocalDate> weeks = new TreeSet<>(owed(userId, MemorySynthesisStateQuery.STEP_WEEK));
        for (LocalDate date = from; !date.isAfter(yesterday); date = date.plusDays(1)) {
            weeks.add(date.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)));
        }
        int rebuilt = 0;
        Set<LocalDate> changedWeeks = new TreeSet<>();
        Set<LocalDate> months = new TreeSet<>(owed(userId, MemorySynthesisStateQuery.STEP_MONTH));
        for (LocalDate week : weeks) {
            months.add(week.withDayOfMonth(1));
            LocalDate weekEnd = week.plusDays(6);
            boolean inputChanged = changedDays.stream().anyMatch(day -> !day.isBefore(week) && !day.isAfter(weekEnd));
            if (pending.stream().anyMatch(day -> !day.isBefore(week) && !day.isAfter(weekEnd))) {
                if (inputChanged) {
                    owe(userId, PeriodSummaryEntity.GRANULARITY_WEEK, week); // tonight's change is not forgotten
                }
                continue;
            }
            if (rung(userId, PeriodSummaryEntity.GRANULARITY_WEEK, week, inputChanged)) {
                rebuilt++;
                changedWeeks.add(week);
            }
        }
        List<LocalDate> owedWeeks = owed(userId, MemorySynthesisStateQuery.STEP_WEEK);
        for (LocalDate month : months) {
            LocalDate monthEnd = month.withDayOfMonth(month.lengthOfMonth());
            boolean inputChanged = changedWeeks.stream().anyMatch(week -> !week.isBefore(month) && !week.isAfter(monthEnd));
            if (owedWeeks.stream().anyMatch(week -> !week.isBefore(month) && !week.isAfter(monthEnd))) {
                if (inputChanged) {
                    owe(userId, PeriodSummaryEntity.GRANULARITY_MONTH, month);
                }
                continue;
            }
            if (rung(userId, PeriodSummaryEntity.GRANULARITY_MONTH, month, inputChanged)) {
                rebuilt++;
            }
        }
        return rebuilt;
    }

    private List<LocalDate> owed(UUID userId, String step) {
        return ledger.owed(userId, step).stream().map(LocalDate::parse).toList();
    }

    private static String step(String granularity) {
        return PeriodSummaryEntity.GRANULARITY_MONTH.equals(granularity)
                ? MemorySynthesisStateQuery.STEP_MONTH : MemorySynthesisStateQuery.STEP_WEEK;
    }

    private boolean exists(UUID userId, String granularity, LocalDate start) {
        return periodSummaryRepository.findByCreatedByAndGranularityAndPeriodStart(userId, granularity, start).isPresent();
    }

    /** Only an existing rung can be owed: new ones are created by the consolidation job on its own schedule. */
    private void owe(UUID userId, String granularity, LocalDate start) {
        if (exists(userId, granularity, start)) {
            ledger.record(userId, step(granularity), start.toString(), MemorySynthesisStateQuery.OWED);
        }
    }

    /** The rung's text tells data that is gone: it goes now, and a new one is owed (tonight, or a later night). */
    private void dropAndOwe(UUID userId, String granularity, LocalDate start) {
        try {
            if (exists(userId, granularity, start)) {
                owe(userId, granularity, start);
                drop(userId, new ForgetPropagationQuery.Period(granularity, start));
            }
        } catch (Exception e) {
            log.warn("Dropping the {} rung {} of user {} failed", granularity, start, userId, e);
        }
    }

    private void drop(UUID userId, ForgetPropagationQuery.Period period) {
        forgetQuery.hidePeriod(userId, period);
        forgetQuery.dropStalePeriod(userId, period);
    }

    /**
     * One rung: rebuilt when its input differs from what the ledger recorded, or when it is owed. A rung with no
     * ledger row (written before 3.2) only takes stock — unless its input changed in this very run. The debt is
     * recorded before the model is asked, in its own commit, and paid by the new rung's digest: a failed or blank
     * answer leaves the old rung (when there is one) and the debt, so the next night asks again.
     */
    private boolean rung(UUID userId, String granularity, LocalDate start, boolean inputChangedNow) {
        try {
            String step = step(granularity);
            String scope = start.toString();
            Optional<String> seen = ledger.lastSeen(userId, step, scope);
            boolean owed = seen.filter(MemorySynthesisStateQuery.OWED::equals).isPresent();
            if (!owed && !exists(userId, granularity, start)) {
                return false; // rungs are created by the consolidation job on its own schedule
            }
            String payload = PeriodSummaryEntity.GRANULARITY_MONTH.equals(granularity)
                    ? periodSummaries.monthPayload(userId, start) : periodSummaries.weekPayload(userId, start);
            if (payload == null) {
                drop(userId, new ForgetPropagationQuery.Period(granularity, start));
                ledger.forget(userId, step, scope);
                return true;
            }
            String digest = SynthesisDigest.of(payload);
            if (seen.isEmpty() && !inputChangedNow) {
                ledger.record(userId, step, scope, digest);
                return false;
            }
            if (seen.isPresent() && seen.get().equals(digest)) {
                return false;
            }
            ledger.record(userId, step, scope, MemorySynthesisStateQuery.OWED);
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
