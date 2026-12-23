package io.mrkuhne.mezo.feature.companion.memory.service;

import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContext;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** Atlas 4.2, both switches on: the period, the tense, the topic and the open areas of a question, over a real store. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.change-history=true",
    "mezo.companion.atlas.query-intent=true",
    "mezo.companion.atlas.sensitivity-gate=true"
})
class RecallScopeIT extends AbstractIntegrationTest {

    /** A Wednesday. */
    private static final LocalDate TODAY = LocalDate.of(2026, 12, 23);
    private static final String VERSION = "gemini-embedding-001-768-v1";
    private static final String NEAR = " [fake-embed:0 1]";

    @Autowired private MemoryContextService service;
    @Autowired private DatabasePopulator users;
    @Autowired private MemoryItemPopulator items;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private PersonPopulator persons;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private LearnedFactPopulator learnedFacts;
    @Autowired private JdbcTemplate jdbc;

    private UUID owner;

    @BeforeEach
    void owner() {
        owner = users.populateUser("recall-scope-" + UUID.randomUUID() + "@test.local");
    }

    // ---- period --------------------------------------------------------------------------------------------------

    @Test
    void testRetrieve_shouldReturnOnlyThatWeek_whenThePeriodIsExplicit_evenIfTheWordsMatchOtherWeeksBetter() {
        for (int day = 14; day <= 17; day++) {
            item("Nap " + day + ": gombaleves és sétálás", LocalDate.of(2026, 12, day), 7);
        }
        item("Szeptemberben lecsót ettem", LocalDate.of(2026, 9, 10), 1);

        assertThat(dates(ask("Mit ettem múlt héten?" + NEAR))).isNotEmpty().allSatisfy(date ->
                assertThat(date).isBetween(LocalDate.of(2026, 12, 13), LocalDate.of(2026, 12, 21)));
    }

    @Test
    void testRetrieve_shouldLookOutsideThePeriodToo_whenItHoldsFewerThanThreeMemories() {
        item("Hétfőn sakkoztam", LocalDate.of(2026, 12, 14), 7);
        item("Októberben sakkversenyen jártam", LocalDate.of(2026, 10, 3), 1);

        assertThat(dates(ask("Mikor sakkoztam múlt héten?" + NEAR)))
                .containsExactly(LocalDate.of(2026, 12, 14), LocalDate.of(2026, 10, 3));
    }

    @Test
    void testRetrieve_shouldOnlyRank_whenThePeriodIsVague() {
        for (int day = 18; day <= 22; day++) {
            item("Bejegyzés " + day + " a kertről", LocalDate.of(2026, 12, day), 1);
        }
        item("Régi bejegyzés a kertről", LocalDate.of(2026, 3, 3), 1);

        assertThat(dates(ask("Mi a helyzet mostanában a kerttel?" + NEAR))).contains(LocalDate.of(2026, 3, 3));
    }

    // ---- tense ---------------------------------------------------------------------------------------------------

    @Test
    void testRetrieve_shouldRankTheReplacedTurnLastAndLabelIt_whenTheQuestionIsAboutNow() {
        UUID turn = turnOfAReplacedFact();
        item("Könyvtárban olvastam", LocalDate.of(2026, 12, 2), 1);

        MemoryContext now = ask("Hol szoktam olvasni?" + NEAR);

        assertThat(now.items()).hasSizeGreaterThan(1);
        assertThat(now.items().getLast().sourceId()).isEqualTo(turn);
        assertThat(now.items().getLast().indicator()).contains("akkor igaz volt");
    }

    @Test
    void testRetrieve_shouldBringTheEarlierVersion_whenTheQuestionIsAboutThePast() {
        turnOfAReplacedFact();

        MemoryContext past = ask("Hol szoktam korábban olvasni?" + NEAR);

        assertThat(past.items()).anySatisfy(item -> {
            assertThat(item.content()).startsWith("Olvasni a kávézóba jár").contains("ekkor volt érvényes");
            assertThat(item.indicator()).contains("akkor igaz volt");
        });
        assertThat(ask("Hol szoktam olvasni?" + NEAR).items())
                .noneMatch(item -> item.content().startsWith("Olvasni a kávézóba jár"));
    }

    // ---- the gate ------------------------------------------------------------------------------------------------

    @Test
    void testRetrieve_shouldLeaveASensitiveMemoryOut_untilTheOwnerOpensItsArea() {
        item("Összevesztem a feleségemmel a nyaralás miatt", TODAY.minusDays(5), 1);
        item("Vasárnap templomban voltam", TODAY.minusDays(4), 1);
        item("Porckorongsérvem van, óvatosan emelek", TODAY.minusDays(3), 1);
        item("Új polcot szereltem fel", TODAY.minusDays(2), 1);

        assertThat(texts(ask("Milyen lámpát vegyek?" + NEAR))).containsExactly("Új polcot szereltem fel");
        assertThat(texts(ask("Mit eddzek holnap?" + NEAR)))
                .contains("Porckorongsérvem van, óvatosan emelek").noneMatch(t -> t.contains("feleségem"));
        assertThat(texts(ask("Mit vegyek a feleségemnek?" + NEAR)))
                .anyMatch(t -> t.contains("Összevesztem")).noneMatch(t -> t.contains("templom"));
        assertThat(texts(ask("Mit mondtam a vallásról?" + NEAR))).anyMatch(t -> t.contains("templom"));
    }

    @Test
    void testRetrieve_shouldObeyTheStoredLabel_whenTheWordsShowNothing() {
        MemoryItemEntity item = item("Marcika megint nem jött el", TODAY.minusDays(3), 1);
        jdbc.update("update memory_item set sensitivity = 'relationship' where id = ?", item.getId());
        persons.createPerson(owner, "Marcell");

        assertThat(ask("Milyen lámpát vegyek?" + NEAR).items()).isEmpty();
        assertThat(ask("Mi van Marcikával?" + NEAR).items()).hasSize(1);
    }

    @Test
    void testRetrieve_shouldKeepTheAreaOpen_forTheRestOfTheConversation() {
        item("Összevesztem a feleségemmel a nyaralás miatt", TODAY.minusDays(5), 1);
        AiConversationEntity conversation = conversations.conversation(owner);
        assertThat(ask("És mit javasolsz?" + NEAR, conversation.getId()).items()).isEmpty();

        messages.message(conversation, "user", "Rosszban vagyok a feleségemmel.");

        assertThat(ask("És mit javasolsz?" + NEAR, conversation.getId()).items()).hasSize(1);
    }

    @Test
    void testRetrieve_shouldDropOnlyTheClosedSentence_whenTheMemoryIsADaysSummary() {
        items.vector(items.item(owner, "daily_summary", UUID.randomUUID(),
                "Futott öt kilométert. Este összeveszett a feleségével.", TODAY.minusDays(2)), VERSION, axisVector(1));

        assertThat(texts(ask("Milyen lámpát vegyek?" + NEAR))).containsExactly("Futott öt kilométert.");
    }

    @Test
    void testRetrieve_shouldNeverCarryARelationshipOrSpecialMemory_whenAtlasStartsTheMessage() {
        item("Összevesztem a feleségemmel a nyaralás miatt", TODAY.minusDays(5), 1);
        item("Vasárnap templomban voltam", TODAY.minusDays(4), 1);
        item("Porckorongsérvem van, óvatosan emelek", TODAY.minusDays(3), 1);

        // the generator's own query names all of it: it is Atlas's text, it opens nothing
        String query = "feleség templom porckorong" + NEAR;
        for (ConsumerPolicy policy : List.of(ConsumerPolicy.MORNING_BRIEFING, ConsumerPolicy.PREDICTION_EVIDENCE)) {
            assertThat(texts(ask(query, policy, null))).as(policy.name())
                    .containsExactly("Porckorongsérvem van, óvatosan emelek");
        }
        assertThat(texts(ask(query, ConsumerPolicy.WEEKLY_MEMOIR, null))).hasSize(3);
    }

    // ---- fixtures ------------------------------------------------------------------------------------------------

    /** „Kávézóban olvasok” was learned from a chat turn, then replaced: the turn is still in the memory. */
    private UUID turnOfAReplacedFact() {
        AiConversationEntity old = conversations.conversation(owner);
        UUID said = messages.message(old, "user", "A kávézóba járok olvasni.").getId();
        UUID reply = messages.message(old, "assistant", "Megjegyeztem.").getId();
        jdbc.update("update ai_message set created_at = ? where id = ?",
                java.sql.Timestamp.from(Instant.parse("2026-05-02T10:00:00Z")), said);
        jdbc.update("update ai_message set created_at = ? where id = ?",
                java.sql.Timestamp.from(Instant.parse("2026-05-02T10:01:00Z")), reply);
        KnowledgeFactEntity now = facts.fact(owner, "Olvasni a könyvtárba jár", "life", 1);
        KnowledgeFactEntity before = facts.fact(owner, "Olvasni a kávézóba jár", "life", 1, false, "chat");
        before.setValidFrom(LocalDate.of(2026, 5, 2));
        before.setValidTo(LocalDate.of(2026, 8, 1));
        before.setSupersededBy(now.getId());
        before.setMutedReason(KnowledgeFactEntity.MUTED_SUPERSEDED);
        before.setMutedAt(Instant.parse("2026-08-01T10:00:00Z"));
        factRepository.saveAndFlush(before);
        LearnedFactEntity learned = learnedFacts.candidate(owner, "Olvasni a kávézóba jár", said);
        jdbc.update("update learned_fact set user_decision = 'accept', promoted_fact_id = ? where id = ?",
                before.getId(), learned.getId());
        items.vector(items.item(owner, "chat_turn", reply, "Felhasználó: A kávézóba járok olvasni.",
                LocalDate.of(2026, 5, 2)), VERSION, axisVector(1));
        return reply;
    }

    private MemoryItemEntity item(String text, LocalDate on, int axis) {
        MemoryItemEntity item = items.item(owner, "journal_entry", UUID.randomUUID(), text, on);
        items.vector(item, VERSION, axisVector(axis));
        return item;
    }

    private MemoryContext ask(String question) {
        return ask(question, (UUID) null);
    }

    private MemoryContext ask(String question, UUID conversation) {
        return ask(question, ConsumerPolicy.CHAT_AMBIENT, conversation);
    }

    private MemoryContext ask(String question, ConsumerPolicy policy, UUID conversation) {
        return service.retrieve(new MemoryRequest(owner, policy, question, List.of(), TODAY, 2000, conversation, false));
    }

    private static List<LocalDate> dates(MemoryContext context) {
        return context.items().stream().map(item -> item.occurredOn()).toList();
    }

    private static List<String> texts(MemoryContext context) {
        return context.items().stream().map(item -> item.content()).toList();
    }
}
