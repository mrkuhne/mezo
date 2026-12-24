package io.mrkuhne.mezo.feature.companion.memory.repository;

import io.mrkuhne.mezo.feature.companion.context.DateWindow;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import java.math.BigDecimal;
import java.sql.SQLException;
import java.sql.Savepoint;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.function.Function;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.ConnectionCallback;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;
import org.springframework.stereotype.Repository;

/** Owner- and generation-scoped ANN query over the canonical memory projection. */
@Repository
@RequiredArgsConstructor
public class DenseMemoryQuery {

    public record Hit(UUID itemId, UUID sourceId, String sourceKind, String label, String content,
                      LocalDate occurredOn, BigDecimal salience, double distance, UUID diversityGroupId) {
    }

    private static final String SAVEPOINT_NAME = "memory_dense_retrieval";
    private static final String SQL_HEAD = """
        select i.id as item_id, i.source_id, i.source_kind,
               coalesce(i.title, i.source_kind) as label, i.content, i.occurred_on, i.salience,
               (v.embedding <=> cast(:queryVector as vector)) as distance,
               source_message.conversation_id as diversity_group_id
        from memory_vector v
        join memory_item i on i.id = v.memory_item_id and i.created_by = :userId
        left join ai_message source_message
          on i.source_kind = 'chat_turn' and source_message.id = i.source_id
         and source_message.created_by = :userId and source_message.is_deleted = false
        where v.created_by = :userId
          and v.is_deleted = false and v.status = 'ready' and v.embedding is not null
          and v.embedding_version = :embeddingVersion
          and v.embedded_content_hash = i.content_hash
          and i.is_deleted = false and i.state = 'active'
          and (i.valid_from is null or i.valid_from <= :asOf)
          and (i.valid_to is null or i.valid_to >= :asOf)
          and i.occurred_on <= :asOf
        """ + " and " + MemorySourceVisibilitySql.predicate("i", "userId") + "\n";
    private static final String EXCLUDE_CONVERSATION = """
          and not (i.source_kind = 'chat_turn' and exists (
              select 1 from ai_message m
              where m.id = i.source_id and m.conversation_id = :conversationId
          ))
        """;
    /** mezo-eq85.10 FIX 1: a kind-scoped policy (SIMILAR_DAYS) filters HERE, before the candidate
     *  limit and the token budget — not in the caller's mapping, which only ever sees survivors. */
    private static final String SOURCE_KIND = """
          and i.source_kind = :sourceKind
        """;
    private static final String WINDOW = """
          and i.occurred_on between :windowFrom and :windowTo
        """;
    private static final String SQL_TAIL = """
        order by v.embedding <=> cast(:queryVector as vector), i.occurred_on desc, i.id
        limit :candidateLimit
        """;

    /**
     * Atlas 4.4 (fast-recall): the same rows in the same order, but the visibility check — a subquery per source kind —
     * runs only on the best-ranked rows until the limit is full, not on every memory before the ranking. Each
     * {@code offset 0} keeps the planner from pulling the ranked list apart again: the table statistics of a fast
     * growing account are often stale, and without the fence it then picks a quadratic join.
     */
    private static final String FAST_HEAD = """
        select i.id as item_id, i.source_id, i.source_kind,
               coalesce(i.title, i.source_kind) as label, i.content, i.occurred_on, i.salience, i.distance,
               source_message.conversation_id as diversity_group_id
        from (
          select i.id, i.source_id, i.source_kind, i.title, i.content, i.occurred_on, i.salience,
                 (v.embedding <=> cast(:queryVector as vector)) as distance
          from memory_vector v
          cross join lateral (select * from memory_item x where x.id = v.memory_item_id offset 0) i
          where v.created_by = :userId
            and v.is_deleted = false and v.status = 'ready' and v.embedding is not null
            and v.embedding_version = :embeddingVersion
            and v.embedded_content_hash = i.content_hash
            and i.created_by = :userId and i.is_deleted = false and i.state = 'active'
            and (i.valid_from is null or i.valid_from <= :asOf)
            and (i.valid_to is null or i.valid_to >= :asOf)
            and i.occurred_on <= :asOf
        """;
    private static final String FAST_VISIBLE = """
          order by distance, i.occurred_on desc, i.id
          offset 0
        ) i
        left join lateral (
          select m.conversation_id from ai_message m
          where i.source_kind = 'chat_turn' and m.id = i.source_id
            and m.created_by = :userId and m.is_deleted = false
          offset 0
        ) source_message on true
        where true
        """ + " and " + MemorySourceVisibilitySql.predicate("i", "userId") + "\n";
    private static final String FAST_TAIL = """
        order by i.distance, i.occurred_on desc, i.id
        limit :candidateLimit
        """;

    private static final RowMapper<Hit> ROW_MAPPER = (rs, rowNum) -> new Hit(
            rs.getObject("item_id", UUID.class),
            rs.getObject("source_id", UUID.class),
            rs.getString("source_kind"),
            rs.getString("label"),
            rs.getString("content"),
            rs.getObject("occurred_on", LocalDate.class),
            rs.getBigDecimal("salience"),
            rs.getDouble("distance"),
            rs.getObject("diversity_group_id", UUID.class));

    private final NamedParameterJdbcTemplate jdbc;
    private final AtlasMemoryProperties atlas;

    public List<Hit> nearest(UUID userId, String queryVector, String embeddingVersion,
                             LocalDate asOf, UUID conversationId, int candidateLimit,
                             String sourceKind) {
        return nearest(userId, queryVector, embeddingVersion, asOf, conversationId, candidateLimit, sourceKind, null);
    }

    /** Atlas 4.2 (query-intent): {@code window} bounds the search to the memories of those days; {@code null} = none. */
    public List<Hit> nearest(UUID userId, String queryVector, String embeddingVersion,
                             LocalDate asOf, UUID conversationId, int candidateLimit,
                             String sourceKind, DateWindow window) {
        MapSqlParameterSource params = new MapSqlParameterSource()
                .addValue("userId", userId)
                .addValue("queryVector", queryVector)
                .addValue("embeddingVersion", embeddingVersion)
                .addValue("asOf", asOf)
                .addValue("candidateLimit", candidateLimit);
        String notThisConversation = "";
        if (conversationId != null) {
            params.addValue("conversationId", conversationId);
            notThisConversation = EXCLUDE_CONVERSATION;
        }
        StringBuilder scope = new StringBuilder();
        if (sourceKind != null) {
            params.addValue("sourceKind", sourceKind);
            scope.append(SOURCE_KIND);
        }
        if (window != null) {
            params.addValue("windowFrom", window.from()).addValue("windowTo", window.to());
            scope.append(WINDOW);
        }
        String sql = atlas.fastRecall()
                ? FAST_HEAD + scope + FAST_VISIBLE + notThisConversation + FAST_TAIL
                : SQL_HEAD + notThisConversation + scope + SQL_TAIL;
        return underSavepoint(template -> template.query(sql, params, ROW_MAPPER));
    }

    private <T> T underSavepoint(Function<NamedParameterJdbcTemplate, T> work) {
        return jdbc.getJdbcTemplate().execute((ConnectionCallback<T>) connection -> {
            NamedParameterJdbcTemplate current =
                    new NamedParameterJdbcTemplate(new SingleConnectionDataSource(connection, true));
            Savepoint savepoint = connection.getAutoCommit() ? null : connection.setSavepoint(SAVEPOINT_NAME);
            try {
                T result = work.apply(current);
                if (savepoint != null) {
                    connection.releaseSavepoint(savepoint);
                }
                return result;
            } catch (RuntimeException e) {
                if (savepoint != null) {
                    try {
                        connection.rollback(savepoint);
                    } catch (SQLException rollbackFailure) {
                        e.addSuppressed(rollbackFailure);
                    }
                }
                throw e;
            }
        });
    }
}
