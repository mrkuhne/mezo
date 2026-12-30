package io.mrkuhne.mezo.feature.companion.memory.repository;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.context.DateWindow;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasSwitches;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.List;
import java.util.Random;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.485.50: with {@code bounded-word-search} the word search finds what it found before while its costly part
 * runs on a fixed number of memories.
 */
@Transactional
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.feature.companion.enabled=true")
class BoundedWordSearchIT extends AbstractIntegrationTest {

    private static final LocalDate AS_OF = LocalDate.of(2026, 9, 4);
    private static final String[] WORDS = {"futás", "alvás", "kerámia", "hegyi", "Boglárka", "vacsora", "könyv", "tenger",
            "futásról", "alváshiány", "kerámiakör", "hegymászás", "este", "reggel", "munka", "séta"};

    @Autowired private NamedParameterJdbcTemplate jdbc;
    @Autowired private DatabasePopulator users;
    @Autowired private MemoryItemPopulator memories;
    @Autowired private JournalPopulator journals;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;

    private final Random random = new Random(485_50);
    private LexicalMemoryQuery before;
    private LexicalMemoryQuery bounded;
    private UUID owner;

    @BeforeEach
    void setUp() {
        owner = users.populateUser("bounded-word-search@test.local");
        before = new LexicalMemoryQuery(jdbc, AtlasSwitches.only("fast-recall"));
        bounded = new LexicalMemoryQuery(jdbc, AtlasSwitches.only("fast-recall", "bounded-word-search"));
    }

    @Test
    void testSearch_shouldReturnTheSameHitsScoresAndOrder_whenFewerMemoriesShareAWordThanTheBound() {
        AiConversationEntity current = conversations.conversation(owner);
        for (int i = 0; i < LexicalMemoryQuery.SCORED_ROWS; i++) {
            String content = random.ints(4 + random.nextInt(30), 0, WORDS.length).mapToObj(w -> WORDS[w])
                    .collect(Collectors.joining(" "));
            boolean turn = i % 3 == 0;
            UUID source = turn ? messages.message(conversations.conversation(owner), "assistant", "OK").getId()
                    : UUID.randomUUID();
            if (i % 9 == 0) {
                source = messages.message(current, "assistant", "OK").getId();
            }
            memories.item(owner, turn ? "chat_turn" : "gratitude", source, content, AS_OF.minusDays(random.nextInt(12)));
        }
        int found = 0;
        for (String query : new String[] {"futás", "Mikor volt kerámia Boglárka vacsora?", "hegyi séta reggel a munka előtt",
                "Szerinted miért alszom rosszul, ha este sokáig tart a munka, és milyen volt a futás a tenger mellett?"}) {
            for (int limit : new int[] {1, 7, 60}) {
                for (UUID conversation : Arrays.asList(null, current.getId())) {
                    for (String kind : Arrays.asList(null, "gratitude", "chat_turn")) {
                        for (DateWindow window : Arrays.asList(null, new DateWindow(AS_OF.minusDays(5), AS_OF.minusDays(2), true))) {
                            var expected = before.search(owner, query, AS_OF, conversation, limit, kind, window);
                            assertThat(bounded.search(owner, query, AS_OF, conversation, limit, kind, window))
                                    .containsExactlyElementsOf(expected);
                            found += expected.size();
                        }
                    }
                }
            }
        }
        assertThat(found).isGreaterThan(500);
    }

    @Test
    void testSearch_shouldScoreABoundedNumber_andKeepTheBestMatchFirst_whenManyMemoriesShareAWord() {
        for (int i = 0; i < LexicalMemoryQuery.SCORED_ROWS * 2; i++) {
            memories.item(owner, "gratitude", UUID.randomUUID(), "vacsora valahol " + i, AS_OF);
        }
        UUID best = memories.item(owner, "gratitude", UUID.randomUUID(),
                "Boglárka és a kerámia után vacsora a tengernél", AS_OF.minusDays(300)).getId();

        String query = "kerámia Boglárka vacsora";
        // words with an ending only: second by score, but after every exact match, so the bound leaves it out
        UUID pastTheBound = memories.item(owner, "gratitude", UUID.randomUUID(), "kerámiával Boglárkával vacsoránál", AS_OF)
                .getId();
        int bound = LexicalMemoryQuery.SCORED_ROWS;

        assertThat(ids(before.search(owner, query, AS_OF, null, bound, null))).hasSize(bound).startsWith(best, pastTheBound);
        assertThat(ids(bounded.search(owner, query, AS_OF, null, bound, null))).hasSize(bound).startsWith(best)
                .doesNotContain(pastTheBound);
        // a caller that wants more than the bound gets as many as before
        assertThat(bounded.search(owner, query, AS_OF, null, 500, null)).hasSize(bound * 2 + 2)
                .containsExactlyElementsOf(before.search(owner, query, AS_OF, null, 500, null));
    }

    @Test
    void testSearch_shouldNotSpendTheBoundOnHiddenMemories() {
        for (int i = 0; i < LexicalMemoryQuery.SCORED_ROWS + 10; i++) {
            UUID entry = journals.createEntry(owner, AS_OF, "vacsora vacsora", "quickinput").getId();
            memories.item(owner, "journal_entry", entry, "vacsora vacsora", AS_OF);
            jdbc.getJdbcTemplate().update("update journal_entry set is_deleted = true where id = ?", entry);
        }
        // one ranks above the hidden ones (so the search over every memory never steps in), one below them
        UUID above = memories.item(owner, "gratitude", UUID.randomUUID(), "vacsora vacsora vacsora", AS_OF).getId();
        UUID below = memories.item(owner, "gratitude", UUID.randomUUID(), "vacsora egy hosszabb mondat végén",
                AS_OF.minusDays(200)).getId();

        assertThat(ids(bounded.search(owner, "vacsora", AS_OF, null, 60, null))).containsExactlyInAnyOrder(above, below);
    }

    @Test
    void testSearch_shouldFindTheWordWithAnEnding_besideTheExactOnes() {
        UUID exact = memories.item(owner, "gratitude", UUID.randomUUID(), "futás a parkban", AS_OF).getId();
        UUID ending = memories.item(owner, "gratitude", UUID.randomUUID(), "sokat beszéltünk a futásról", AS_OF).getId();
        memories.item(owner, "gratitude", UUID.randomUUID(), "vacsora otthon", AS_OF);

        assertThat(ids(bounded.search(owner, "futás", AS_OF, null, 60, null))).containsExactly(exact, ending);
    }

    @Test
    void testSearch_shouldLookForSimilarWords_onlyWhenNoMemorySharesAWord() {
        UUID similar = memories.item(owner, "gratitude", UUID.randomUUID(), "Kerámiakör délután", AS_OF).getId();
        assertThat(ids(bounded.search(owner, "keramiakor", AS_OF, null, 60, null))).containsExactly(similar);
        assertThat(ids(bounded.search(owner, "keramiakorr", AS_OF, null, 60, null))).containsExactly(similar);

        UUID exact = memories.item(owner, "gratitude", UUID.randomUUID(), "a keramiakorr szó betűre", AS_OF).getId();
        assertThat(ids(bounded.search(owner, "keramiakorr", AS_OF, null, 60, null))).containsExactly(exact);
        assertThat(bounded.search(owner, "egészen más dolog", AS_OF, null, 60, null)).isEmpty();
    }

    private static List<UUID> ids(List<LexicalMemoryQuery.Hit> hits) {
        return hits.stream().map(LexicalMemoryQuery.Hit::itemId).toList();
    }
}
