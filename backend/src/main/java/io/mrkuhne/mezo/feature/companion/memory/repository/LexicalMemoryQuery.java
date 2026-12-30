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

/** Full-text plus trigram candidate query over active canonical memories. */
@Repository
@RequiredArgsConstructor
public class LexicalMemoryQuery {

    public record Hit(UUID itemId, UUID sourceId, String sourceKind, String label, String content,
                      LocalDate occurredOn, BigDecimal salience, double score, UUID diversityGroupId) {
    }

    private static final String SAVEPOINT_NAME = "memory_lexical_retrieval";
    private static final String SQL_HEAD = """
        with scored as materialized (
            select i.id as item_id, i.source_id, i.source_kind,
                   coalesce(i.title, i.source_kind) as label, i.content, i.occurred_on, i.salience,
                   source_message.conversation_id as diversity_group_id,
                   ts_rank_cd(i.search_vector, %TSQUERY%)
                     + greatest(similarity(i.search_text, :query),
                                word_similarity(:query, i.search_text)) * 0.25 as score
            from memory_item i
            left join ai_message source_message
              on i.source_kind = 'chat_turn' and source_message.id = i.source_id
             and source_message.created_by = :userId and source_message.is_deleted = false
            where i.created_by = :userId and i.is_deleted = false and i.state = 'active'
              and (i.valid_from is null or i.valid_from <= :asOf)
              and (i.valid_to is null or i.valid_to >= :asOf)
              and i.occurred_on <= :asOf
              and (%PRUNE% :query <% i.search_text)
        """ + " and " + MemorySourceVisibilitySql.predicate("i", "userId") + "\n";
    private static final String EXCLUDE_CONVERSATION = """
              and not (i.source_kind = 'chat_turn' and exists (
                  select 1 from ai_message m
                  where m.id = i.source_id and m.conversation_id = :conversationId
              ))
        """;
    /** mezo-eq85.10 FIX 1 — the dense query's twin fragment; same reason, same placement. */
    private static final String SOURCE_KIND = """
              and i.source_kind = :sourceKind
        """;
    private static final String WINDOW = """
              and i.occurred_on between :windowFrom and :windowTo
        """;
    private static final String SQL_TAIL = """
        )
        select item_id, source_id, source_kind, label, content, occurred_on, salience, score,
               diversity_group_id
        from scored
        where score > 0
        order by score desc, occurred_on desc, item_id
        limit :candidateLimit
        """;

    /** Atlas 4.4 (fast-recall): scored and ranked first, visibility only on the best rows until the limit is full — the
     *  same rows in the same order (the dense query's twin, see {@link DenseMemoryQuery}). */
    private static final String FAST_HEAD = """
        select i.id as item_id, i.source_id, i.source_kind, i.label, i.content, i.occurred_on, i.salience, i.score,
               source_message.conversation_id as diversity_group_id
        from (
          select * from (
            select i.id, i.source_id, i.source_kind, coalesce(i.title, i.source_kind) as label, i.content,
                   i.occurred_on, i.salience,
                   ts_rank_cd(i.search_vector, %TSQUERY%)
                     + greatest(similarity(i.search_text, :query),
                                word_similarity(:query, i.search_text)) * 0.25 as score
            from memory_item i
            where i.created_by = :userId and i.is_deleted = false and i.state = 'active'
              and (i.valid_from is null or i.valid_from <= :asOf)
              and (i.valid_to is null or i.valid_to >= :asOf)
              and i.occurred_on <= :asOf
              and (%PRUNE% :query <% i.search_text)
        """;
    private static final String FAST_VISIBLE = """
            offset 0
          ) scored
          where score > 0
          order by score desc, occurred_on desc, id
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
        order by i.score desc, i.occurred_on desc, i.id
        limit :candidateLimit
        """;

    /** Atlas (bounded-word-search): this many memories get the costly similar-word score (more only for a larger limit). */
    static final int SCORED_ROWS = 60;

    /**
     * Atlas (bounded-word-search, mezo-r36n9.485.50): the word match is an index read of a few milliseconds, the
     * similar-word score costs about half a millisecond per memory. So the {@link #SCORED_ROWS} visible memories that
     * share the most words are picked first, and only those are scored, with the same score as before: the cost no
     * longer grows with the number of memories. A memory that has a word only with an ending („futás” → „futásról”)
     * comes after the exact ones and must pass the same similar-word filter as before. When nothing is found this way the
     * unbounded search still runs. The {@code offset 0} before {@code scored} keeps the score from being computed twice.
     * {@code similarity} is left out of the score because {@code word_similarity} is never below it on real memories
     * (14 chat questions over every memory: 0 exceptions).
     */
    private static final String BOUNDED_HEAD = """
        select item_id, source_id, source_kind, label, content, occurred_on, salience, score, diversity_group_id
        from (
          select i.id as item_id, i.source_id, i.source_kind, i.label, i.content, i.occurred_on, i.salience,
                 i.diversity_group_id,
                 ts_rank_cd(i.search_vector, %TSQUERY%) + word_similarity(:query, i.search_text) * 0.25 as score
          from (
            select i.*, source_message.conversation_id as diversity_group_id
            from (
              select i.id, i.source_id, i.source_kind, coalesce(i.title, i.source_kind) as label, i.content,
                     i.occurred_on, i.salience, i.search_text, i.search_vector,
                     ts_rank(i.search_vector, to_tsquery('simple', :pruneTsQuery)) as word_rank,
                     ts_rank(i.search_vector, to_tsquery('simple', :prefixTsQuery)) as prefix_rank
              from memory_item i
              where i.created_by = :userId and i.is_deleted = false and i.state = 'active'
                and (i.valid_from is null or i.valid_from <= :asOf)
                and (i.valid_to is null or i.valid_to >= :asOf)
                and i.occurred_on <= :asOf
                and i.search_vector @@ to_tsquery('simple', :prefixTsQuery)
        """;
    private static final String BOUNDED_VISIBLE = """
              order by word_rank desc, prefix_rank desc, i.occurred_on desc, i.id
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
    private static final String BOUNDED_TAIL = """
            order by i.word_rank desc, i.prefix_rank desc, i.occurred_on desc, i.id
            limit :scoredRows
          ) i
          where i.search_vector @@ to_tsquery('simple', :pruneTsQuery) or :query <% i.search_text
          offset 0
        ) scored
        where score > 0
        order by score desc, occurred_on desc, item_id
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
            rs.getDouble("score"),
            rs.getObject("diversity_group_id", UUID.class));

    private final NamedParameterJdbcTemplate jdbc;
    private final AtlasMemoryProperties atlas;

    public List<Hit> search(UUID userId, String rawQuery, LocalDate asOf,
                            UUID conversationId, int candidateLimit, String sourceKind) {
        return search(userId, rawQuery, asOf, conversationId, candidateLimit, sourceKind, null);
    }

    /** Atlas 4.2 (query-intent): {@code window} bounds the search to the memories of those days; {@code null} = none. */
    public List<Hit> search(UUID userId, String rawQuery, LocalDate asOf,
                            UUID conversationId, int candidateLimit, String sourceKind, DateWindow window) {
        // mezo-lb2yb: a context-dump query is shaped into a few keywords (see MemoryKeywordQuery).
        MemoryKeywordQuery shaped = MemoryKeywordQuery.of(rawQuery);
        if (shaped.text().isEmpty()) {
            return List.of();
        }
        MapSqlParameterSource params = new MapSqlParameterSource()
                .addValue("userId", userId)
                .addValue("query", shaped.text())
                .addValue("tsQuery", shaped.tsQuery())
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
        String scoped = scope.toString();
        String excluded = notThisConversation;
        if (atlas.boundedWordSearch() && !shaped.pruneTsQuery().isEmpty()) {
            params.addValue("pruneTsQuery", shaped.pruneTsQuery())
                    .addValue("prefixTsQuery", shaped.prefixTsQuery())
                    .addValue("scoredRows", Math.max(SCORED_ROWS, candidateLimit));
            String bounded = (BOUNDED_HEAD + scoped + BOUNDED_VISIBLE + excluded + BOUNDED_TAIL)
                    .replace("%TSQUERY%", shaped.tsQuerySql());
            List<Hit> sharingAWord = underSavepoint(template -> template.query(bounded, params, ROW_MAPPER));
            if (!sharingAWord.isEmpty()) {
                return sharingAWord;
            }
            // no memory shares a word with the question (a typo): only then are all of them read for similar words, at a
            // cost that does grow with them
        }
        // mezo-r36n9.371: the GIN indexes prune to rows sharing a content keyword or a close word match
        // BEFORE the per-row scoring (348 ms → ~14 ms on the owner's items in production).
        String prune = "";
        if (!shaped.pruneTsQuery().isEmpty() && !atlas.boundedWordSearch()) {
            params.addValue("pruneTsQuery", shaped.pruneTsQuery());
            prune = "i.search_vector @@ to_tsquery('simple', :pruneTsQuery) or";
        }
        String sql = (atlas.fastRecall()
                ? FAST_HEAD + scoped + FAST_VISIBLE + excluded + FAST_TAIL
                : SQL_HEAD + excluded + scoped + SQL_TAIL)
                .replace("%TSQUERY%", shaped.tsQuerySql()).replace("%PRUNE%", prune);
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
