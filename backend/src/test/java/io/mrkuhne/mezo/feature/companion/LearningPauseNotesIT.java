package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.api.dto.CreateDecisionEntryRequest;
import io.mrkuhne.mezo.api.dto.CreateGratitudeEntryRequest;
import io.mrkuhne.mezo.api.dto.CreateJournalEntryRequest;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity;
import io.mrkuhne.mezo.feature.companion.reflection.entity.TextSignalEntity;
import io.mrkuhne.mezo.feature.companion.reflection.repository.TextSignalRepository;
import io.mrkuhne.mezo.feature.journal.entity.JournalEntryEntity;
import io.mrkuhne.mezo.feature.journal.service.DecisionService;
import io.mrkuhne.mezo.feature.journal.service.GratitudeService;
import io.mrkuhne.mezo.feature.journal.service.JournalService;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Duration;
import java.time.LocalDate;
import java.util.UUID;
import java.util.function.Supplier;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

import io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository;

/**
 * "Most ne tanulj" (mezo-rrjxe), the notes half of the online gate: a journal / gratitude / decision
 * entry written while learning is paused leaves no text signal, no memory embedding and no mention;
 * the same entry written after resume does. Driven through the real services so the domain events
 * fire. The negative side is proven with a control entry (its rows exist => the listeners ran).
 * Gated classes covered here: DecisionEmbeddingListener, GratitudeEmbeddingListener, JournalEmbeddingListener, MentionDetectionListener, ReflectionEmbeddingListener, ReflectionMentionListener, TextSignalListener.
 */
@ActiveProfiles("companion-fake")
class LearningPauseNotesIT extends AbstractIntegrationTest {

    @Autowired private LearningPauseService pause;
    @Autowired private JournalService journalService;
    @Autowired private GratitudeService gratitudeService;
    @Autowired private DecisionService decisionService;
    @Autowired private TextSignalRepository textSignals;
    @Autowired private MemoryEmbeddingRepository embeddings;
    @Autowired private MentionRepository mentions;
    @Autowired private UserPopulator users;
    @Autowired private PersonPopulator people;

    private UUID journal(UUID owner, String text) {
        CreateJournalEntryRequest r = new CreateJournalEntryRequest();
        r.setOccurredOn(LocalDate.now().minusDays(1));
        r.setText(text);
        r.setSource(JournalEntryEntity.SOURCE_QUICKINPUT);
        return journalService.create(owner, r).getId();
    }

    private UUID gratitude(UUID owner, String text) {
        CreateGratitudeEntryRequest r = new CreateGratitudeEntryRequest();
        r.setOccurredOn(LocalDate.now().minusDays(1));
        r.setText(text);
        return gratitudeService.create(owner, r).getId();
    }

    private UUID decision(UUID owner, String text) {
        CreateDecisionEntryRequest r = new CreateDecisionEntryRequest();
        r.setDecidedOn(LocalDate.now().minusDays(1));
        r.setDecisionText(text);
        return decisionService.create(owner, r).getId();
    }

    private boolean embedded(String kind, UUID id) {
        return embeddings.findByKindAndRefId(kind, id).isPresent();
    }

    private boolean mentioned(UUID owner, UUID id) {
        return mentions.findAllByCreatedByAndDeletedFalseOrderByTsDesc(owner).stream()
                .anyMatch(m -> id.equals(m.getSourceRefId()));
    }

    /** One paused write, one control write after resume; the control's rows prove the listeners ran. */
    private void run(String kind, Supplier<UUID> pausedWrite, Supplier<UUID> controlWrite, UUID owner) {
        pause.start(owner, "UNTIL_RESUMED");
        UUID pausedId = pausedWrite.get();
        pause.end(owner);
        UUID controlId = controlWrite.get();

        await().atMost(Duration.ofSeconds(10)).untilAsserted(() -> {
            assertThat(embedded(kind, controlId)).isTrue();
            assertThat(mentioned(owner, controlId)).isTrue();
            if (!MemoryEmbeddingEntity.KIND_DECISION.equals(kind)) { // decisions have no text signal
                assertThat(textSignals.findBySourceKindAndSourceIdAndDeletedFalse(kind, controlId)).isNotEmpty();
            }
        });
        assertThat(embedded(kind, pausedId)).isFalse();
        assertThat(mentioned(owner, pausedId)).isFalse();
        assertThat(textSignals.findBySourceKindAndSourceIdAndDeletedFalse(TextSignalEntity.SOURCE_JOURNAL, pausedId)).isEmpty();
        assertThat(textSignals.findBySourceKindAndSourceIdAndDeletedFalse(TextSignalEntity.SOURCE_GRATITUDE, pausedId)).isEmpty();
    }

    @Test
    void aJournalEntryDuringAPause_leavesNoSignalEmbeddingOrMention() {
        UUID owner = users.createUser().getId();
        people.createPerson(owner, "Anna");
        run(MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY,
                () -> journal(owner, "Annával sétáltunk, jó nap volt. Ma is."),
                () -> journal(owner, "Annával sétáltunk, jó nap volt."), owner);
    }

    @Test
    void aGratitudeEntryDuringAPause_leavesNoSignalEmbeddingOrMention() {
        UUID owner = users.createUser().getId();
        people.createPerson(owner, "Anna");
        run(MemoryEmbeddingEntity.KIND_GRATITUDE,
                () -> gratitude(owner, "Hálás vagyok Annáért. Most is."),
                () -> gratitude(owner, "Hálás vagyok Annáért."), owner);
    }

    @Test
    void aDecisionDuringAPause_leavesNoEmbeddingOrMention() {
        UUID owner = users.createUser().getId();
        people.createPerson(owner, "Anna");
        run(MemoryEmbeddingEntity.KIND_DECISION,
                () -> decision(owner, "Annával közösen döntöttünk az új beosztásról."),
                () -> decision(owner, "Annával megbeszéltük a hétvégi tervet."), owner);
    }
}
