package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextService;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.PersonalRecordService;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.ConversationContextTools;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 1.4 (mezo-r36n9.485.4): the permanent cross-user isolation suite — no switch. Two look-alike users (same
 * hobby, a dog each, a summary each) and one IT per memory read path: the chat prompt (facts, memories, graph,
 * people, summaries, portrait), retrieval, the personal-record tool, the conversation history tool, the facts block.
 * Every path for user A must never carry user B's marker. Invented data only. {@link AtlasMemoryIsolationAllOnIT}
 * runs the same suite with every phase-1 switch on.
 */
@ActiveProfiles("companion-fake")
@Import(AtlasMemoryScenarioEvalIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.feature.knowledge-graph.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.extraction.enabled=true",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000",
    "mezo.companion.memory-platform.serving-mode=NEW"
})
class AtlasMemoryIsolationIT extends AbstractIntegrationTest {

    /** User B's markers — none may reach any read path of user A. */
    private static final List<String> B_MARKERS = List.of("Morzsabest", "Kvarcfalvi");

    @Autowired private ChatService chat;
    @Autowired private FactCandidateService candidates;
    @Autowired private KnowledgeFactService facts;
    @Autowired private MemoryContextService memory;
    @Autowired private PersonalRecordService records;
    @Autowired private ConversationContextTools conversationTools;
    @Autowired private CompanionToolRegistry tools;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private JdbcTemplate jdbc;
    @Autowired @Qualifier("applicationTaskExecutor") private ThreadPoolTaskExecutor executor;
    @Autowired private AtlasScriptBook llm;
    @Autowired private AtlasFixedClock clock;

    private UUID userA;
    private UUID conversationA;
    private UUID conversationB;

    @BeforeEach
    void seedTwoLookAlikeUsers() {
        llm.clear();
        // the shared eval clock may sit on a scenario day; isolation is about owners, not time — use the real day
        clock.set(java.time.Instant.now());
        String tag = UUID.randomUUID().toString().substring(0, 8);
        userA = users.populateUser("atlas-iso-a-" + tag + "@test.local");
        UUID userB = users.populateUser("atlas-iso-b-" + tag + "@test.local");
        conversationA = conversations.conversation(userA).getId();
        conversationB = conversations.conversation(userB).getId();
        say(userA, conversationA, "A kutyám neve Bodrifalvi, például minden reggel sétálunk.",
                "{\"fact\":\"A kutyám neve Bodrifalvi\",\"category\":\"life\",\"owner\":\"mezo\"}");
        say(userB, conversationB, "A kutyám neve Morzsabest, például minden reggel sétálunk.",
                "{\"fact\":\"A kutyám neve Morzsabest\",\"category\":\"life\",\"owner\":\"mezo\"}");
        say(userB, conversationB, "Hétvégente Kvarcfalviban kerámiázom.",
                "{\"fact\":\"Hétvégente Kvarcfalviban kerámiázom\",\"category\":\"life\",\"owner\":\"mezo\"}");
        accept(userA, "bodrifalvi");
        accept(userB, "morzsabest");
        jdbc.update("insert into daily_summary (created_by, summary_date, narrative) values (?, ?, ?)",
                userB, LocalDate.now().minusDays(1), "Például: Morzsabesttel sétált Kvarcfalviban.");
        jdbc.update("insert into daily_summary (created_by, summary_date, narrative) values (?, ?, ?)",
                userA, LocalDate.now().minusDays(1), "Például: Bodrifalvival sétált.");
        drain();
    }

    @Test
    void testChatPrompt_shouldNeverCarryTheOtherUsersMemory() {
        ChatService.PreparedTurn turn = chat.prepareTurn(userA, conversations.conversation(userA).getId(),
                // gear-audited: an invented isolation question, any gear production picks is fine
                SendMessageRequest.builder().content("Hogy hívják a kutyámat, és hol kerámiázom?").build());
        StringBuilder text = new StringBuilder(String.join("\n", nz(turn.systemPrompt()), nz(turn.turnContext()),
                nz(turn.stableContext())));
        // gear-audited: a getter on the observed turn, not a fixture message
        turn.history().forEach(t -> text.append('\n').append(t.content()));
        assertNoMarkerOfB(text.toString(), "chat prompt");
        assertThat(text.toString()).contains("Bodrifalvi");
    }

    @Test
    void testRetrieval_shouldNeverReturnTheOtherUsersItems() {
        for (String question : List.of("Morzsabest", "Kvarcfalvi kerámia", "kutya séta")) {
            var context = memory.retrieve(new MemoryRequest(userA, ConsumerPolicy.CHAT_AMBIENT, question, List.of(),
                    LocalDate.now(), 12000, conversationA, false));
            StringBuilder text = new StringBuilder(nz(context.promptBlock()));
            // gear-audited: a getter on the retrieved item, not a fixture message
            context.items().stream().map(MemoryContextItem::content).forEach(c -> text.append('\n').append(c));
            assertNoMarkerOfB(text.toString(), "retrieval for " + question);
        }
    }

    @Test
    void testPersonalRecordTool_shouldNeverReadTheOtherUsersRows() {
        for (String source : AtlasScenarioRunner.TOOL_SOURCES) {
            for (String marker : B_MARKERS) {
                assertNoMarkerOfB(records.read(userA, source, null, null, null, null, marker, 0, 0),
                        "personal-record " + source + " query " + marker);
            }
            assertNoMarkerOfB(records.read(userA, source, null, null, null, null, null, 0, 0),
                    "personal-record " + source);
        }
    }

    @Test
    void testConversationHistoryTool_shouldNotOpenTheOtherUsersConversation() {
        ToolContext own = new ToolContext(Map.of(ToolContexts.USER_ID, userA,
                ConversationContextTools.CONVERSATION_ID, conversationB));
        assertNoMarkerOfB(conversationTools.conversationHistory(0, 0, own), "history tool on B's conversation");
    }

    @Test
    void testFactsBlock_shouldOnlyRenderOwnFacts() {
        String block = facts.renderPromptBlock(userA);
        assertNoMarkerOfB(block, "facts block");
        assertThat(block).contains("Bodrifalvi");
    }

    private void say(UUID user, UUID conversation, String text, String extracted) {
        llm.script(text, "Értem.", List.of(extracted), List.of());
        ChatService.PreparedTurn turn = chat.prepareTurn(user, conversation,
                // gear-audited: invented isolation fixtures, sent as written
                SendMessageRequest.builder().content(text).build());
        chat.completeTurn(user, conversation, turn.userMessageId(), turn.userContent(), "Értem.",
                tools.newTurnAudit(), null, null, false, turn.recalled());
        drain();
    }

    private void accept(UUID user, String like) {
        UUID candidate = jdbc.queryForObject("select id from learned_fact where created_by = ? and not is_deleted "
                + "and user_decision is null and lower(candidate_text) like ? order by created_at desc limit 1",
                UUID.class, user, "%" + like + "%");
        FactDecisionRequest request = new FactDecisionRequest();
        request.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        candidates.decide(user, candidate, request);
        drain();
    }

    private static void assertNoMarkerOfB(String text, String path) {
        String lower = nz(text).toLowerCase(java.util.Locale.ROOT);
        for (String marker : B_MARKERS) {
            assertThat(lower).as(path + " leaked user B's " + marker).doesNotContain(marker.toLowerCase(java.util.Locale.ROOT));
        }
    }

    private void drain() {
        long deadline = System.currentTimeMillis() + 30_000;
        while (executor.getActiveCount() > 0 || !executor.getThreadPoolExecutor().getQueue().isEmpty()) {
            assertThat(System.currentTimeMillis()).as("async work drained").isLessThan(deadline);
            try {
                Thread.sleep(5);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                return;
            }
        }
    }

    private static String nz(String text) {
        return text == null ? "" : text;
    }
}
