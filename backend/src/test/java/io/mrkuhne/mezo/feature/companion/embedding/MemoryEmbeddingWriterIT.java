package io.mrkuhne.mezo.feature.companion.embedding;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryVectorEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryVectorRepository;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository;
import io.mrkuhne.mezo.feature.journal.entity.DecisionEntryEntity;
import io.mrkuhne.mezo.feature.journal.entity.JournalEntryEntity;
import io.mrkuhne.mezo.feature.journal.entity.GratitudeEntryEntity;
import io.mrkuhne.mezo.feature.llmlog.context.CallLabels;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;

/** V2.2 embed pipeline: idempotent unit writes, message-derived dating, replace-by-day. */
@ActiveProfiles("companion-fake")
class MemoryEmbeddingWriterIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 20);

    @Autowired private MemoryEmbeddingWriter memoryEmbeddingWriter;
    @Autowired private MemoryEmbeddingRepository memoryEmbeddingRepository;
    @Autowired private MemoryItemRepository memoryItemRepository;
    @Autowired private MemoryVectorRepository memoryVectorRepository;
    @Autowired private DailySummaryRepository dailySummaryRepository;
    @Autowired private UserPopulator userPopulator;
    @Autowired private DailySummaryPopulator dailySummaryPopulator;
    @Autowired private AiConversationPopulator aiConversationPopulator;
    @Autowired private AiMessagePopulator aiMessagePopulator;
    @Autowired private JournalPopulator journalPopulator;
    @Autowired private PeriodSummaryPopulator periodSummaryPopulator;
    @Autowired private io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator embeddingPopulator;
    @Autowired private EmbeddingPort embeddingPort;
    @Autowired private LlmCallContextHolder callContext;

    @Test
    void testWriteSummary_shouldReembedFirstChunk_whenLegacyPrefixUsedDifferentBoundary() {
        UUID owner = userPopulator.createUser().getId();
        String first = "x".repeat(1099) + " ";
        String full = first + "y".repeat(2000);
        var summary = dailySummaryPopulator.summary(owner, DAY, full);
        embeddingPopulator.embedding(owner, "daily_summary", summary.getId(), full.substring(0, 2000), DAY,
                io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector(0));
        memoryEmbeddingWriter.writeSummary(summary);
        var item = memoryItemRepository.findByCreatedByAndSourceKindAndSourceId(owner, "daily_summary", summary.getId()).orElseThrow();
        assertThat(item.getContent()).isEqualTo(first);
        var vector = memoryVectorRepository.findByCreatedByAndMemoryItemIdOrderByEmbeddingVersion(owner, item.getId()).getFirst();
        assertThat(vector.getEmbedding()).containsExactly(embedded(first));
    }

    /** mezo-lb2yb: the legacy store keeps vectors of whatever model wrote them (Gemini until the
     *  OpenAI switch). Re-publishing an unchanged legacy row must NEVER copy that stored vector into
     *  the serving generation — the projection re-embeds with the CURRENT port instead. */
    @Test
    void testWriteSummary_shouldNeverCopyAStoredLegacyVector_intoTheServingGeneration() {
        UUID owner = userPopulator.createUser().getId();
        String narrative = "Nyugodt nap, korai lefekvés.";
        var summary = dailySummaryPopulator.summary(owner, DAY, narrative);
        float[] oldModelVector = io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector(3);
        embeddingPopulator.embedding(owner, "daily_summary", summary.getId(), narrative, DAY, oldModelVector);

        memoryEmbeddingWriter.writeSummary(summary);

        var item = memoryItemRepository.findByCreatedByAndSourceKindAndSourceId(owner, "daily_summary", summary.getId()).orElseThrow();
        var vector = memoryVectorRepository.findByCreatedByAndMemoryItemIdOrderByEmbeddingVersion(owner, item.getId()).getFirst();
        assertThat(vector.getEmbedding()).isNotEqualTo(oldModelVector)
                .containsExactly(embedded(narrative));
    }

    @Test
    void testEmbedTurnByMessageId_shouldPersistTurnUnit_whenNewTurn() {
        UUID owner = userPopulator.createUser().getId();
        AiConversationEntity conversation = aiConversationPopulator.conversation(owner);
        aiMessagePopulator.message(conversation, AiMessageEntity.ROLE_USER, "mit egyek?");
        AiMessageEntity assistant = aiMessagePopulator.message(
                conversation, AiMessageEntity.ROLE_ASSISTANT, "fehérjét");

        memoryEmbeddingWriter.embedTurnByMessageId(assistant.getId());

        List<MemoryEmbeddingEntity> rows = memoryEmbeddingRepository.findAll();
        assertThat(rows).hasSize(1);
        MemoryEmbeddingEntity row = rows.getFirst();
        assertThat(row.getKind()).isEqualTo(MemoryEmbeddingEntity.KIND_CHAT_TURN);
        assertThat(row.getRefId()).isEqualTo(assistant.getId());
        assertThat(row.getContent()).isEqualTo("Felhasználó: mit egyek?\nMezo: fehérjét");
        // occurred_on = the episode's day (the assistant row's creation day), never the embed day
        assertThat(row.getOccurredOn())
                .isEqualTo(LocalDate.ofInstant(assistant.getCreatedAt(), ZoneId.systemDefault()));
        assertThat(row.getEmbedding()).hasSize(EmbeddingPort.DIMENSIONS);
        assertProjected(owner, MemoryEmbeddingEntity.KIND_CHAT_TURN, assistant.getId(), row.getContent());
    }

    @Test
    void testEmbedTurnByMessageId_shouldSkip_whenAlreadyEmbedded() {
        UUID owner = userPopulator.createUser().getId();
        AiConversationEntity conversation = aiConversationPopulator.conversation(owner);
        aiMessagePopulator.message(conversation, AiMessageEntity.ROLE_USER, "kérdés");
        AiMessageEntity assistant = aiMessagePopulator.message(
                conversation, AiMessageEntity.ROLE_ASSISTANT, "válasz");
        memoryEmbeddingWriter.embedTurnByMessageId(assistant.getId());

        memoryEmbeddingWriter.embedTurnByMessageId(assistant.getId());

        assertThat(memoryEmbeddingRepository.findAll()).hasSize(1);
    }

    @Test
    void testEmbedTurnByMessageId_shouldNoOp_whenIdIsNotAnAssistantRow() {
        UUID owner = userPopulator.createUser().getId();
        AiConversationEntity conversation = aiConversationPopulator.conversation(owner);
        AiMessageEntity userRow = aiMessagePopulator.message(
                conversation, AiMessageEntity.ROLE_USER, "csak kérdés");

        memoryEmbeddingWriter.embedTurnByMessageId(userRow.getId());
        memoryEmbeddingWriter.embedTurnByMessageId(UUID.randomUUID());

        assertThat(memoryEmbeddingRepository.findAll()).isEmpty();
    }

    @Test
    void testEmbedTurnByMessageId_shouldCapContent_whenOverMaxChars() {
        UUID owner = userPopulator.createUser().getId();
        AiConversationEntity conversation = aiConversationPopulator.conversation(owner);
        aiMessagePopulator.message(conversation, AiMessageEntity.ROLE_USER, "x".repeat(3000));
        AiMessageEntity assistant = aiMessagePopulator.message(
                conversation, AiMessageEntity.ROLE_ASSISTANT, "y");

        memoryEmbeddingWriter.embedTurnByMessageId(assistant.getId());

        // embed-max-chars: 2000 — the stored content IS what got embedded, capped.
        assertThat(memoryEmbeddingRepository.findAll().getFirst().getContent()).hasSize(2000);
    }

    @Test
    void testWriteSummary_shouldPersistEmbedding_whenSummaryGiven() {
        UUID owner = userPopulator.createUser().getId();
        DailySummaryEntity summary = dailySummaryPopulator.summary(owner, DAY, "kemény leg-day volt");

        memoryEmbeddingWriter.writeSummary(summary);
        memoryEmbeddingWriter.writeSummary(summary);

        List<MemoryEmbeddingEntity> rows = memoryEmbeddingRepository.findAll();
        assertThat(rows).hasSize(1);
        assertThat(rows.getFirst().getKind()).isEqualTo(MemoryEmbeddingEntity.KIND_DAILY_SUMMARY);
        assertThat(rows.getFirst().getRefId()).isEqualTo(summary.getId());
        assertThat(rows.getFirst().getContent()).isEqualTo("kemény leg-day volt");
        assertThat(rows.getFirst().getOccurredOn()).isEqualTo(DAY);
        assertProjected(owner, MemoryEmbeddingEntity.KIND_DAILY_SUMMARY, summary.getId(), summary.getNarrative());
    }

    @Test
    void testWriteSummary_shouldReplaceStaleEmbedding_whenSummaryRegeneratedForSameDay() {
        UUID owner = userPopulator.createUser().getId();
        DailySummaryEntity original = dailySummaryPopulator.summary(owner, DAY, "első verzió");
        memoryEmbeddingWriter.writeSummary(original);
        // The regeneration path: soft-delete the summary row, a new one is generated for the day.
        dailySummaryRepository.delete(original);
        dailySummaryRepository.flush();
        DailySummaryEntity regenerated = dailySummaryPopulator.summary(owner, DAY, "második verzió");

        memoryEmbeddingWriter.writeSummary(regenerated);

        List<MemoryEmbeddingEntity> live = memoryEmbeddingRepository
                .findByCreatedByAndKindAndOccurredOn(owner, MemoryEmbeddingEntity.KIND_DAILY_SUMMARY, DAY);
        assertThat(live).hasSize(1);
        assertThat(live.getFirst().getRefId()).isEqualTo(regenerated.getId());
        assertThat(live.getFirst().getContent()).isEqualTo("második verzió");
    }

    @Test
    void testFindUnembeddedTurnIds_shouldListOnlyMissingAssistantRows_whenSomeEmbedded() {
        UUID owner = userPopulator.createUser().getId();
        AiConversationEntity conversation = aiConversationPopulator.conversation(owner);
        aiMessagePopulator.message(conversation, AiMessageEntity.ROLE_USER, "első kérdés");
        AiMessageEntity embedded = aiMessagePopulator.message(
                conversation, AiMessageEntity.ROLE_ASSISTANT, "első válasz");
        aiMessagePopulator.message(conversation, AiMessageEntity.ROLE_USER, "második kérdés");
        AiMessageEntity missing = aiMessagePopulator.message(
                conversation, AiMessageEntity.ROLE_ASSISTANT, "második válasz");
        memoryEmbeddingWriter.embedTurnByMessageId(embedded.getId());

        List<UUID> ids = memoryEmbeddingWriter.findUnembeddedTurnIds(owner, Instant.now().minusSeconds(3600));

        assertThat(ids).containsExactly(missing.getId());
    }

    /** Atlas 5.3: single-store switched back off. What was written meanwhile has a memory but no legacy row: the nightly
     *  catch-up offers it, and writing it adds the legacy row without a second memory. */
    @Test
    void testFindUnembeddedTurnIds_shouldOfferATurnWrittenWhileSingleStoreWasOn() {
        UUID owner = userPopulator.createUser().getId();
        AiConversationEntity conversation = aiConversationPopulator.conversation(owner);
        aiMessagePopulator.message(conversation, AiMessageEntity.ROLE_USER, "kérdés");
        AiMessageEntity turn = aiMessagePopulator.message(conversation, AiMessageEntity.ROLE_ASSISTANT, "válasz");
        memoryEmbeddingWriter.embedTurnByMessageId(turn.getId());
        memoryEmbeddingRepository.deleteAllInBatch(); // = the store as single-store leaves it

        assertThat(memoryEmbeddingWriter.findUnembeddedTurnIds(owner, Instant.now().minusSeconds(3600)))
                .containsExactly(turn.getId());
        memoryEmbeddingWriter.embedTurnByMessageId(turn.getId());

        assertThat(memoryEmbeddingRepository.findAll()).hasSize(1);
        assertThat(memoryItemRepository.findAll()).filteredOn(item -> turn.getId().equals(item.getSourceId())).hasSize(1);
    }

    @Test
    void testWriteJournal_shouldPersistJournalUnit_whenNewEntry() {
        UUID owner = userPopulator.createUser().getId();
        JournalEntryEntity entry = journalPopulator.createEntry(owner, DAY, "Ma jó napom volt.",
                JournalEntryEntity.SOURCE_QUICKINPUT);

        memoryEmbeddingWriter.writeJournal(entry);

        List<MemoryEmbeddingEntity> rows = memoryEmbeddingRepository.findAll();
        assertThat(rows).hasSize(1);
        MemoryEmbeddingEntity row = rows.getFirst();
        assertThat(row.getKind()).isEqualTo(MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY);
        assertThat(row.getRefId()).isEqualTo(entry.getId());
        assertThat(row.getContent()).isEqualTo(entry.getText());
        assertThat(row.getOccurredOn()).isEqualTo(entry.getOccurredOn());
        assertThat(row.getEmbedding()).hasSize(EmbeddingPort.DIMENSIONS);
        assertProjected(owner, MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY, entry.getId(), entry.getText());
    }

    @Test
    void testWriteJournal_shouldReembedInPlace_whenEntryEdited() {
        UUID owner = userPopulator.createUser().getId();
        JournalEntryEntity entry = journalPopulator.createEntry(owner, DAY, "Eredeti szöveg.",
                JournalEntryEntity.SOURCE_QUICKINPUT);
        memoryEmbeddingWriter.writeJournal(entry);
        MemoryEmbeddingEntity original = memoryEmbeddingRepository.findAll().getFirst();
        UUID originalRowId = original.getId();
        float[] originalEmbedding = original.getEmbedding();

        entry.setText("Módosított szöveg.");
        entry.setOccurredOn(DAY.plusDays(1));
        memoryEmbeddingWriter.writeJournal(entry);

        List<MemoryEmbeddingEntity> rows = memoryEmbeddingRepository.findAll();
        assertThat(rows).hasSize(1);
        MemoryEmbeddingEntity row = rows.getFirst();
        assertThat(row.getId()).isEqualTo(originalRowId);
        assertThat(row.getContent()).isEqualTo("Módosított szöveg.");
        assertThat(row.getOccurredOn()).isEqualTo(DAY.plusDays(1));
        // The fake embedding adapter is deterministic per input text (seeded Random(text.hashCode())),
        // so distinct texts must yield distinct vectors — proves the re-embed actually re-embedded,
        // not just re-stamped content/occurredOn on a stale vector.
        assertThat(row.getEmbedding()).hasSize(EmbeddingPort.DIMENSIONS);
        assertThat(row.getEmbedding()).isNotEqualTo(originalEmbedding);
        assertProjected(owner, MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY, entry.getId(), entry.getText());
    }

    @Test
    void testDeleteJournalEmbedding_shouldSoftDeleteRow_whenPresent() {
        UUID owner = userPopulator.createUser().getId();
        JournalEntryEntity entry = journalPopulator.createEntry(owner, DAY, "Törlendő bejegyzés.",
                JournalEntryEntity.SOURCE_QUICKINPUT);
        memoryEmbeddingWriter.writeJournal(entry);

        memoryEmbeddingWriter.deleteJournalEmbedding(entry.getId());

        assertThat(memoryEmbeddingRepository
                .findByKindAndRefId(MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY, entry.getId()))
                .isEmpty();
        assertSuppressed(owner, MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY, entry.getId());
    }

    @Test
    void testWriteDecision_shouldPersistDecisionUnit_whenNewEntry() {
        UUID owner = userPopulator.createUser().getId();
        DecisionEntryEntity decision = journalPopulator.createDecision(owner, DAY,
                "Váltok esti edzésre.", DAY.plusDays(30), "ctx");

        memoryEmbeddingWriter.writeDecision(decision);

        List<MemoryEmbeddingEntity> rows = memoryEmbeddingRepository.findAll();
        assertThat(rows).hasSize(1);
        MemoryEmbeddingEntity row = rows.getFirst();
        assertThat(row.getKind()).isEqualTo(MemoryEmbeddingEntity.KIND_DECISION);
        assertThat(row.getRefId()).isEqualTo(decision.getId());
        // No outcome yet — content is the decision text alone, no "Kimenet" suffix.
        assertThat(row.getContent()).isEqualTo(decision.getDecisionText());
        assertThat(row.getOccurredOn()).isEqualTo(decision.getDecidedOn());
        assertThat(row.getEmbedding()).hasSize(EmbeddingPort.DIMENSIONS);
        assertProjected(owner, MemoryEmbeddingEntity.KIND_DECISION, decision.getId(), decision.getDecisionText());
    }

    @Test
    void testWriteDecision_shouldReembedInPlace_whenReviewed() {
        UUID owner = userPopulator.createUser().getId();
        DecisionEntryEntity decision = journalPopulator.createDecision(owner, DAY,
                "Esti edzésre váltok.", DAY.plusDays(30), "ctx");
        memoryEmbeddingWriter.writeDecision(decision);
        MemoryEmbeddingEntity original = memoryEmbeddingRepository.findAll().getFirst();
        UUID originalRowId = original.getId();
        float[] originalEmbedding = original.getEmbedding();

        decision.setOutcomeRating((short) 4);
        decision.setOutcomeText("Jobban aludtam tőle.");
        memoryEmbeddingWriter.writeDecision(decision);

        List<MemoryEmbeddingEntity> rows = memoryEmbeddingRepository.findAll();
        assertThat(rows).hasSize(1);
        MemoryEmbeddingEntity row = rows.getFirst();
        assertThat(row.getId()).isEqualTo(originalRowId);
        assertThat(row.getContent()).isEqualTo(
                "Esti edzésre váltok.\n\nKimenet (4/5): Jobban aludtam tőle.");
        // The fake embedding adapter is deterministic per input text (seeded Random(text.hashCode())),
        // so distinct content must yield a distinct vector — proves the re-embed actually re-embedded,
        // not just re-stamped content on a stale vector (the testWriteJournal_shouldReembedInPlace_*
        // precedent above).
        assertThat(row.getEmbedding()).hasSize(EmbeddingPort.DIMENSIONS);
        assertThat(row.getEmbedding()).isNotEqualTo(originalEmbedding);
        assertProjected(owner, MemoryEmbeddingEntity.KIND_DECISION, decision.getId(), row.getContent());
    }

    @Test
    void testWriteGratitude_shouldCreateOneRow_whenFirstWrite() {
        UUID owner = userPopulator.createUser().getId();
        GratitudeEntryEntity entry = journalPopulator.createGratitude(owner, DAY,
                "hála a csendért", "mindfulness");

        memoryEmbeddingWriter.writeGratitude(entry);

        assertThat(memoryEmbeddingRepository.findByKindAndRefId(MemoryEmbeddingEntity.KIND_GRATITUDE, entry.getId()))
                .isPresent();
        assertProjected(owner, MemoryEmbeddingEntity.KIND_GRATITUDE, entry.getId(), entry.getText());
    }

    @Test
    void testDeleteGratitudeEmbedding_shouldRemoveRow_whenPresent() {
        UUID owner = userPopulator.createUser().getId();
        GratitudeEntryEntity entry = journalPopulator.createGratitude(owner, DAY, "x", null);
        memoryEmbeddingWriter.writeGratitude(entry);

        memoryEmbeddingWriter.deleteGratitudeEmbedding(entry.getId());

        assertThat(memoryEmbeddingRepository.findByKindAndRefId(MemoryEmbeddingEntity.KIND_GRATITUDE, entry.getId()))
                .isEmpty();
        assertSuppressed(owner, MemoryEmbeddingEntity.KIND_GRATITUDE, entry.getId());
    }

    @Test
    void testWritePeriodSummary_shouldEmbedWeeklyUnitAtPeriodStart_whenGranularityIsWeek() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate monday = LocalDate.of(2026, 8, 17);
        PeriodSummaryEntity week = periodSummaryPopulator.periodSummary(
                owner, PeriodSummaryEntity.GRANULARITY_WEEK, monday, "Három edzés, stabil alvás.");

        memoryEmbeddingWriter.writePeriodSummary(week);

        MemoryEmbeddingEntity row = memoryEmbeddingRepository
                .findByKindAndRefId(MemoryEmbeddingEntity.KIND_WEEKLY_SUMMARY, week.getId())
                .orElseThrow();
        assertThat(row.getCreatedBy()).isEqualTo(owner);
        assertThat(row.getOccurredOn()).isEqualTo(monday);
        assertThat(row.getContent()).isEqualTo("Három edzés, stabil alvás.");
        assertThat(row.getEmbedding()).hasSize(EmbeddingPort.DIMENSIONS);
        assertProjected(owner, MemoryEmbeddingEntity.KIND_WEEKLY_SUMMARY, week.getId(), week.getSummaryText());
    }

    @Test
    void testWritePeriodSummary_shouldEmbedMonthlyUnit_whenGranularityIsMonth() {
        UUID owner = userPopulator.createUser().getId();
        PeriodSummaryEntity month = periodSummaryPopulator.periodSummary(
                owner, PeriodSummaryEntity.GRANULARITY_MONTH, LocalDate.of(2026, 7, 1), "Júliusi ív.");

        memoryEmbeddingWriter.writePeriodSummary(month);

        assertThat(memoryEmbeddingRepository.existsByKindAndRefId(
                MemoryEmbeddingEntity.KIND_MONTHLY_SUMMARY, month.getId())).isTrue();
        assertThat(memoryEmbeddingRepository.countByCreatedByAndKind(
                owner, MemoryEmbeddingEntity.KIND_WEEKLY_SUMMARY)).isZero();
        assertProjected(owner, MemoryEmbeddingEntity.KIND_MONTHLY_SUMMARY, month.getId(), month.getSummaryText());
    }

    @Test
    void testWritePeriodSummary_shouldRefreshVectorInPlace_whenPeriodTextChanged() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate monday = LocalDate.of(2026, 8, 17);
        PeriodSummaryEntity week = periodSummaryPopulator.periodSummary(
                owner, PeriodSummaryEntity.GRANULARITY_WEEK, monday, "Első változat.");
        memoryEmbeddingWriter.writePeriodSummary(week);

        week.setSummaryText("Javított változat.");
        memoryEmbeddingWriter.writePeriodSummary(week);

        assertThat(memoryEmbeddingRepository.countByCreatedByAndKind(
                owner, MemoryEmbeddingEntity.KIND_WEEKLY_SUMMARY)).isEqualTo(1);
        assertThat(memoryEmbeddingRepository
                .findByKindAndRefId(MemoryEmbeddingEntity.KIND_WEEKLY_SUMMARY, week.getId())
                .orElseThrow().getContent()).isEqualTo("Javított változat.");
        assertProjected(owner, MemoryEmbeddingEntity.KIND_WEEKLY_SUMMARY, week.getId(), week.getSummaryText());
    }

    private void assertProjected(UUID owner, String kind, UUID refId, String content) {
        MemoryItemEntity item = memoryItemRepository
                .findByCreatedByAndSourceKindAndSourceId(owner, kind, refId)
                .orElseThrow();
        assertThat(item.getContent()).isEqualTo(content);
        assertThat(item.getState()).isEqualTo(MemoryItemEntity.STATE_ACTIVE);
        assertThat(memoryVectorRepository
                .findByCreatedByAndMemoryItemIdAndEmbeddingVersionAndStatusAndDeletedFalse(
                        owner, item.getId(), "gemini-embedding-001-768-v1", MemoryVectorEntity.STATUS_READY))
                .isPresent();
    }

    private void assertSuppressed(UUID owner, String kind, UUID refId) {
        MemoryItemEntity item = memoryItemRepository
                .findByCreatedByAndSourceKindAndSourceId(owner, kind, refId)
                .orElseThrow();
        assertThat(item.getState()).isEqualTo(MemoryItemEntity.STATE_SUPPRESSED);
        assertThat(memoryVectorRepository.findByCreatedByAndMemoryItemIdOrderByEmbeddingVersion(owner, item.getId()))
                .isEmpty();
    }

    private float[] embedded(String text) {
        return callContext.runWith(CallLabels.direct(), () -> embeddingPort.embedDocuments(List.of(text)).getFirst());
    }
}
