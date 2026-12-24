package io.mrkuhne.mezo.feature.companion.memory.repository;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.context.DateWindow;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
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
 * Atlas 4.4 (mezo-r36n9.485.15): the rank-first search returns exactly the rows of the old one, in the same order — over
 * a generated index where every second memory's source is hidden (deleted, forgotten, paused, emptied) and many tie.
 */
@Transactional
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.feature.companion.enabled=true")
class FastRecallSameResultsIT extends AbstractIntegrationTest {

    private static final LocalDate AS_OF = LocalDate.of(2026, 9, 4);
    private static final String VERSION = "gemini-embedding-001-768-v1";
    private static final String[] WORDS = {"futás", "alvás", "kerámia", "hegyi", "Boglárka", "vacsora", "könyv", "tenger"};

    @Autowired private NamedParameterJdbcTemplate jdbc;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private MemoryItemPopulator memories;
    @Autowired private JournalPopulator journals;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private PausePopulator pauses;

    private final Random random = new Random(485_15);
    private final List<UUID> hidden = new ArrayList<>();
    private UUID owner;
    private AiConversationEntity current;

    @BeforeEach
    void index() {
        owner = databasePopulator.populateUser("fast-recall@test.local");
        UUID other = databasePopulator.populateUser("fast-recall-other@test.local");
        current = conversations.conversation(owner);
        for (int i = 0; i < 160; i++) {
            LocalDate day = AS_OF.minusDays(random.nextInt(12));
            String content = i % 23 == 7 ? "teljesen más" : words();
            switch (i % 4) {
                case 0 -> journal(i, day, content);
                case 1 -> turn(i, day, content, i % 3 == 0 ? current : conversations.conversation(owner));
                case 2 -> index(owner, "monthly_summary", UUID.randomUUID(), content, day);
                default -> index(i % 8 == 3 ? other : owner, "gratitude", UUID.randomUUID(), content, day);
            }
        }
        // a paused stretch: what was written in it is hidden, although its projection exists
        AiConversationEntity paused = conversations.conversation(owner);
        AiMessageEntity asked = messages.message(paused, "user", "futás a szünetben");
        AiMessageEntity answer = messages.message(paused, "assistant", "OK");
        Instant long_ago = Instant.parse("2026-05-01T10:00:00Z");
        jdbc.getJdbcTemplate().update("update ai_message set created_at = ?::timestamptz where id in (?, ?)",
                long_ago.toString(), asked.getId(), answer.getId());
        pauses.closed(owner, long_ago.minusSeconds(600), long_ago.plusSeconds(600));
        hidden.add(index(owner, "chat_turn", answer.getId(), "futás alvás", AS_OF));
    }

    @Test
    void testNearest_shouldReturnTheSameRowsInTheSameOrder_whenRankedFirst() {
        DenseMemoryQuery old = new DenseMemoryQuery(jdbc, atlas(false));
        DenseMemoryQuery fast = new DenseMemoryQuery(jdbc, atlas(true));
        int found = 0;
        for (int limit : new int[] {1, 7, 30, 500}) {
            for (UUID conversation : Arrays.asList(null, current.getId())) {
                for (String kind : Arrays.asList(null, "journal_entry", "chat_turn")) {
                    for (DateWindow window : Arrays.asList(null, new DateWindow(AS_OF.minusDays(5), AS_OF.minusDays(2), true))) {
                        String vector = literal(vector());
                        var expected = old.nearest(owner, vector, VERSION, AS_OF, conversation, limit, kind, window);
                        assertThat(fast.nearest(owner, vector, VERSION, AS_OF, conversation, limit, kind, window))
                                .containsExactlyElementsOf(expected)
                                .noneMatch(hit -> hidden.contains(hit.itemId()));
                        found += expected.size();
                    }
                }
            }
        }
        assertThat(found).isGreaterThan(500);
    }

    @Test
    void testSearch_shouldReturnTheSameRowsInTheSameOrder_whenRankedFirst() {
        LexicalMemoryQuery old = new LexicalMemoryQuery(jdbc, atlas(false));
        LexicalMemoryQuery fast = new LexicalMemoryQuery(jdbc, atlas(true));
        int found = 0;
        for (String query : new String[] {"futás", "Mikor volt kerámia Boglárka vacsora?", "alvas", "nincsilyenszó"}) {
            for (int limit : new int[] {1, 7, 500}) {
                for (UUID conversation : Arrays.asList(null, current.getId())) {
                    for (String kind : Arrays.asList(null, "journal_entry", "chat_turn")) {
                        for (DateWindow window : Arrays.asList(null, new DateWindow(AS_OF.minusDays(5), AS_OF.minusDays(2), true))) {
                            var expected = old.search(owner, query, AS_OF, conversation, limit, kind, window);
                            assertThat(fast.search(owner, query, AS_OF, conversation, limit, kind, window))
                                    .containsExactlyElementsOf(expected)
                                    .noneMatch(hit -> hidden.contains(hit.itemId()));
                            found += expected.size();
                        }
                    }
                }
            }
        }
        assertThat(found).isGreaterThan(500);
    }

    private void journal(int i, LocalDate day, String content) {
        UUID entry = journals.createEntry(owner, day, content, "quickinput").getId();
        UUID item = index(owner, "journal_entry", entry, content, day);
        if (i % 8 == 0) {
            jdbc.getJdbcTemplate().update(i % 16 == 0 ? "update journal_entry set is_deleted = true where id = ?"
                    : "update journal_entry set text = ' ' where id = ?", entry);
            hidden.add(item);
        }
    }

    private void turn(int i, LocalDate day, String content, AiConversationEntity thread) {
        UUID asked = messages.message(thread, "user", content).getId();
        UUID answer = messages.message(thread, "assistant", "OK").getId();
        UUID item = index(owner, "chat_turn", answer, content, day);
        if (i % 8 == 1 && thread != current) {
            jdbc.getJdbcTemplate().update(i % 16 == 1 ? "update ai_message set extraction_blocked = true where id = ?"
                    : "update ai_message set is_deleted = true where id = ?", i % 16 == 1 ? asked : answer);
            hidden.add(item);
        }
    }

    private UUID index(UUID user, String kind, UUID source, String content, LocalDate day) {
        MemoryItemEntity item = memories.item(user, kind, source, content, day);
        memories.vector(item, VERSION, vector());
        return item.getId();
    }

    private String words() {
        return random.ints(3, 0, WORDS.length).mapToObj(i -> WORDS[i]).collect(Collectors.joining(" "));
    }

    /** One of five directions, so that many memories are equally far and the date and the id decide. */
    private float[] vector() {
        float[] vector = new float[768];
        int step = random.nextInt(5);
        vector[0] = (float) Math.cos(step * 0.3);
        vector[1] = (float) Math.sin(step * 0.3);
        return vector;
    }

    private static String literal(float[] vector) {
        return Arrays.toString(vector).replace(" ", "");
    }

    private static AtlasMemoryProperties atlas(boolean fastRecall) {
        return new AtlasMemoryProperties(false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, fastRecall, 0.88, 0.93, 0.80, AtlasMemoryProperties.UserModelBudget.DEFAULTS, AtlasMemoryProperties.SynthesisBudget.DEFAULTS,
                AtlasMemoryProperties.HistoryBudget.DEFAULTS, AtlasMemoryProperties.ContextLimits.DEFAULTS);
    }
}
