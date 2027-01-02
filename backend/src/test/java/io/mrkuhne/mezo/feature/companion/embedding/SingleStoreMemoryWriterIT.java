package io.mrkuhne.mezo.feature.companion.embedding;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.NarrativeNoteSource;
import io.mrkuhne.mezo.feature.companion.NarrativeNoteSource.Note;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryVectorEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryVectorRepository;
import io.mrkuhne.mezo.feature.journal.entity.DecisionEntryEntity;
import io.mrkuhne.mezo.feature.journal.entity.GratitudeEntryEntity;
import io.mrkuhne.mezo.feature.journal.entity.JournalEntryEntity;
import io.mrkuhne.mezo.feature.ritual.entity.RitualDayEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import io.mrkuhne.mezo.support.populator.RitualPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 5.2b (mezo-r36n9.485.39): the writer with {@code single-store} on. The twin of {@code
 * MemoryEmbeddingWriterIT} (which pins the two-store path, switch off): each source kind is written, written again,
 * edited and removed, and at every step the legacy table holds no row and the embedding provider is asked exactly as
 * often as a text changed. Not transactional: the hand-off to the store happens when the writer's transaction commits.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.atlas.single-store=true")
@Import(SingleStoreMemoryWriterIT.CountingEmbedding.class)
class SingleStoreMemoryWriterIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 20);
    private static final String SERVING = "gemini-embedding-001-768-v1";

    /** Counts the texts sent for storage; the vectors are the fake adapter's own. */
    static class CountingPort implements EmbeddingPort {
        private final FakeEmbeddingAdapter fake;
        final AtomicInteger documents = new AtomicInteger();
        /** What happens elsewhere while the provider is still working on the text (a delete, a forget, an outage). */
        volatile Runnable meanwhile = () -> { };

        CountingPort(FakeEmbeddingAdapter fake) {
            this.fake = fake;
        }

        @Override
        public List<float[]> embedDocuments(List<String> texts) {
            documents.addAndGet(texts.size());
            meanwhile.run();
            return fake.embedDocuments(texts);
        }

        @Override
        public float[] embedQuery(String text) {
            return fake.embedQuery(text);
        }
    }

    @TestConfiguration
    static class CountingEmbedding {
        @Bean
        @Primary
        CountingPort countingEmbeddingPort(FakeEmbeddingAdapter fake) {
            return new CountingPort(fake);
        }
    }

    @Autowired private MemoryEmbeddingWriter writer;
    @Autowired private MemoryItemRepository items;
    @Autowired private MemoryVectorRepository vectors;
    @Autowired private CountingPort embedding;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private UserPopulator users;
    @Autowired private DailySummaryPopulator dailySummaries;
    @Autowired private PeriodSummaryPopulator periodSummaries;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private JournalPopulator journal;
    @Autowired private RitualPopulator rituals;
    @Autowired private MemoryEmbeddingPopulator legacy;
    @Autowired private NoteEmbeddingCatchUp catchUp;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private JournalEmbeddingListener journalListener;
    @Autowired private io.mrkuhne.mezo.feature.companion.memory.service.MemorySourceRepairService repair;
    @Autowired private io.mrkuhne.mezo.support.populator.CharacterReplyPopulator characterReplies;
    @Autowired private CheckInRepository checkInRepository;
    @Autowired private io.mrkuhne.mezo.feature.companion.memory.service.MemoryProjectionWriter projection;

    @BeforeEach
    void resetCounter() {
        embedding.documents.set(0);
        embedding.meanwhile = () -> { };
    }

    // ── chat turn ──────────────────────────────────────────────────────────────────────────────────────────────────

    @Test
    void testEmbedTurn_shouldWriteOneMemory_andNoLegacyRow_withOneEmbeddingCall() {
        UUID owner = users.createUser().getId();
        AiMessageEntity assistant = turn(owner, "mit egyek?", "fehérjét");

        writer.embedTurnByMessageId(assistant.getId());

        MemoryItemEntity item = active(owner, "chat_turn", assistant.getId(), "Felhasználó: mit egyek?\nMezo: fehérjét");
        assertThat(item.getOccurredOn())
                .isEqualTo(LocalDate.ofInstant(assistant.getCreatedAt(), ZoneId.systemDefault()));
        assertThat(embedding.documents).hasValue(1);
        assertThat(legacyRows()).isZero();

        writer.embedTurnByMessageId(assistant.getId());

        assertThat(embedding.documents).as("an unchanged turn costs nothing").hasValue(1);
        assertThat(legacyRows()).isZero();
    }

    @Test
    void testEmbedTurn_shouldWriteNothing_whenTheQuestionWasForgotten() {
        UUID owner = users.createUser().getId();
        AiConversationEntity conversation = conversations.conversation(owner);
        AiMessageEntity question = messages.message(conversation, AiMessageEntity.ROLE_USER, "titok");
        AiMessageEntity assistant = messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, "értem");
        jdbc.update("update ai_message set extraction_blocked = true where id = ?", question.getId());

        writer.embedTurnByMessageId(assistant.getId());

        assertThat(items.findAll()).isEmpty();
        assertThat(embedding.documents).hasValue(0);
        assertThat(legacyRows()).isZero();
    }

    @Test
    void testFindUnembeddedTurnIds_shouldReadTheMemoryStore_notTheLegacyTable() {
        UUID owner = users.createUser().getId();
        AiMessageEntity written = turn(owner, "k1", "v1");
        AiMessageEntity onlyLegacy = turn(owner, "k2", "v2");
        AiMessageEntity suppressed = turn(owner, "k3", "v3");
        writer.embedTurnByMessageId(written.getId());
        writer.embedTurnByMessageId(suppressed.getId());
        jdbc.update("update memory_item set state = 'suppressed' where source_id = ?", suppressed.getId());
        // a row from before the switch does not make the turn "embedded": only the store that answers counts
        legacy.embedding(owner, "chat_turn", onlyLegacy.getId(), "régi", DAY, MemoryEmbeddingPopulator.axisVector(1));

        List<UUID> missing = writer.findUnembeddedTurnIds(owner, Instant.now().minusSeconds(3600));

        assertThat(missing).as("a suppressed turn was written: it is not offered again every night")
                .containsExactly(onlyLegacy.getId());
    }

    // ── daily summary ──────────────────────────────────────────────────────────────────────────────────────────────

    @Test
    void testWriteSummary_shouldReplaceTheDaysEarlierSummary_inTheStoreAndInTheLegacyTable() {
        UUID owner = users.createUser().getId();
        DailySummaryEntity old = dailySummaries.summary(owner, DAY, "régi összefoglaló");
        writer.writeSummary(old);
        // the earlier summary also has a row from before the switch
        legacy.embedding(owner, "daily_summary", old.getId(), "régi összefoglaló", DAY, MemoryEmbeddingPopulator.axisVector(2));
        jdbc.update("update daily_summary set is_deleted = true where id = ?", old.getId());
        DailySummaryEntity fresh = dailySummaries.summary(owner, DAY, "új összefoglaló");

        writer.writeSummary(fresh);

        suppressed(owner, "daily_summary", old.getId());
        active(owner, "daily_summary", fresh.getId(), "új összefoglaló");
        assertThat(legacyRows()).as("the replaced day leaves the legacy table too, and nothing new enters it").isZero();
        assertThat(embedding.documents).hasValue(2);
    }

    @Test
    void testRetireDailySummary_shouldSuppressTheDay_inBothStores() {
        UUID owner = users.createUser().getId();
        DailySummaryEntity summary = dailySummaries.summary(owner, DAY, "egy nap");
        writer.writeSummary(summary);
        legacy.embedding(owner, "daily_summary", summary.getId(), "egy nap", DAY, MemoryEmbeddingPopulator.axisVector(2));

        writer.retireDailySummary(owner, DAY);

        suppressed(owner, "daily_summary", summary.getId());
        assertThat(legacyRows()).isZero();
    }

    // ── weekly / monthly summary ───────────────────────────────────────────────────────────────────────────────────

    @Test
    void testWritePeriodSummary_shouldWriteWeekAndMonth_andReembedOnlyAChangedText() {
        UUID owner = users.createUser().getId();
        PeriodSummaryEntity week = periodSummaries.periodSummary(owner, PeriodSummaryEntity.GRANULARITY_WEEK,
                LocalDate.of(2026, 6, 15));
        PeriodSummaryEntity month = periodSummaries.periodSummary(owner, PeriodSummaryEntity.GRANULARITY_MONTH,
                LocalDate.of(2026, 6, 1));

        writer.writePeriodSummary(week);
        writer.writePeriodSummary(month);

        assertThat(active(owner, "weekly_summary", week.getId(), week.getSummaryText()).getOccurredOn())
                .isEqualTo(LocalDate.of(2026, 6, 15));
        active(owner, "monthly_summary", month.getId(), month.getSummaryText());
        assertThat(embedding.documents).hasValue(2);

        writer.writePeriodSummary(week); // the nightly job offers every period of its window again
        assertThat(embedding.documents).as("unchanged: no provider call").hasValue(2);

        week.setSummaryText("átírt heti szöveg");
        writer.writePeriodSummary(week);

        active(owner, "weekly_summary", week.getId(), "átírt heti szöveg");
        assertThat(embedding.documents).hasValue(3);
        assertThat(legacyRows()).isZero();
    }

    // ── journal, gratitude, decision, reflection ───────────────────────────────────────────────────────────────────

    @Test
    void testJournal_shouldBeWritten_editedInPlace_deleted_andRevived() {
        UUID owner = users.createUser().getId();
        JournalEntryEntity entry = journal.createEntry(owner, DAY, "Eredeti szöveg.", JournalEntryEntity.SOURCE_QUICKINPUT);

        writer.writeJournal(entry);
        UUID itemId = active(owner, "journal_entry", entry.getId(), "Eredeti szöveg.").getId();

        entry.setText("Javított szöveg.");
        writer.writeJournal(entry);
        assertThat(active(owner, "journal_entry", entry.getId(), "Javított szöveg.").getId())
                .as("an edit refreshes the same memory").isEqualTo(itemId);
        assertThat(embedding.documents).hasValue(2);

        writer.deleteJournalEmbedding(entry.getId());
        suppressed(owner, "journal_entry", entry.getId());

        writer.writeJournal(entry);
        assertThat(active(owner, "journal_entry", entry.getId(), "Javított szöveg.").getId()).isEqualTo(itemId);
        assertThat(embedding.documents).as("the revived memory needs its vector again").hasValue(3);
        assertThat(legacyRows()).isZero();
    }

    @Test
    void testDelete_shouldDoNothing_whenTheSourceWasNeverWritten() {
        writer.deleteJournalEmbedding(UUID.randomUUID());
        writer.deleteGratitudeEmbedding(UUID.randomUUID());
        writer.deleteNoteEmbedding(NarrativeNoteSource.CHECKIN_NOTE, UUID.randomUUID());

        assertThat(items.findAll()).isEmpty();
        assertThat(legacyRows()).isZero();
    }

    @Test
    void testDelete_shouldAlsoRemoveARowWrittenBeforeTheSwitch() {
        UUID owner = users.createUser().getId();
        JournalEntryEntity entry = journal.createEntry(owner, DAY, "Régi bejegyzés.", JournalEntryEntity.SOURCE_QUICKINPUT);
        writer.writeJournal(entry);
        legacy.embedding(owner, "journal_entry", entry.getId(), "Régi bejegyzés.", DAY, MemoryEmbeddingPopulator.axisVector(4));

        writer.deleteJournalEmbedding(entry.getId());

        suppressed(owner, "journal_entry", entry.getId());
        assertThat(legacyRows()).as("a removal covers both stores while the table exists").isZero();
    }

    @Test
    void testGratitude_shouldBeWritten_andDeleted() {
        UUID owner = users.createUser().getId();
        GratitudeEntryEntity entry = journal.createGratitude(owner, DAY, "Hálás vagyok a napsütésért.", null);

        writer.writeGratitude(entry);
        active(owner, "gratitude", entry.getId(), "Hálás vagyok a napsütésért.");
        assertThat(embedding.documents).hasValue(1);

        writer.deleteGratitudeEmbedding(entry.getId());
        suppressed(owner, "gratitude", entry.getId());
        assertThat(legacyRows()).isZero();
    }

    @Test
    void testDecision_shouldBeWritten_andReembeddedWithItsOutcome() {
        UUID owner = users.createUser().getId();
        DecisionEntryEntity decision = journal.createDecision(owner, DAY, "Reggel edzek, nem este.", DAY.plusDays(30), "ctx");

        writer.writeDecision(decision);
        active(owner, "decision", decision.getId(), "Reggel edzek, nem este.");

        decision.setOutcomeRating((short) 4);
        decision.setOutcomeText("Bevált.");
        writer.writeDecision(decision);

        active(owner, "decision", decision.getId(), "Reggel edzek, nem este.\n\nKimenet (4/5): Bevált.");
        assertThat(embedding.documents).hasValue(2);
        assertThat(legacyRows()).isZero();
    }

    @Test
    void testReflection_shouldBeWritten_clearedWhenBlank_andRevived() {
        UUID owner = users.createUser().getId();
        RitualDayEntity day = rituals.openDay(owner, DAY, "Jó este volt.");

        writer.writeReflection(day);
        active(owner, "reflection", day.getId(), "Jó este volt.");

        day.setReflectionText("  ");
        writer.writeReflection(day);
        suppressed(owner, "reflection", day.getId());

        day.setReflectionText("Mégis írok valamit.");
        writer.writeReflection(day);
        active(owner, "reflection", day.getId(), "Mégis írok valamit.");
        assertThat(embedding.documents).hasValue(2);
        assertThat(legacyRows()).isZero();
    }

    // ── notes: check-in note, activity note, character reply ───────────────────────────────────────────────────────

    @Test
    void testSyncNote_shouldChargeOnlyAChange_forEveryNoteKind() {
        UUID owner = users.createUser().getId();
        for (String kind : List.of(NarrativeNoteSource.CHECKIN_NOTE, MemoryEmbeddingEntity.KIND_ACTIVITY_NOTE,
                MemoryEmbeddingEntity.KIND_CHARACTER_REPLY)) {
            embedding.documents.set(0);
            UUID noteId = UUID.randomUUID();

            assertThat(writer.syncNote(kind, new Note(noteId, owner, "Hosszabb megjegyzés a napról.", DAY)))
                    .as(kind + ": first write").isTrue();
            active(owner, kind, noteId, "Hosszabb megjegyzés a napról.");
            assertThat(writer.syncNote(kind, new Note(noteId, owner, "Hosszabb megjegyzés a napról.", DAY)))
                    .as(kind + ": unchanged").isFalse();
            assertThat(writer.syncNote(kind, new Note(noteId, owner, "Átírt megjegyzés a napról.", DAY)))
                    .as(kind + ": edited").isTrue();
            active(owner, kind, noteId, "Átírt megjegyzés a napról.");
            assertThat(embedding.documents).as(kind + ": one call per change").hasValue(2);
            assertThat(writer.storedNoteContent(owner, kind)).containsEntry(noteId, "Átírt megjegyzés a napról.");

            writer.deleteNoteEmbedding(kind, noteId);
            suppressed(owner, kind, noteId);
            assertThat(writer.storedNoteContent(owner, kind)).as(kind + ": a reaped note is not stored").isEmpty();
        }
        assertThat(legacyRows()).isZero();
    }

    @Test
    void testSyncNote_shouldNotChargeANoteTheOwnerForgot() {
        UUID owner = users.createUser().getId();
        UUID noteId = UUID.randomUUID();
        Note note = new Note(noteId, owner, "Ezt felejtsd el.", DAY);
        writer.syncNote(NarrativeNoteSource.CHECKIN_NOTE, note);
        jdbc.update("update memory_item set state = 'suppressed',"
                + " provenance = jsonb_set(provenance, '{suppressionReason}', '\"user\"') where source_id = ?", noteId);
        jdbc.update("delete from memory_vector where memory_item_id in (select id from memory_item where source_id = ?)",
                noteId);
        embedding.documents.set(0);

        assertThat(writer.syncNote(NarrativeNoteSource.CHECKIN_NOTE, note)).isFalse();

        suppressed(owner, NarrativeNoteSource.CHECKIN_NOTE, noteId);
        assertThat(embedding.documents).hasValue(0);
    }

    /** The nightly sweep is the only writer of the note kinds: it must find what is missing, changed or gone in the
     *  memory store itself, and a night on which nothing changed must cost nothing. */
    @Test
    void testNoteCatchUp_shouldWriteWhatIsMissing_chargeOnlyAChange_andReapADeletedNote() {
        UUID owner = users.createUser().getId();
        LocalDate yesterday = LocalDate.now().minusDays(1);
        String morning = "Reggel nehezen indult a nap, de a séta után sokkal nyugodtabb lettem, és ez estig kitartott.";
        String evening = "Este végre leültem és átgondoltam a hetet, sokkal nyugodtabb voltam, mint általában szoktam.";
        CheckInEntity first = checkIns.createCheckIn(owner, yesterday, "08:00", 3, 4, morning);
        CheckInEntity second = checkIns.createCheckIn(owner, yesterday, "18:00", 3, 4, evening);

        assertThat(catchUp.run(owner, yesterday)).isEqualTo(2);
        active(owner, NarrativeNoteSource.CHECKIN_NOTE, first.getId(), morning);
        active(owner, NarrativeNoteSource.CHECKIN_NOTE, second.getId(), evening);
        assertThat(embedding.documents).hasValue(2);

        assertThat(catchUp.run(owner, yesterday)).as("nothing changed").isZero();
        assertThat(embedding.documents).hasValue(2);

        String rewritten = morning + " Ezt holnap is megismétlem, mert jót tett.";
        first.setNote(rewritten);
        checkInRepository.saveAndFlush(first);
        checkInRepository.delete(second); // @SQLDelete → soft delete

        assertThat(catchUp.run(owner, yesterday)).as("one note changed").isEqualTo(1);
        active(owner, NarrativeNoteSource.CHECKIN_NOTE, first.getId(), rewritten);
        suppressed(owner, NarrativeNoteSource.CHECKIN_NOTE, second.getId());
        assertThat(embedding.documents).hasValue(3);
        assertThat(legacyRows()).isZero();
    }

    @Test
    void testLongSource_shouldBeStoredInChunks_withOneCallPerChunk() {
        UUID owner = users.createUser().getId();
        String text = "szó ".repeat(900).trim(); // 3 599 characters: more than one chunk
        JournalEntryEntity entry = journal.createEntry(owner, DAY, text, JournalEntryEntity.SOURCE_QUICKINPUT);

        writer.writeJournal(entry);

        List<MemoryItemEntity> chunks = items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(
                owner, "journal_entry", entry.getId());
        assertThat(chunks).hasSizeGreaterThan(1);
        assertThat(String.join("", chunks.stream().map(MemoryItemEntity::getContent).toList())).isEqualTo(text);
        assertThat(embedding.documents).hasValue(chunks.size());
        assertThat(legacyRows()).isZero();
    }

    /** Review finding: with two stores the legacy row's unique key put two saves of one NEW source in order. With one
     *  store there is no row to lock yet, so without the per-source lock the second save fails on the item's unique
     *  key and its text is dropped until the nightly repair. */
    @Test
    void testTwoSavesOfOneNewSource_shouldBothLand_inOrder_notCollide() throws Exception {
        UUID owner = users.createUser().getId();
        var pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            for (int round = 0; round < 12; round++) {
                UUID sourceId = UUID.randomUUID();
                var start = new java.util.concurrent.CountDownLatch(1);
                List<java.util.concurrent.Future<?>> saves = new java.util.ArrayList<>();
                for (String text : List.of("első mentés " + round, "második mentés " + round)) {
                    saves.add(pool.submit(() -> {
                        start.await();
                        return projection.upsert(new io.mrkuhne.mezo.feature.companion.memory.service
                                .MemoryProjectionWriter.ProjectionCommand(owner, "journal_entry", sourceId, null, text,
                                DAY, List.of(), List.of(), 0.5,
                                io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope.empty()), null);
                    }));
                }
                start.countDown();
                for (var save : saves) {
                    save.get(20, java.util.concurrent.TimeUnit.SECONDS); // a collision would surface here
                }
                List<MemoryItemEntity> stored = items.findByCreatedByAndSourceKindAndSourceIdOrderByChunkIndex(
                        owner, "journal_entry", sourceId);
                assertThat(stored).hasSize(1);
                assertThat(stored.getFirst().getContent()).isIn("első mentés " + round, "második mentés " + round);
                active(owner, "journal_entry", sourceId, stored.getFirst().getContent());
            }
        } finally {
            pool.shutdownNow();
        }
    }

    // ── what goes wrong around a write (Atlas 5.3) ─────────────────────────────────────────────────────────────────

    @Test
    void testJournalListener_shouldLeaveNothingRecallable_whenTheEntryIsDeletedWhileItIsBeingEmbedded() {
        UUID owner = users.createUser().getId();
        JournalEntryEntity entry = journal.createEntry(owner, DAY, "Hosszú séta a tónál.", JournalEntryEntity.SOURCE_QUICKINPUT);
        embedding.meanwhile = () -> jdbc.update("update journal_entry set is_deleted = true where id = ?", entry.getId());

        journalListener.onJournalEntrySaved(new io.mrkuhne.mezo.feature.journal.service.JournalEntrySavedEvent(entry.getId()));

        org.awaitility.Awaitility.await().atMost(java.time.Duration.ofSeconds(15))
                .ignoreException(java.util.NoSuchElementException.class) // the listener writes on another thread
                .untilAsserted(() -> suppressed(owner, "journal_entry", entry.getId()));
    }

    @Test
    void testProviderOutage_shouldBeHealedByTheNightlyRepair() {
        UUID owner = users.createUser().getId();
        JournalEntryEntity entry = journal.createEntry(owner, DAY, "Este korán lefeküdtem.", JournalEntryEntity.SOURCE_QUICKINPUT);
        embedding.meanwhile = () -> {
            throw new org.springframework.web.client.ResourceAccessException("provider down");
        };
        writer.writeJournal(entry); // the outage is logged, the save itself is not lost
        assertThat(vectors.findAll()).filteredOn(v -> MemoryVectorEntity.STATUS_READY.equals(v.getStatus())).isEmpty();

        embedding.meanwhile = () -> { };
        repair.repair(owner, LocalDate.now(), 200);

        active(owner, "journal_entry", entry.getId(), "Este korán lefeküdtem.");
    }

    @Test
    void testForgetDuringAWrite_shouldNotStayInTheStore() {
        UUID owner = users.createUser().getId();
        AiMessageEntity assistant = turn(owner, "a titkos tervem a hajóút", "értem");
        embedding.meanwhile = () -> jdbc.update("update ai_message set extraction_blocked = true where created_by = ?"
                + " and role = 'user'", owner);

        writer.embedTurnByMessageId(assistant.getId());
        embedding.meanwhile = () -> { };
        repair.suppressOrphans(owner, 200); // the forget's own step; it runs after the write that was in flight

        suppressed(owner, "chat_turn", assistant.getId());
        repair.repair(owner, LocalDate.now().plusDays(1), 200);
        suppressed(owner, "chat_turn", assistant.getId());
    }

    @Test
    void testActivityNoteAndCharacterReply_shouldBeWrittenFromTheirRealRows_andReapedWithThem() {
        UUID owner = users.createUser().getId();
        UUID activity = UUID.randomUUID();
        jdbc.update("insert into activity_log (id, created_by, occurred_on, text) values (?, ?, ?, ?)",
                activity, owner, DAY, "Két órát kertészkedtem a szomszéddal.");
        var reply = characterReplies.savedReply(owner, characterReplies.claim(owner), "Csak hétköznap edzek.");
        LocalDate through = LocalDate.now().plusDays(1);

        repair.repair(owner, through, 200);

        active(owner, "activity_note", activity, "Két órát kertészkedtem a szomszéddal.");
        active(owner, "character_reply", reply.getId(),
                io.mrkuhne.mezo.feature.character.service.CharacterReplyMemorySource.note(reply).text());
        int spent = embedding.documents.get();
        repair.repair(owner, through, 200);
        assertThat(embedding.documents).as("an unchanged night costs nothing").hasValue(spent);

        jdbc.update("update activity_log set is_deleted = true where id = ?", activity);
        jdbc.update("update character_reply set is_deleted = true where id = ?", reply.getId());
        repair.repair(owner, through, 200);
        suppressed(owner, "activity_note", activity);
        suppressed(owner, "character_reply", reply.getId());
    }

    /** The row goes by what happened to its SOURCE: this turn never had a memory item (its projection failed). */
    @Test
    void testNightlyRepair_shouldDropTheLegacyRowOfAForgottenTurnWithoutAMemory_andKeepALiveOne() {
        UUID owner = users.createUser().getId();
        AiMessageEntity kept = turn(owner, "k1", "v1");
        AiMessageEntity forgotten = turn(owner, "titok", "értem");
        jdbc.update("update ai_message set extraction_blocked = true where content = 'titok' and created_by = ?", owner);
        legacy.embedding(owner, "chat_turn", kept.getId(), "régi", DAY, MemoryEmbeddingPopulator.axisVector(1));
        legacy.embedding(owner, "chat_turn", forgotten.getId(), "titok", DAY, MemoryEmbeddingPopulator.axisVector(2));

        repair.repair(owner, LocalDate.now().plusDays(1), 200);

        assertThat(jdbc.queryForList("select ref_id from memory_embedding where created_by = ?", UUID.class, owner))
                .containsExactly(kept.getId());
    }

    // ── helpers ────────────────────────────────────────────────────────────────────────────────────────────────────

    private AiMessageEntity turn(UUID owner, String question, String answer) {
        AiConversationEntity conversation = conversations.conversation(owner);
        messages.message(conversation, AiMessageEntity.ROLE_USER, question);
        return messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, answer);
    }

    /** Live rows of the legacy table, whoever owns them (the database is reset before every test). */
    private int legacyRows() {
        return jdbc.queryForObject("select count(*) from memory_embedding where not is_deleted", Integer.class);
    }

    private MemoryItemEntity active(UUID owner, String kind, UUID sourceId, String content) {
        MemoryItemEntity item = items.findByCreatedByAndSourceKindAndSourceId(owner, kind, sourceId).orElseThrow();
        assertThat(item.getContent()).isEqualTo(content);
        assertThat(item.getState()).isEqualTo(MemoryItemEntity.STATE_ACTIVE);
        assertThat(vectors.findByCreatedByAndMemoryItemIdAndEmbeddingVersionAndStatusAndDeletedFalse(
                owner, item.getId(), SERVING, MemoryVectorEntity.STATUS_READY)).isPresent();
        return item;
    }

    private void suppressed(UUID owner, String kind, UUID sourceId) {
        MemoryItemEntity item = items.findByCreatedByAndSourceKindAndSourceId(owner, kind, sourceId).orElseThrow();
        assertThat(item.getState()).isEqualTo(MemoryItemEntity.STATE_SUPPRESSED);
        assertThat(vectors.findByCreatedByAndMemoryItemIdOrderByEmbeddingVersion(owner, item.getId())).isEmpty();
    }
}
