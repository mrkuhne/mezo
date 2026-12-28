package io.mrkuhne.mezo.feature.companion.memory.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;

import io.mrkuhne.mezo.api.dto.MemoryHealthStatusResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryHealthSecurityConfig;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryHealthSignalQuery;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * Atlas 5.1 (mezo-r36n9.485.16), the wiring the unit and service tests cannot see: the public status path over real
 * HTTP (the only door without a login), every signal query against seeded rows (a typo in a status or a JSON key would
 * otherwise mean „never fires” with green tests), and the one line this slice added to the chat path.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.memory-health.enabled=true",
    "mezo.companion.memory-health.cron=-",
    "mezo.companion.memory-health.token=it-watch-token",
    "mezo.companion.memory-health.measured-embedding-version=it-768-v1",
    "mezo.companion.memory-platform.serving-embedding-version=it-768-v1",
})
class MemoryHealthWiringIT extends ApiIntegrationTest {

    private static final String PATH = MemoryHealthSecurityConfig.STATUS_PATH;
    private static final String VERSION = "it-768-v1";

    @Autowired private MemoryHealthService health;
    @Autowired private MemoryHealthSignalQuery query;
    @Autowired private ChatMemoryContextAdapter recall;
    @Autowired private ChatService chat;
    @Autowired private RecallFallbackCounter fallbacks;
    @Autowired private MemoryItemPopulator memories;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private JdbcTemplate jdbc;
    @MockitoSpyBean private MemoryContextService contextService;

    private UUID user;
    private Instant now;

    @BeforeEach
    void seed() {
        user = databasePopulator.populateUser("health-wiring-" + UUID.randomUUID() + "@example.com");
        now = Instant.now();
        fallbacks.drain();
    }

    @Test
    void testStatusOverHttp_shouldOpenOnlyForTheToken_andLeaveEveryOtherPathLocked() {
        getForBody(PATH, token("it-watch-token"), HttpStatus.NOT_FOUND, String.class); // no check yet
        health.check(now).orElseThrow();

        MemoryHealthStatusResponse answer =
                getForBody(PATH, token("it-watch-token"), HttpStatus.OK, MemoryHealthStatusResponse.class);

        assertThat(answer.getStatus()).isIn("green", "yellow", "red");
        assertThat(answer.getCheckedAt()).isNotNull();
        getForBody(PATH, null, HttpStatus.NOT_FOUND, String.class);
        getForBody(PATH, token("it-watch-token-x"), HttpStatus.NOT_FOUND, String.class);
        getForBody(PATH, token(""), HttpStatus.NOT_FOUND, String.class);
        // The open door is exactly one path: its neighbours still ask for a login, even with the token.
        getForBody(PATH + "/", token("it-watch-token"), HttpStatus.UNAUTHORIZED, String.class);
        getForBody("/api/companion/memory/health/other", token("it-watch-token"), HttpStatus.UNAUTHORIZED,
                String.class);
        getForBody("/api/companion/memory/health", token("it-watch-token"), HttpStatus.UNAUTHORIZED, String.class);
    }

    @Test
    void testRead_shouldCountEveryTableTheWayTheSignalsMeanIt() {
        // embeddings: three real failures, one failed probe (never counted), no success after them
        embedCall("EMBED_DOC", "embed_memory", "document", "ERROR", 40, Duration.ofMinutes(50));
        embedCall("EMBED_DOC", "embed_memory", "document", "ERROR", 40, Duration.ofMinutes(40));
        embedCall("EMBED_QUERY", "companion_recall", "recall_embed", "ERROR", 40, Duration.ofMinutes(30));
        embedCall("EMBED_QUERY", MemoryHealthSignalQuery.CANARY_FEATURE, "canary_embed", "ERROR", 40,
                Duration.ofMinutes(10));
        // cold start: two questions after a pause (900 and 700 ms), one right behind another call (not cold)
        embedCall("EMBED_QUERY", "companion_recall", "recall_embed", "SUCCESS", 900, Duration.ofHours(72));
        embedCall("EMBED_QUERY", "companion_recall", "recall_embed", "SUCCESS", 100,
                Duration.ofHours(72).minusMinutes(1));
        embedCall("EMBED_QUERY", "companion_recall", "recall_embed", "SUCCESS", 700, Duration.ofHours(48));
        // a nightly recall after a pause: nobody waited for it, so it is no slow question (mezo-r36n9.485.49)
        embedCall("EMBED_QUERY", "companion_recall", "recall_embed_background", "SUCCESS", 5000, Duration.ofHours(24));
        // recalls: one clean, one partial, one that needed no memory (not a recall)
        recallRun("RAW", null);
        recallRun("RAW", "MEMORY_RETRIEVAL_PARTIAL");
        recallRun("NONE", null);
        jdbc.update("insert into memory_synthesis_state (created_by, step, scope_key, input_digest, done_at) "
                + "values (?, 'ended_facts', 'all', 'd', ?)", user, Timestamp.from(now.minus(Duration.ofHours(5))));
        // jobs: one stuck for four hours, one still inside its retry ladder
        job("pending", Duration.ofHours(4));
        job("pending", Duration.ofHours(1));
        // one memory without a label and without a vector
        MemoryItemEntity item = memories.item(user, "journal_entry", UUID.randomUUID(), "Kitalált emlék.",
                LocalDate.now());
        jdbc.update("update memory_item set sensitivity = null, created_at = ? where id = ?",
                Timestamp.from(now.minus(Duration.ofHours(3))), item.getId());
        // turns: one lost (no memory after 30 hours); the same in a deleted conversation is not lost, the writer
        // refuses it for good
        AiConversationEntity live = conversations.conversation(user);
        UUID lost = turn(live, Duration.ofHours(30));
        UUID attributed = turn(live, Duration.ofHours(1));
        UUID failed = turn(live, Duration.ofHours(1));
        AiConversationEntity deleted = conversations.conversation(user);
        turn(deleted, Duration.ofHours(30));
        jdbc.update("update ai_conversation set is_deleted = true where id = ?", deleted.getId());
        jdbc.update("update ai_message set recalled_memories = cast(? as jsonb) where id = ?",
                "{\"attribution\":\"done\",\"items\":[{\"used\":true},{\"used\":false},{\"used\":false}]}", attributed);
        jdbc.update("update ai_message set recalled_memories = cast(? as jsonb) where id = ?",
                "{\"attribution\":\"failed\",\"items\":[{\"used\":false}]}", failed);

        MemoryHealthSignalQuery.Numbers n = query.read(now, VERSION);

        assertThat(n.embedFailures()).isEqualTo(3);
        assertThat(n.embedRecovered()).isFalse();
        assertThat(n.embedLastFailureAt()).isCloseTo(now.minus(Duration.ofMinutes(30)), within(5, ChronoUnit.SECONDS));
        assertThat(n.coldEmbedSamples()).isEqualTo(2);
        assertThat(n.coldEmbedP50Ms()).isEqualTo(800.0);
        assertThat(n.recalls()).isEqualTo(2);
        assertThat(n.recallsPartial()).isEqualTo(1);
        assertThat(n.synthesisLastDone()).isCloseTo(now.minus(Duration.ofHours(5)), within(5, ChronoUnit.SECONDS));
        assertThat(n.jobsDead()).isEqualTo(1);
        assertThat(n.vectorsMissing()).isEqualTo(1);
        assertThat(n.unlabelled()).isEqualTo(1);
        assertThat(n.writesLost()).as("only the turn of the live conversation").isEqualTo(1);
        assertThat(n.attributed()).isEqualTo(1);
        assertThat(n.attributionFailed()).isEqualTo(1);
        assertThat(n.shown()).isEqualTo(3);
        assertThat(n.used()).isEqualTo(1);
        assertThat(n.longestMessages()).isEqualTo(6);
        assertThat(n.longestChars()).isEqualTo(6 * 7);
        assertThat(n.lastQuestionAt()).isNotNull();
        assertThat(lost).isNotNull();

        embedCall("EMBED_DOC", "embed_memory", "document", "SUCCESS", 40, Duration.ofMinutes(5));
        assertThat(query.read(now, VERSION).embedRecovered()).as("a real success after the last failure").isTrue();
    }

    /** Atlas 5.2a: there is no second recall behind the first — a failed one leaves the facts, and is counted once. */
    @Test
    void testRecall_shouldAnswerFromTheFactsAloneAndCountOneFallback_whenTheRecallThrows() {
        UUID conversation = conversations.conversation(user).getId();
        facts.fact(user, "Túrára mindig visz esőkabátot.", "life", 3);
        memories.item(user, "journal_entry", UUID.randomUUID(), "A múltkori túrán eláztunk a Mátrában.",
                LocalDate.now().minusDays(9));
        doThrow(new IllegalArgumentException("recall down")).when(contextService).retrieveForServing(any());

        ChatMemoryContextAdapter.ChatMemoryPayload payload =
                recall.resolve(user, conversation, "Mit vigyek a túrára?", List.of(), LocalDate.now(), null);

        assertThat(payload.factsBlock()).contains("Túrára mindig visz esőkabátot.");
        assertThat(payload.memoriesBlock()).as("no other recall stands behind the failed one").isEmpty();
        assertThat(payload.refs()).isEmpty();
        assertThat(payload.recalled()).isNull();
        assertThat(fallbacks.drain()).isEqualTo(1);
        assertThat(fallbacks.drain()).isZero();
    }

    /** The whole turn (classic path): the facts reach the prompt once, whether the recall or its fallback ran. */
    @Test
    void testChatTurn_shouldCarryTheFactsExactlyOnce_whenTheRecallThrows() {
        UUID conversation = conversations.conversation(user).getId();
        facts.fact(user, "Túrára mindig visz esőkabátot.", "life", 3);
        doThrow(new IllegalArgumentException("recall down")).when(contextService).retrieveForServing(any());

        // "ma" keeps the turn off the light chat gear, which skips the recall altogether
        MessageResponse answer = chat.sendMessage(user, conversation,
                SendMessageRequest.builder().content("Mit vigyek ma a túrára?").build());

        assertThat(answer.getContent()).containsOnlyOnce("MEGERŐSÍTETT TÉNYEK")
                .containsOnlyOnce("Túrára mindig visz esőkabátot.");
        assertThat(answer.getDegraded()).isFalse();
        assertThat(fallbacks.drain()).isEqualTo(1);
    }

    private static HttpHeaders token(String value) {
        HttpHeaders headers = new HttpHeaders();
        headers.set("X-Memory-Health-Token", value);
        return headers;
    }

    private void embedCall(String kind, String feature, String operation, String status, int millis, Duration age) {
        jdbc.update("insert into llm_log_history (created_at, call_kind, feature, operation, requested_model, status, "
                + "latency_ms) values (?, ?, ?, ?, 'it-embedder', ?, ?)",
                Timestamp.from(now.minus(age)), kind, feature, operation, status, millis);
    }

    private void recallRun(String queryMode, String errorCode) {
        jdbc.update("insert into memory_retrieval_run (created_by, consumer_policy, query_mode, raw_query, "
                + "embedding_version, serving_mode, duration_ms, error_code, trace_id) "
                + "values (?, 'CHAT_AMBIENT', ?, 'kitalált kérdés', ?, 'NEW', 12, ?, ?)",
                user, queryMode, VERSION, errorCode, UUID.randomUUID());
    }

    private void job(String status, Duration age) {
        jdbc.update("insert into memory_job (created_by, kind, source_id, status, attempts, created_at) "
                + "values (?, 'FACT_EXTRACTION', ?, ?, 1, ?)", user, UUID.randomUUID(), status,
                Timestamp.from(now.minus(age)));
    }

    /** A question and its answer (7 characters each), both {@code age} old; returns the answer's id. */
    private UUID turn(AiConversationEntity conversation, Duration age) {
        AiMessageEntity question = messages.message(conversation, AiMessageEntity.ROLE_USER, "Kérdés.");
        AiMessageEntity answer = messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, "Válasz.");
        jdbc.update("update ai_message set created_at = ? where id = ?",
                Timestamp.from(now.minus(age).minusSeconds(5)), question.getId());
        jdbc.update("update ai_message set created_at = ? where id = ?", Timestamp.from(now.minus(age)),
                answer.getId());
        return answer.getId();
    }
}
