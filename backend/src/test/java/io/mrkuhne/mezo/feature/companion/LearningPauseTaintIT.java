package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.embedding.NoteEmbeddingCatchUp;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.LexicalMemoryQuery;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemorySourceRepairQuery;
import io.mrkuhne.mezo.feature.companion.repository.PersonalRecordQuery;
import io.mrkuhne.mezo.feature.companion.repository.PersonalRecordSource;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.journal.repository.JournalEntryRepository;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CreatedAtBackdater;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe, final review): an EDIT made during a pause to a row created before it is paused
 * material for ever - created_at alone cannot tell, so a database trigger marks the row in
 * {@code learning_pause_taint} and every batch / recall reader honours the mark, also after the pause ends.
 */
@ActiveProfiles("companion-fake")
class LearningPauseTaintIT extends AbstractIntegrationTest {

    @Autowired private NoteEmbeddingCatchUp catchUp;
    @Autowired private LexicalMemoryQuery lexical;
    @Autowired private MemoryItemRepository items;
    @Autowired private MemorySourceRepairQuery repairQuery;
    @Autowired private PersonalRecordQuery records;
    @Autowired private LearningPauseService learningPause;
    @Autowired private MemoryEmbeddingWriter writer;
    @Autowired private JournalEntryRepository journalRepository;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private ContextSnapshotAssembler snapshot;
    @Autowired private io.mrkuhne.mezo.feature.character.service.CharacterSignalReads signalReads;
    @Autowired private UserPopulator users;
    @Autowired private JournalPopulator journal;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private PausePopulator pauses;
    @Autowired private CreatedAtBackdater backdater;

    private int taints(String kind, UUID id) {
        return jdbc.queryForObject("select count(*) from learning_pause_taint where source_kind = ? and source_id = ?",
                Integer.class, kind, id);
    }

    @Test
    void anOldJournalEntryEditedDuringAPause_isNeverEmbeddedProjectedOrRecalled_evenAfterThePauseEnds() {
        UUID owner = users.createUser().getId();
        LocalDate today = LocalDate.now();
        Instant now = Instant.now();
        var old = journal.createEntry(owner, today.minusDays(1), "Reggeli futás a folyóparton, jó volt.", "quickinput");
        var control = journal.createEntry(owner, today.minusDays(1), "Hegymászás a Tátrában, remek nap.", "quickinput");
        backdater.backdate("journal_entry", old.getId(), now.minus(5, ChronoUnit.HOURS));
        backdater.backdate("journal_entry", control.getId(), now.minus(5, ChronoUnit.HOURS));

        LearningPauseEntity pause = pauses.open(owner, now.minus(1, ChronoUnit.HOURS));
        var edited = journalRepository.findById(old.getId()).orElseThrow();
        edited.setText("Titkos kajaktúra a Balatonon, ezt írtam szünet közben.");
        journalRepository.saveAndFlush(edited);
        assertThat(taints("journal_entry", old.getId())).isEqualTo(1);
        assertThat(taints("journal_entry", control.getId())).isZero();

        pauses.closeNow(pause); // the pause ends - the mark must not
        assertThat(learningPause.isPausedNote(owner, "journal_entry", old.getId(), edited.getCreatedAt(), null)).isTrue();

        catchUp.run(owner, today);

        assertThat(items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(owner, "journal_entry", old.getId()))
                .isEmpty();
        assertThat(items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(owner, "journal_entry", control.getId()))
                .isNotEmpty();
        assertThat(repairQuery.changed(owner, today, "v-test", 50)).extracting(MemorySourceRepairQuery.Source::id)
                .doesNotContain(old.getId());
        assertThat(lexical.search(owner, "kajaktúra", today, null, 30, null)).isEmpty();
        assertThat(records.read(owner, PersonalRecordSource.named("journal_entry"), null, null, null, null,
                "kajaktúra", 0, 50)).isEmpty();
        assertThat(records.read(owner, PersonalRecordSource.named("journal_entry"), null, null, null, null,
                "hegymászás", 0, 50)).hasSize(1);
    }

    @Test
    void aProjectionThatAlreadyExists_isHiddenFromRecallOnceTheRowIsTainted() {
        UUID owner = users.createUser().getId();
        LocalDate today = LocalDate.now();
        Instant now = Instant.now();
        var entry = journal.createEntry(owner, today.minusDays(1), "Titkos kajaktúra a Balatonon, korábbi jegyzet.", "quickinput");
        backdater.backdate("journal_entry", entry.getId(), now.minus(5, ChronoUnit.HOURS));
        catchUp.run(owner, today);
        assertThat(lexical.search(owner, "kajaktúra", today, null, 30, null)).isNotEmpty();

        jdbc.update("insert into learning_pause_taint (source_kind, source_id, created_by) values ('journal_entry', ?, ?)",
                entry.getId(), owner);

        assertThat(lexical.search(owner, "kajaktúra", today, null, 30, null)).isEmpty();
        assertThat(repairQuery.orphaned(owner, 50)).extracting(MemorySourceRepairQuery.Source::id)
                .contains(entry.getId());
    }

    @Test
    void aNoteColumnOfAnotherTable_isTaintedToo_onlyWhenItsTextChanges() {
        UUID owner = users.createUser().getId();
        UUID id = UUID.randomUUID();
        jdbc.update("insert into weight_log (id, created_by, date, weight_kg, note) values (?, ?, current_date, 80, 'régi')",
                id, owner);
        LearningPauseEntity pause = pauses.open(owner, Instant.now().minus(1, ChronoUnit.HOURS));

        jdbc.update("update weight_log set weight_kg = 81 where id = ?", id); // not prose
        assertThat(taints("weight_log", id)).isZero();
        jdbc.update("update weight_log set note = 'új, szünet közben' where id = ?", id);
        assertThat(taints("weight_log", id)).isEqualTo(1);
        pauses.closeNow(pause);
        jdbc.update("update weight_log set note = 'szünet után' where id = ?", id);
        assertThat(taints("weight_log", id)).isEqualTo(1); // the mark stays
    }

    @Test
    void aTurnAskedInsideAPauseThatEndedWhileTheAnswerWasGenerated_isNeverEmbeddedOrRecalled() {
        UUID owner = users.createUser().getId();
        LocalDate today = LocalDate.now();
        Instant now = Instant.now();
        AiConversationEntity c = conversations.conversation(owner);
        AiMessageEntity question = messages.message(c, AiMessageEntity.ROLE_USER, "Titkos kajaktúra kérdés a Balatonról");
        AiMessageEntity answer = messages.message(c, AiMessageEntity.ROLE_ASSISTANT, "A kajaktúra izgalmasan hangzik.");
        backdater.backdate("ai_message", question.getId(), now.minus(3, ChronoUnit.MINUTES));
        backdater.backdate("ai_message", answer.getId(), now.minus(1, ChronoUnit.MINUTES));
        pauses.closed(owner, now.minus(1, ChronoUnit.HOURS), now.minus(2, ChronoUnit.MINUTES)); // ended mid-turn

        writer.embedTurnByMessageId(answer.getId());

        assertThat(items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(owner, "chat_turn", answer.getId()))
                .isEmpty();
        assertThat(writer.findUnembeddedTurnIds(owner, now.minus(1, ChronoUnit.DAYS))).doesNotContain(answer.getId());
        assertThat(records.read(owner, PersonalRecordSource.named("ai_message"), null, null, null, null,
                "kajaktúra", 0, 50)).isEmpty();
        assertThat(repairQuery.changed(owner, today, "v-test", 50)).extracting(MemorySourceRepairQuery.Source::id)
                .doesNotContain(answer.getId());
        assertThat(List.of(answer.getId())).isNotEmpty();
    }

    @Test
    void anOldJournalAndDecisionEditedDuringAPause_neverFeedTheWeeklyReviewContextOrTheCharacterDetectors() {
        assertOldRowsEditedDuringAPauseStayOut(Instant.now());
    }

    /** 00:17 in Budapest, winter and summer: the pause that started an hour ago began on the previous local day. */
    @ParameterizedTest
    @ValueSource(strings = {"2026-12-24T23:17:00Z", "2026-06-24T22:17:00Z"})
    void anOldJournalAndDecisionEditedDuringAPause_staysOutInTheFirstHourAfterLocalMidnight(String now) {
        assertOldRowsEditedDuringAPauseStayOut(Instant.parse(now));
    }

    private void assertOldRowsEditedDuringAPauseStayOut(Instant now) {
        UUID owner = users.createUser().getId();
        LocalDate today = now.atZone(LearningPauseService.ZONE).toLocalDate();
        // the rows belong to the day BEFORE the one the pause starts on: a day the pause touches is dropped whole, which
        // would hide the taint (and the control row) - an hour after midnight that day is already "yesterday"
        Instant pauseStart = now.minus(1, ChronoUnit.HOURS);
        LocalDate day = pauseStart.atZone(LearningPauseService.ZONE).toLocalDate().minusDays(1);
        var entry = journal.createEntry(owner, day, "Egyszeru nap, semmi extra.", "quickinput");
        var decision = journal.createDecision(owner, day, "Egyszeru dontes arrol hogy mit fozzek.", day.plusDays(7), "ctx");
        var control = journal.createEntry(owner, day, "Kontroll bejegyzes a tavaszi kirandulasrol.", "quickinput");
        for (UUID id : List.of(entry.getId(), decision.getId(), control.getId())) {
            backdater.backdate(id == decision.getId() ? "decision_entry" : "journal_entry", id, now.minus(5, ChronoUnit.HOURS));
        }
        LearningPauseEntity pause = pauses.open(owner, pauseStart);
        jdbc.update("update journal_entry set text = 'Titkos kajaktura a Balatonon szunet kozben' where id = ?", entry.getId());
        jdbc.update("update decision_entry set decision_text = 'Titkos dontes a hajovasarlasrol szunet kozben' where id = ?",
                decision.getId());
        pauses.closeNow(pause);

        LocalDate weekStart = day.with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY));
        for (AiFeature text : List.of(AiFeature.WEEKLY_REVIEW, AiFeature.MEMOIR, AiFeature.WEEKLY_SUGGESTION,
                AiFeature.WEEKLY_SUMMARY)) {
            assertThat(snapshot.facts(text, owner, weekStart.plusDays(6), OpenAreas.ALL).text()).as(text.name())
                    .contains("tavaszi kirandulas").doesNotContain("kajaktura").doesNotContain("hajovasarlas");
        }

        var input = signalReads.gather(owner, today);
        assertThat(input.journalTexts().values().stream().flatMap(List::stream).toList())
                .anyMatch(t -> t.contains("tavaszi")).noneMatch(t -> t.contains("kajaktura"));
        assertThat(input.trend().decisions()).extracting(d -> d.textPreview()).noneMatch(t -> t != null && t.contains("hajovasarlas"));
    }
}
