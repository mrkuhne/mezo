package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.embedding.NoteEmbeddingCatchUp;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.LexicalMemoryQuery;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemorySourceRepairQuery;
import io.mrkuhne.mezo.feature.companion.repository.PersonalRecordQuery;
import io.mrkuhne.mezo.feature.companion.repository.PersonalRecordSource;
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
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe, T10): material written inside a pause is invisible to every recall and raw-record
 * read - unified recall, the personal-record tool, the repair sweep (which also never projects it) - even when a
 * projection of it already exists; material outside the pause stays. The ChatForgetRecallIT idiom.
 */
@ActiveProfiles("companion-fake")
class LearningPauseRecallIT extends AbstractIntegrationTest {

    @Autowired private NoteEmbeddingCatchUp catchUp;
    @Autowired private LexicalMemoryQuery lexical;
    @Autowired private MemoryItemRepository items;
    @Autowired private MemorySourceRepairQuery repairQuery;
    @Autowired private PersonalRecordQuery records;
    @Autowired private UserPopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private JournalPopulator journal;
    @Autowired private PausePopulator pauses;
    @Autowired private CreatedAtBackdater backdater;

    private record Turn(AiMessageEntity user, AiMessageEntity assistant) {}

    private Turn turn(UUID owner, String userText, String assistantText) {
        AiConversationEntity c = conversations.conversation(owner);
        return new Turn(messages.message(c, AiMessageEntity.ROLE_USER, userText),
                messages.message(c, AiMessageEntity.ROLE_ASSISTANT, assistantText));
    }

    private void into(Turn t, Instant at) {
        backdater.backdate("ai_message", t.user().getId(), at);
        backdater.backdate("ai_message", t.assistant().getId(), at.plusSeconds(5));
    }

    @Test
    void aProjectedTurnMadeInsideALaterKnownPause_vanishesFromRecallAndRecords_andIsRetiredByRepair() {
        UUID owner = users.createUser().getId();
        LocalDate today = LocalDate.now();
        Turn paused = turn(owner, "Titkos kajaktúra a Balatonon", "A kajaktúra izgalmasan hangzik.");
        Turn kept = turn(owner, "Hegymászás a Tátrában", "A hegymászás remek ötlet.");
        catchUp.run(owner, today);
        assertThat(lexical.search(owner, "kajaktúra", today, null, 30, null)).isNotEmpty();

        Instant now = Instant.now();
        into(paused, now.minus(7, ChronoUnit.HOURS));
        pauses.closed(owner, now.minus(10, ChronoUnit.HOURS), now.minus(5, ChronoUnit.HOURS));

        assertThat(lexical.search(owner, "kajaktúra", today, null, 30, null)).isEmpty();
        assertThat(lexical.search(owner, "hegymászás", today, null, 30, null))
                .extracting(LexicalMemoryQuery.Hit::sourceId).containsExactly(kept.assistant().getId());
        assertThat(records.read(owner, PersonalRecordSource.named("ai_message"), null, null, null, null,
                "kajaktúra", 0, 50)).isEmpty();
        assertThat(records.read(owner, PersonalRecordSource.named("memory_item"), null, null, null, null,
                "kajaktúra", 0, 50)).isEmpty();
        assertThat(records.read(owner, PersonalRecordSource.named("ai_message"), null, null, null, null,
                "hegymászás", 0, 50)).extracting(PersonalRecordQuery.Row::id)
                .containsExactlyInAnyOrder(kept.user().getId(), kept.assistant().getId());

        assertThat(repairQuery.orphaned(owner, 50)).extracting(MemorySourceRepairQuery.Source::id)
                .containsExactly(paused.assistant().getId());
        catchUp.run(owner, today);
        assertThat(items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(
                owner, "chat_turn", paused.assistant().getId()).getFirst().getState()).isEqualTo("suppressed");
        assertThat(items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(
                owner, "chat_turn", kept.assistant().getId()).getFirst().getState()).isEqualTo("active");
    }

    @Test
    void aNoteWrittenInsideAKnownPause_isNeverProjected_whileTheControlNoteIs() {
        UUID owner = users.createUser().getId();
        LocalDate day = LocalDate.now().minusDays(1);
        Instant now = Instant.now();
        pauses.closed(owner, now.minus(10, ChronoUnit.HOURS), now.minus(5, ChronoUnit.HOURS));
        var inside = journal.createEntry(owner, day, "Titkos kajaktúra naplóbejegyzés a tóparton.", "quickinput");
        var control = journal.createEntry(owner, day, "Hegymászás a Tátrában, remek nap volt.", "quickinput");
        backdater.backdate("journal_entry", inside.getId(), now.minus(7, ChronoUnit.HOURS));

        catchUp.run(owner, LocalDate.now());

        assertThat(items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(owner, "journal_entry", control.getId()))
                .isNotEmpty();
        assertThat(items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(owner, "journal_entry", inside.getId()))
                .isEmpty();
        assertThat(records.read(owner, PersonalRecordSource.named("journal_entry"), null, null, null, null,
                "kajaktúra", 0, 50)).isEmpty();
        assertThat(records.read(owner, PersonalRecordSource.named("journal_entry"), null, null, null, null,
                "hegymászás", 0, 50)).hasSize(1);
    }
}
