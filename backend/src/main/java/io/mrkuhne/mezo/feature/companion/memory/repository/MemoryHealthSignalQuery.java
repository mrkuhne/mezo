package io.mrkuhne.mezo.feature.companion.memory.repository;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import javax.sql.DataSource;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): what the memory health check reads from the tables. Read-only, over the whole
 * installation (the check is about the system, not about one account), and it returns counts, ages and timings only:
 * no query here selects a text column.
 *
 * <p>The windows are part of the rules: a missing vector counts after 2 hours (the re-embedding job is hourly), a
 * missing memory row after 26 hours (the nightly self-heal has had its turn), an unfinished job after 3 hours (its
 * whole retry ladder is 156 minutes).
 */
@Repository
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryHealthSignalQuery {

    /** The feature the canary's own embedding is logged under; never counted as real traffic. */
    public static final String CANARY_FEATURE = AiFeature.MEMORY_HEALTH.feature();

    private static final String EMBED_CALLS = """
        select count(*) filter (where status = 'ERROR') as failures,
               max(created_at) filter (where status = 'ERROR') as last_failure,
               max(created_at) filter (where status = 'SUCCESS') as last_success
        from llm_log_history
        where call_kind in ('EMBED_QUERY', 'EMBED_DOC') and feature <> :canary and created_at > :since24h
        """;

    private static final String VECTORS_MISSING = """
        select count(*) from memory_item i
        where i.is_deleted = false and i.state = 'active' and i.created_at < :before2h
          and not exists (select 1 from memory_vector v
                          where v.memory_item_id = i.id and v.is_deleted = false and v.status = 'ready'
                            and v.embedding_version = :version)
        """;

    /**
     * A turn the rules never remember is not lost. „Never remembered” is the writer's own rule, not a copy of it
     * ({@link MemorySourceVisibilitySql}: a deleted conversation, „ne jegyezd meg”, a learning pause, an empty
     * answer), so the check and {@code MemoryProjectionWriter} cannot drift apart: a turn the writer refuses to
     * project for good would otherwise be RED for two weeks.
     */
    private static final String TURNS_LOST = """
        select count(*) from ai_message m
        cross join lateral (select cast('chat_turn' as varchar) as source_kind, m.id as source_id) src
        where m.role = 'assistant' and m.is_deleted = false
          and m.created_at < :before26h and m.created_at > :since14d
          and not exists (select 1 from memory_item i where i.source_kind = 'chat_turn' and i.source_id = m.id)
          and""" + " " + MemorySourceVisibilitySql.predicateForOwnerColumn("src", "m.created_by");

    private static final String SUMMARIES_LOST = """
        select count(*) from daily_summary d
        where d.is_deleted = false and d.created_at < :before26h and d.created_at > :since14d
          and not exists (select 1 from memory_item i where i.source_kind = 'daily_summary' and i.source_id = d.id)
        """;

    private static final String JOBS_DEAD = """
        select count(*) from memory_job
        where (status = 'abandoned' and updated_at > :since7d)
           or (status in ('pending', 'running', 'failed') and created_at < :before3h)
        """;

    private static final String SYNTHESIS_LAST = "select max(done_at) as at from memory_synthesis_state";

    private static final String RECALLS = """
        select count(*) as runs, count(*) filter (where error_code is not null) as partial
        from memory_retrieval_run where created_at > :since7d and query_mode <> 'NONE'
        """;

    private static final String STORED_FALLBACKS =
            "select coalesce(sum(fallbacks), 0) from memory_health_check where checked_at > :since7d";

    /** A question's embedding is „cold” when no embedding of any kind left in the five minutes before it. Only where
     *  someone waits: a nightly recall logs {@code recall_embed_background}, which no warm-up serves. */
    private static final String COLD_EMBED = """
        with calls as (
            select created_at, latency_ms, operation, status,
                   created_at - lag(created_at) over (order by created_at) as gap
            from llm_log_history
            where call_kind in ('EMBED_QUERY', 'EMBED_DOC') and created_at > :since8d)
        select count(*) as samples, percentile_cont(0.5) within group (order by latency_ms) as p50
        from calls
        where operation = 'recall_embed' and status = 'SUCCESS' and created_at > :since7d
          and (gap is null or gap > interval '5 minutes')
        """;

    private static final String ATTRIBUTION = """
        select count(*) filter (where recalled_memories ->> 'attribution' = 'done') as done,
               count(*) filter (where recalled_memories ->> 'attribution' = 'failed') as failed
        from ai_message
        where recalled_memories is not null and is_deleted = false and created_at > :since30d
        """;

    private static final String USED = """
        select count(*) as shown, count(*) filter (where it ->> 'used' = 'true') as used
        from ai_message m
        cross join lateral jsonb_array_elements(
            case when jsonb_typeof(m.recalled_memories -> 'items') = 'array'
                 then m.recalled_memories -> 'items' else '[]'::jsonb end) it
        where m.recalled_memories ->> 'attribution' = 'done' and m.is_deleted = false and m.created_at > :since30d
        """;

    private static final String UNLABELLED = """
        select count(*) from memory_item
        where is_deleted = false and state = 'active' and sensitivity is null and created_at < :before2h
        """;

    private static final String LONGEST = """
        select coalesce(max(n), 0) as messages, coalesce(max(chars), 0) as chars
        from (select count(*) as n, coalesce(sum(length(content)), 0) as chars
              from ai_message where is_deleted = false group by conversation_id) c
        """;

    private static final String LAST_QUESTION =
            "select max(created_at) as at from ai_message where role = 'user' and is_deleted = false";

    /** A hung query must cost one scheduler thread ten seconds, not for ever (the watcher then reports „stale”). */
    private static final int QUERY_TIMEOUT_SECONDS = 10;

    private final NamedParameterJdbcTemplate jdbc;

    public MemoryHealthSignalQuery(DataSource dataSource) {
        JdbcTemplate bounded = new JdbcTemplate(dataSource);
        bounded.setQueryTimeout(QUERY_TIMEOUT_SECONDS);
        this.jdbc = new NamedParameterJdbcTemplate(bounded);
    }

    /** What the tables say at {@code now} about the vector generation {@code servedVersion}. */
    public Numbers read(Instant now, String servedVersion) {
        MapSqlParameterSource p = new MapSqlParameterSource()
                .addValue("canary", CANARY_FEATURE)
                .addValue("version", servedVersion)
                .addValue("before2h", at(now.minus(Duration.ofHours(2))))
                .addValue("before3h", at(now.minus(Duration.ofHours(3))))
                .addValue("before26h", at(now.minus(Duration.ofHours(26))))
                .addValue("since24h", at(now.minus(Duration.ofHours(24))))
                .addValue("since7d", at(now.minus(Duration.ofDays(7))))
                .addValue("since8d", at(now.minus(Duration.ofDays(8))))
                .addValue("since14d", at(now.minus(Duration.ofDays(14))))
                .addValue("since30d", at(now.minus(Duration.ofDays(30))));
        long[] embed = new long[1];
        boolean[] recovered = new boolean[1];
        Instant[] lastEmbedFailure = new Instant[1];
        jdbc.query(EMBED_CALLS, p, rs -> {
            embed[0] = rs.getLong("failures");
            Instant lastFailure = instant(rs, "last_failure");
            Instant lastSuccess = instant(rs, "last_success");
            recovered[0] = lastFailure != null && lastSuccess != null && lastSuccess.isAfter(lastFailure);
            lastEmbedFailure[0] = lastFailure;
        });
        long[] recalls = new long[2];
        jdbc.query(RECALLS, p, rs -> {
            recalls[0] = rs.getLong("runs");
            recalls[1] = rs.getLong("partial");
        });
        long[] cold = new long[1];
        Double[] coldP50 = new Double[1];
        jdbc.query(COLD_EMBED, p, rs -> {
            cold[0] = rs.getLong("samples");
            double p50 = rs.getDouble("p50");
            coldP50[0] = rs.wasNull() ? null : p50;
        });
        long[] attribution = new long[2];
        jdbc.query(ATTRIBUTION, p, rs -> {
            attribution[0] = rs.getLong("done");
            attribution[1] = rs.getLong("failed");
        });
        long[] used = new long[2];
        jdbc.query(USED, p, rs -> {
            used[0] = rs.getLong("shown");
            used[1] = rs.getLong("used");
        });
        long[] longest = new long[2];
        jdbc.query(LONGEST, p, rs -> {
            longest[0] = rs.getLong("messages");
            longest[1] = rs.getLong("chars");
        });
        return new Numbers(embed[0], recovered[0], lastEmbedFailure[0],
                count(VECTORS_MISSING, p), count(TURNS_LOST, p) + count(SUMMARIES_LOST, p), count(JOBS_DEAD, p),
                when(SYNTHESIS_LAST), recalls[0], recalls[1], count(STORED_FALLBACKS, p),
                cold[0], coldP50[0], attribution[0], attribution[1], used[0], used[1],
                count(UNLABELLED, p), longest[0], longest[1], when(LAST_QUESTION));
    }

    private long count(String sql, MapSqlParameterSource p) {
        Long n = jdbc.queryForObject(sql, p, Long.class);
        return n == null ? 0 : n;
    }

    private Instant when(String sql) {
        return jdbc.query(sql, new MapSqlParameterSource(), rs -> rs.next() ? instant(rs, "at") : null);
    }

    private static Timestamp at(Instant instant) {
        return Timestamp.from(instant);
    }

    private static Instant instant(ResultSet rs, String label) throws SQLException {
        OffsetDateTime value = rs.getObject(label, OffsetDateTime.class);
        return value == null ? null : value.toInstant();
    }

    /** The table-side half of {@code MemoryHealthFacts}; {@code storedFallbacks} excludes the running check's own. */
    public record Numbers(long embedFailures, boolean embedRecovered, Instant embedLastFailureAt,
            long vectorsMissing, long writesLost,
            long jobsDead, Instant synthesisLastDone, long recalls, long recallsPartial, long storedFallbacks,
            long coldEmbedSamples, Double coldEmbedP50Ms, long attributed, long attributionFailed, long shown, long used,
            long unlabelled, long longestMessages, long longestChars, Instant lastQuestionAt) {
    }
}
