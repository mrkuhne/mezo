package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.embedding.NoteEmbeddingCatchUp;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryService;
import io.mrkuhne.mezo.feature.companion.service.PeriodSummaryService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.CreatedAtBackdater;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe, T11): the nightly catch-ups never learn from paused material. The embedding writer
 * is the single choke point (live listener, self-heal and note sweep all go through it); a paused local day gets no
 * daily summary, and a week whose only days are paused yields no weekly rung. Every negative has a control.
 */
@ActiveProfiles("companion-fake")
class LearningPauseNightlyIT extends AbstractIntegrationTest {

    @Autowired private MemoryEmbeddingWriter writer;
    @Autowired private MemoryEmbeddingRepository embeddings;
    @Autowired private NoteEmbeddingCatchUp noteCatchUp;
    @Autowired private DailySummaryService dailySummaryService;
    @Autowired private DailySummaryRepository dailySummaries;
    @Autowired private PeriodSummaryService periodSummaryService;
    @Autowired private UserPopulator users;
    @Autowired private JournalPopulator journal;
    @Autowired private io.mrkuhne.mezo.feature.journal.repository.JournalEntryRepository journalRepo;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private DailySummaryPopulator summaries;
    @Autowired private PausePopulator pauses;
    @Autowired private CreatedAtBackdater backdater;

    private static Instant at(LocalDate day, int hour) {
        return day.atTime(hour, 0).atZone(LearningPauseService.ZONE).toInstant();
    }

    @Test
    void theWriterGuard_refusesPausedJournalAndNoteVectors_andTheTurnSelfHealNeverOffersPausedTurns() {
        UUID owner = users.createUser().getId();
        Instant now = Instant.now();
        pauses.closed(owner, now.minus(10, ChronoUnit.HOURS), now.minus(5, ChronoUnit.HOURS));
        LocalDate day = LocalDate.now().minusDays(1);

        var inside = journal.createEntry(owner, day, "Titkos kajaktúra naplóbejegyzés a tóparton.", "quickinput");
        var control = journal.createEntry(owner, day, "Hegymászás a Tátrában, remek nap volt.", "quickinput");
        backdater.backdate("journal_entry", inside.getId(), now.minus(7, ChronoUnit.HOURS));
        writer.writeJournal(journalRepo.findById(inside.getId()).orElseThrow());
        writer.writeJournal(journalRepo.findById(control.getId()).orElseThrow());
        assertThat(embeddings.findByKindAndRefId(MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY, inside.getId())).isEmpty();
        assertThat(embeddings.findByKindAndRefId(MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY, control.getId())).isPresent();

        var pausedNote = checkIns.createCheckIn(owner, day, "08:00", 3, 3, "Titkos kajaktúra a check-inben.");
        // mezo-r36n9.459: two days back — the 10-hour pause reaches into yesterday before 05:00, and the sweep
        // skips every day a pause touched, so a control on yesterday was skipped in the small hours
        var controlNote = checkIns.createCheckIn(owner, day.minusDays(1), "20:00", 3, 3,
                "Hegymászás a check-inben, jó volt.");
        backdater.backdate("check_in", pausedNote.getId(), now.minus(7, ChronoUnit.HOURS));
        noteCatchUp.run(owner, LocalDate.now());
        assertThat(embeddings.findByKindAndRefId(MemoryEmbeddingEntity.KIND_CHECKIN_NOTE, controlNote.getId())).isPresent();
        assertThat(embeddings.findByKindAndRefId(MemoryEmbeddingEntity.KIND_CHECKIN_NOTE, pausedNote.getId())).isEmpty();

        AiConversationEntity c = conversations.conversation(owner);
        AiMessageEntity pausedTurn = messages.message(c, AiMessageEntity.ROLE_ASSISTANT, "Titkos válasz.");
        AiMessageEntity controlTurn = messages.message(c, AiMessageEntity.ROLE_ASSISTANT, "Rendes válasz.");
        backdater.backdate("ai_message", pausedTurn.getId(), now.minus(7, ChronoUnit.HOURS));
        assertThat(writer.findUnembeddedTurnIds(owner, now.minus(1, ChronoUnit.DAYS)))
                .contains(controlTurn.getId()).doesNotContain(pausedTurn.getId());
        writer.embedTurnByMessageId(pausedTurn.getId());
        assertThat(embeddings.existsByKindAndRefId(MemoryEmbeddingEntity.KIND_CHAT_TURN, pausedTurn.getId())).isFalse();
    }

    @Test
    void aPausedDayGetsNoDailySummary_andNoSummaryVector_whileAControlDayDoes() {
        UUID owner = users.createUser().getId();
        LocalDate pausedDay = LocalDate.now().minusDays(3);
        LocalDate controlDay = LocalDate.now().minusDays(2);
        pauses.closed(owner, at(pausedDay, 9), at(pausedDay, 10));
        checkIns.createCheckIn(owner, pausedDay, "08:00", 3, 3, "Titkos nap, jegyzet.");
        checkIns.createCheckIn(owner, controlDay, "08:00", 3, 3, "Rendes nap, jegyzet.");

        // the nightly job's per-day body: generate (gated in the service), then embed what came back
        for (LocalDate d = pausedDay; !d.isAfter(controlDay); d = d.plusDays(1)) {
            var summary = dailySummaryService.generate(owner, d);
            if (summary != null) {
                writer.writeSummary(summary);
            }
        }

        assertThat(dailySummaries.findByCreatedByAndSummaryDate(owner, pausedDay)).isEmpty();
        var control = dailySummaries.findByCreatedByAndSummaryDate(owner, controlDay);
        assertThat(control).isPresent();
        assertThat(embeddings.findByKindAndRefId(MemoryEmbeddingEntity.KIND_DAILY_SUMMARY, control.get().getId())).isPresent();
        assertThat(dailySummaryService.generate(owner, pausedDay)).isNull();
    }

    @Test
    void aWeekWhoseOnlyDaysArePaused_yieldsNoWeeklyRung_whileAControlWeekDoes() {
        UUID owner = users.createUser().getId();
        LocalDate pausedWeek = LocalDate.now().minusWeeks(4).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        LocalDate controlWeek = pausedWeek.plusWeeks(1);
        LocalDate pausedDay = pausedWeek.plusDays(2);
        pauses.closed(owner, at(pausedDay, 9), at(pausedDay, 10));
        summaries.summary(owner, pausedDay, "Titkos nap összefoglalója.");
        summaries.summary(owner, controlWeek.plusDays(2), "Rendes nap összefoglalója.");

        assertThat(periodSummaryService.generateWeek(owner, pausedWeek)).isNull();
        assertThat(periodSummaryService.generateWeek(owner, controlWeek)).isNotNull();
    }
}
