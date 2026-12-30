package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.embedding.NoteEmbeddingCatchUp;
import io.mrkuhne.mezo.feature.companion.embedding.NoteMentionCatchUp;
import io.mrkuhne.mezo.feature.companion.embedding.TrainingNoteMentionSweep;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;

/**
 * The V2.2 nightly narrative-memory job — the app's first {@code @Scheduled} cron. For every
 * user and every FINISHED day in the catch-up window it (a) generates the missing
 * {@code daily_summary} (idempotent — an existing day is returned, not regenerated) and (b)
 * embeds it; then (c) catch-up-embeds any chat turns still missing their vector (covers
 * listener-off periods, crashes, and pre-V2.2 history); and, since W1.5 (spec §5.5, bd
 * mezo-b3pp.5), (d) runs {@link NoteEmbeddingCatchUp} — the narrative written OUTSIDE the journal
 * ({@code activity_log.text}, {@code check_in.note}) has NO listener, so this one nightly sweep is
 * its only writer (its own toggle, length gate and per-run budget live in the pass); and, since S2
 * (spec §3.2, bd mezo-06o0.1), (e) runs {@link NoteMentionCatchUp} right after it, same per-user
 * try-guard — the same journal-outside notes also carry name mentions, which have no listener
 * either; and (f), since mezo-06o0.13, {@link TrainingNoteMentionSweep} for the two free-text
 * training sources ({@code workout_session.note}/{@code closingNote}, {@code sport_session.notes})
 * that deliberately stay OFF the {@code NarrativeNoteSource} port (see that class's javadoc).
 * Both mention passes are injected via {@link ObjectProvider} because their beans only exist when
 * BOTH {@code PEOPLE_SWITCH} and {@code COMPANION_SWITCH} are on. Per-date failures are isolated: one
 * bad day must never kill the run — the next night retries it via the same catch-up.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.DAILY_SUMMARY_JOB_SWITCH},
        havingValue = "true")
public class DailySummaryJob {

    private final UserFanOut userFanOut;
    private final DailySummaryService dailySummaryService;
    private final MemoryEmbeddingWriter memoryEmbeddingWriter;
    private final CompanionProperties properties;
    private final NoteEmbeddingCatchUp noteEmbeddingCatchUp;
    private final ObjectProvider<NoteMentionCatchUp> noteMentionCatchUp;
    private final ObjectProvider<TrainingNoteMentionSweep> trainingNoteMentionSweep;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    private final io.mrkuhne.mezo.feature.companion.service.synthesis.SummaryRefreshService summaryRefresh;
    private final io.mrkuhne.mezo.feature.companion.service.synthesis.EndedFactSweep endedFactSweep;
    /** Atlas 3.3: the nightly repair of the earlier-wording table (a forget's own cleanup is the first line). */
    private final io.mrkuhne.mezo.feature.companion.service.history.FactRevisions factRevisions;
    private final ObjectProvider<ForgetPropagationListener> forgetPropagation;

    @Scheduled(cron = "${mezo.companion.summary.cron}")
    public void run() {
        LocalDate yesterday = LocalDate.now().minusDays(1);
        userFanOut.forEachActiveUser("Daily summary", user -> runFor(user.getId(), yesterday));
    }

    /** One user's nightly pass (the per-user body the fan-out calls; also the test entry point). */
    public void runFor(UUID userId, LocalDate yesterday) {
        LocalDate from = yesterday.minusDays(properties.summary().catchUpDays() - 1L);
        int generated = 0;
        boolean synthesis = atlas.backgroundSynthesis();
        if (!synthesis) {
            for (LocalDate date = from; !date.isAfter(yesterday); date = date.plusDays(1)) {
                try {
                    DailySummaryEntity summary = dailySummaryService.generate(userId, date);
                    if (summary != null) {
                        memoryEmbeddingWriter.writeSummary(summary);
                        generated++;
                    }
                } catch (Exception e) {
                    log.warn("Daily summary failed for user {} on {}", userId, date, e);
                }
            }
        }
        // The catch-up pass HEALS the listener's toggle, it must not BYPASS it: turns are
        // only embedded (live or catch-up) while embed-chat-turns is on. One turn = one
        // transaction, so a failing/racing unit cannot abort the rest of the batch.
        if (properties.embedding().embedChatTurns()) {
            try {
                for (UUID turnId : memoryEmbeddingWriter.findUnembeddedTurnIds(userId,
                        from.atStartOfDay(ZoneId.systemDefault()).toInstant())) {
                    try {
                        memoryEmbeddingWriter.embedTurnByMessageId(turnId);
                    } catch (Exception e) {
                        log.warn("Turn-embedding catch-up failed for turn {}", turnId, e);
                    }
                }
            } catch (Exception e) {
                log.warn("Turn-embedding catch-up failed for user {}", userId, e);
            }
        }
        // W1.5 (spec §5.5): one nightly narrative sweep, not a new cron — the notes written
        // OUTSIDE the journal join the memory here. Its own toggle + batch budget live in the
        // pass; a failing row is isolated there, so nothing can abort the user's run.
        int notes = 0;
        try {
            notes = noteEmbeddingCatchUp.run(userId, yesterday);
        } catch (Exception e) {
            log.warn("Note-embedding catch-up failed for user {}", userId, e);
        }
        // S2 (spec §3.2): the same journal-outside notes have no mention listener either — one
        // sweep, right after the embedding one, same per-user isolation. ObjectProvider because
        // the bean is conditional on PEOPLE_SWITCH ∧ COMPANION_SWITCH (may not exist).
        noteMentionCatchUp.ifAvailable(catchUp -> {
            try {
                int mentions = catchUp.run(userId, yesterday);
                if (mentions > 0) {
                    log.info("Note mention catch-up wrote {} mentions for user {}", mentions, userId);
                }
            } catch (Exception e) {
                log.warn("Note-mention catch-up failed for user {}", userId, e);
            }
        });
        // mezo-06o0.13: az edzés- és sport-jegyzet ugyanígy listener nélküli szabadszöveg,
        // csak nem fér rá a NarrativeNoteSource portra (ott a beágyazás is elvinné) — saját
        // sweep, ugyanaz a per-user izoláció és ugyanaz az ObjectProvider-kapuzás.
        trainingNoteMentionSweep.ifAvailable(sweep -> {
            try {
                int mentions = sweep.run(userId, yesterday);
                if (mentions > 0) {
                    log.info("Training-note mention sweep wrote {} mentions for user {}", mentions, userId);
                }
            } catch (Exception e) {
                log.warn("Training-note mention sweep failed for user {}", userId, e);
            }
        });
        if (synthesis) {
            // Atlas 3.2: the summaries follow late data (digest-driven, bounded per night) instead of write-once.
            // After the mention sweeps above on purpose: a mention they write for a past day is part of that day's
            // summary input, and a refresh that ran first would rewrite the day a second time the next night.
            try {
                var outcome = summaryRefresh.run(userId, yesterday);
                generated = outcome.written() + outcome.refreshed();
            } catch (Exception e) {
                log.warn("Summary refresh failed for user {}", userId, e);
            }
            // ... and a fact whose validity ended since the last night leaves the derived copies
            try {
                endedFactSweep.run(userId);
            } catch (Exception e) {
                log.warn("Ended-fact sweep failed for user {}", userId, e);
            }
        }
        // mezo-r36n9.485.24 (forget-complete): summaries a forget hid and could not write again, also outside the window
        forgetPropagation.ifAvailable(forget -> {
            try {
                forget.payOwedSummaries(userId);
            } catch (Exception e) {
                log.warn("Owed summaries of a forget failed for user {}", userId, e);
            }
        });
        // Atlas 3.3, whatever the switches say: no earlier wording outlives its forgotten fact or a forgotten text
        // (exact rules only here — the paraphrase check runs with the forget itself)
        try {
            factRevisions.heal(userId, false);
        } catch (Exception e) {
            log.warn("Fact history heal failed for user {}", userId, e);
        }
        log.info("Daily-summary run for user {}: {} day(s) processed, {} note(s) embedded in window {}..{}",
                userId, generated, notes, from, yesterday);
    }
}
