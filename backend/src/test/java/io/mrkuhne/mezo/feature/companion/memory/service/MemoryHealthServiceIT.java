package io.mrkuhne.mezo.feature.companion.memory.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.doCallRealMethod;
import static org.mockito.Mockito.doThrow;

import io.micrometer.core.instrument.MeterRegistry;
import io.mrkuhne.mezo.api.dto.MemoryHealthStatusResponse;
import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.memory.controller.MemoryHealthController;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthFinding;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthReport;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthSignal;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthStatus;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.sql.Timestamp;
import java.time.Duration;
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
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): the memory health check against a real database — what the tables turn into, what a
 * failing embedder does to the verdict, and that neither the stored row nor the status endpoint ever carries text.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.memory-health.enabled=true",
    "mezo.companion.memory-health.cron=-",
    "mezo.companion.memory-health.token=it-watch-token",
    "mezo.companion.memory-health.measured-embedding-version=it-768-v1",
    "mezo.companion.memory-platform.serving-embedding-version=it-768-v1"
})
class MemoryHealthServiceIT extends AbstractIntegrationTest {

    private static final String VERSION = "it-768-v1";
    private static final String MARKER = "JELOLO-SZOVEG-7731";

    @Autowired private MemoryHealthService health;
    @Autowired private MemoryHealthController controller;
    @Autowired private RecallFallbackCounter fallbacks;
    @Autowired private MeterRegistry meters;
    @Autowired private MemoryItemPopulator memories;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private DailySummaryPopulator summaries;
    @Autowired private DatabasePopulator users;
    @Autowired private JdbcTemplate jdbc;
    @MockitoSpyBean private EmbeddingPort embeddingPort;

    private UUID user;
    private Instant now;

    @BeforeEach
    void seed() {
        user = users.populateUser("health-" + UUID.randomUUID() + "@example.com");
        now = Instant.now();
        doCallRealMethod().when(embeddingPort).embedQuery(EmbeddingCanary.SENTENCE);
        fallbacks.drain();
    }

    @Test
    void testCheck_shouldBeGreenAndLeaveTheMemoryUntouched_whenNothingIsWrong() {
        MemoryItemEntity item = memory("Szombaton túrázni megy a Bükkbe.", Duration.ofHours(5));
        memories.vector(item, VERSION, unit());
        long[] before = memoryCounts();

        MemoryHealthReport report = health.check(now).orElseThrow();

        assertThat(report.status()).isEqualTo(MemoryHealthStatus.GREEN);
        assertThat(report.canaryOk()).isTrue();
        assertThat(report.findings()).extracting(MemoryHealthFinding::signal)
                .containsExactly(MemoryHealthSignal.values());
        assertThat(memoryCounts()).containsExactly(before);
        assertThat(jdbc.queryForObject("select count(*) from memory_health_check", Long.class)).isEqualTo(1);
        assertThat(meters.get(MemoryHealthService.STATUS_GAUGE).gauge().value()).isZero();
    }

    @Test
    void testCheck_shouldTurnRedOnTheSecondFailedCanary_andGreenAgainWhenTheProviderIsBack() {
        doThrow(new IllegalStateException("provider down")).when(embeddingPort).embedQuery(EmbeddingCanary.SENTENCE);

        MemoryHealthReport first = health.check(now).orElseThrow();
        MemoryHealthReport second = health.check(now.plusSeconds(3600)).orElseThrow();

        assertThat(first.canaryOk()).isFalse();
        assertThat(first.status()).isEqualTo(MemoryHealthStatus.GREEN);
        assertThat(second.status()).isEqualTo(MemoryHealthStatus.RED);
        assertThat(second.fired(MemoryHealthStatus.RED)).containsExactly("embed_canary");
        assertThat(meters.get(MemoryHealthService.STATUS_GAUGE).gauge().value()).isEqualTo(2.0);
        assertThat(meters.get(MemoryHealthService.SIGNAL_GAUGE).tag("signal", "embed_canary").gauge().value())
                .isEqualTo(1.0);

        doCallRealMethod().when(embeddingPort).embedQuery(EmbeddingCanary.SENTENCE);
        MemoryHealthReport third = health.check(now.plusSeconds(7200)).orElseThrow();

        assertThat(third.status()).isEqualTo(MemoryHealthStatus.GREEN);
        assertThat(meters.get(MemoryHealthService.STATUS_GAUGE).gauge().value()).isZero();
    }

    @Test
    void testCheck_shouldCountLostWork_andSkipWhatTheRulesNeverRemember() {
        memory("Vektor nélküli régi emlék.", Duration.ofHours(3));          // vectors_missing
        memory("Friss emlék, a beágyazás még úton van.", Duration.ofMinutes(20));
        AiConversationEntity conversation = conversations.conversation(user);
        turn(conversation, false, Duration.ofHours(30));                      // writes_lost
        turn(conversation, true, Duration.ofHours(29));                       // „ne jegyezd meg”: never a memory
        turn(conversation, false, Duration.ofHours(2));                       // the nightly self-heal has not run yet
        UUID paused = turn(conversation, false, Duration.ofHours(40));        // inside a learning pause
        jdbc.update("insert into learning_pause (created_by, started_at, ended_at, duration_choice) "
                        + "values (?, ?, ?, 'TODAY')", user,
                Timestamp.from(now.minus(Duration.ofHours(41))), Timestamp.from(now.minus(Duration.ofHours(39))));
        DailySummaryEntity summary = summaries.summary(user, LocalDate.now().minusDays(3));
        backdate("daily_summary", summary.getId(), Duration.ofHours(60));     // writes_lost
        jdbc.update("insert into memory_job (created_by, kind, source_id, status, attempts) "
                + "values (?, 'FACT_EXTRACTION', ?, 'abandoned', 5)", user, UUID.randomUUID());
        fallbacks.increment();

        MemoryHealthReport report = health.check(now).orElseThrow();

        assertThat(report.status()).isEqualTo(MemoryHealthStatus.RED);
        assertThat(report.fired(MemoryHealthStatus.RED))
                .containsExactly("vectors_missing", "writes_lost", "jobs_dead");
        assertThat(report.fired(MemoryHealthStatus.YELLOW)).containsExactly("retrieval_fallback");
        assertThat(value(report, MemoryHealthSignal.VECTORS_MISSING)).isEqualTo(1.0);
        assertThat(value(report, MemoryHealthSignal.WRITES_LOST)).isEqualTo(2.0);
        assertThat(report.fallbacks()).isEqualTo(1);
        assertThat(paused).isNotNull();

        MemoryHealthReport next = health.check(now.plusSeconds(3600)).orElseThrow();
        assertThat(next.fallbacks()).isZero();
        assertThat(value(next, MemoryHealthSignal.RETRIEVAL_FALLBACK))
                .as("a fallback stays visible for seven days through the stored checks").isEqualTo(1.0);
    }

    @Test
    void testStatus_shouldCarryKeysOnly_andNeverAnyMemoryText() {
        MemoryItemEntity item = memory(MARKER + " — ezt soha nem láthatja a figyelő.", Duration.ofHours(4));
        assertThat(item.getContent()).contains(MARKER);

        health.check(now).orElseThrow();
        MemoryHealthStatusResponse response = controller.getMemoryHealthStatus("it-watch-token");

        assertThat(response.getStatus()).isEqualTo("red");
        assertThat(response.getRed()).containsExactly("vectors_missing");
        assertThat(response.toString()).doesNotContain(MARKER);
        List<String> stored = jdbc.queryForList(
                "select status || ' ' || signals::text from memory_health_check", String.class);
        assertThat(stored).hasSize(1).allSatisfy(row -> assertThat(row).doesNotContain(MARKER).doesNotContain("ezt"));
        meters.getMeters().stream().filter(m -> m.getId().getName().startsWith("mezo.memory.health"))
                .forEach(m -> assertThat(m.getId().toString()).doesNotContain(MARKER));
    }

    @Test
    void testStatus_shouldAnswerNotFound_whenTheTokenIsMissingOrWrongOrNoCheckRanYet() {
        assertThatThrownBy(() -> controller.getMemoryHealthStatus("it-watch-token"))
                .as("no check yet").isInstanceOf(SystemRuntimeErrorException.class);
        health.check(now).orElseThrow();

        assertThatThrownBy(() -> controller.getMemoryHealthStatus(null))
                .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> controller.getMemoryHealthStatus(""))
                .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> controller.getMemoryHealthStatus("it-watch-token-x"))
                .isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(controller.getMemoryHealthStatus("it-watch-token").getStatus()).isEqualTo("green");
    }

    @Test
    void testCheck_shouldDropChecksOlderThanTheRetention() {
        jdbc.update("insert into memory_health_check (checked_at, status, canary_ok, signals) "
                + "values (?, 'green', true, '[]'::jsonb)", Timestamp.from(now.minus(Duration.ofDays(91))));
        jdbc.update("insert into memory_health_check (checked_at, status, canary_ok, signals) "
                + "values (?, 'green', true, '[]'::jsonb)", Timestamp.from(now.minus(Duration.ofDays(89))));

        health.check(now).orElseThrow();

        assertThat(jdbc.queryForObject("select count(*) from memory_health_check", Long.class)).isEqualTo(2);
    }

    private MemoryItemEntity memory(String content, Duration age) {
        MemoryItemEntity item = memories.item(user, "journal_entry", UUID.randomUUID(), content, LocalDate.now());
        backdate("memory_item", item.getId(), age);
        return item;
    }

    /** A question and its answer, both {@code age} old; returns the answer's id. No memory row is written. */
    private UUID turn(AiConversationEntity conversation, boolean blocked, Duration age) {
        AiMessageEntity question = messages.message(conversation, AiMessageEntity.ROLE_USER, "Kérdés.");
        AiMessageEntity answer = messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, "Válasz.");
        jdbc.update("update ai_message set extraction_blocked = ?, created_at = ? where id = ?", blocked,
                Timestamp.from(now.minus(age).minusSeconds(5)), question.getId());
        backdate("ai_message", answer.getId(), age);
        return answer.getId();
    }

    private void backdate(String table, UUID id, Duration age) {
        jdbc.update("update " + table + " set created_at = ? where id = ?", Timestamp.from(now.minus(age)), id);
    }

    private long[] memoryCounts() {
        return new long[] {
            jdbc.queryForObject("select count(*) from memory_item", Long.class),
            jdbc.queryForObject("select count(*) from memory_vector", Long.class),
            jdbc.queryForObject("select count(*) from memory_retrieval_run", Long.class)};
    }

    private static Double value(MemoryHealthReport report, MemoryHealthSignal signal) {
        return report.findings().stream().filter(f -> f.signal() == signal).findFirst().orElseThrow().value();
    }

    private static float[] unit() {
        float[] vector = new float[EmbeddingPort.DIMENSIONS];
        vector[0] = 1f;
        return vector;
    }
}
