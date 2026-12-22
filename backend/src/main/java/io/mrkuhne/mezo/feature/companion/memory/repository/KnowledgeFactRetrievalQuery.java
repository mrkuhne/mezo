package io.mrkuhne.mezo.feature.companion.memory.repository;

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

/** Pinned plus lexically relevant confirmed facts, with owner and validity enforced in SQL. */
@Repository
@RequiredArgsConstructor
public class KnowledgeFactRetrievalQuery {

    public record Hit(UUID id, String category, String factText, LocalDate occurredOn,
                      double score, boolean pinned, boolean conflicting, UUID conflictingWithId) {
    }

    private static final String SAVEPOINT_NAME = "memory_fact_retrieval";
    private static final String SQL = """
        with eligible as (
            select f.id, f.category, f.fact_text,
                   coalesce(f.valid_from, cast(f.created_at as date)) as occurred_on,
                   f.reinforcement_count, f.pinned, f.conflicts_with,
                   ts_rank_cd(to_tsvector('simple', lower(unaccent(f.fact_text))),
                              %TSQUERY%)
                     + greatest(similarity(lower(unaccent(f.fact_text)), :query),
                                word_similarity(:query, lower(unaccent(f.fact_text)))) * 0.25 as score
            from knowledge_fact f
            where f.created_by = :userId and f.is_deleted = false and f.include_in_prompt = true
              and f.superseded_by is null
              and coalesce(f.valid_from, cast(f.created_at as date)) <= :asOf
              and (f.valid_to is null or f.valid_to >= :asOf)
        ), seeds as (
            select * from eligible where pinned
            union
            select * from eligible where score > 0
        ), ranked_seeds as (
            select * from seeds
            %ONLY_SEEDS%
            order by pinned desc, score desc, reinforcement_count desc, id
            limit :candidateLimit
        ), candidates as (
            select * from ranked_seeds
            union
            select e.* from eligible e
            join %PEER_SOURCE% s on e.id = s.conflicts_with or e.conflicts_with = s.id
        )
        select c.id, c.category, c.fact_text, c.occurred_on, c.score, c.pinned,
               exists (
                   select 1 from eligible peer
                   where peer.id = c.conflicts_with or peer.conflicts_with = c.id
               ) as conflicting,
               coalesce(c.conflicts_with, (
                   select peer.id from eligible peer
                   where peer.conflicts_with = c.id
                   order by peer.id
                   limit 1
               )) as conflicting_with_id
        from candidates c
        %ONLY_CANDIDATES%
        order by c.pinned desc, c.score desc, c.reinforcement_count desc, c.id
        """;

    private static final RowMapper<Hit> ROW_MAPPER = (rs, rowNum) -> new Hit(
            rs.getObject("id", UUID.class),
            rs.getString("category"),
            rs.getString("fact_text"),
            rs.getObject("occurred_on", LocalDate.class),
            rs.getDouble("score"),
            rs.getBoolean("pinned"),
            rs.getBoolean("conflicting"),
            rs.getObject("conflicting_with_id", UUID.class));

    private final NamedParameterJdbcTemplate jdbc;

    public List<Hit> search(UUID userId, String rawQuery, LocalDate asOf, int candidateLimit) {
        return search(userId, rawQuery, asOf, candidateLimit, null);
    }

    /**
     * {@code onlyIds} (mezo-r36n9.485.27): when given, only these facts may come back — the restriction is part
     * of the query, so the candidate limit counts the facts that are allowed, not the ones a later filter would
     * drop. The conflict flags still look at every eligible fact, and an allowed fact still comes back as the
     * conflict peer of ANY matching fact (also one outside the allowed set, e.g. a fact the prompt already
     * carries). An empty collection finds nothing.
     */
    public List<Hit> search(UUID userId, String rawQuery, LocalDate asOf, int candidateLimit,
            java.util.Collection<UUID> onlyIds) {
        if (onlyIds != null && onlyIds.isEmpty()) {
            return List.of();
        }
        // mezo-lb2yb: a context-dump query is shaped into a few keywords (see MemoryKeywordQuery).
        MemoryKeywordQuery shaped = MemoryKeywordQuery.of(rawQuery);
        MapSqlParameterSource params = new MapSqlParameterSource()
                .addValue("userId", userId)
                .addValue("query", shaped.text())
                .addValue("tsQuery", shaped.tsQuery())
                .addValue("asOf", asOf)
                .addValue("candidateLimit", candidateLimit);
        if (onlyIds != null) {
            params.addValue("onlyIds", onlyIds);
        }
        String sql = SQL.replace("%TSQUERY%", shaped.tsQuerySql())
                .replace("%ONLY_SEEDS%", onlyIds == null ? "" : "where id in (:onlyIds)")
                .replace("%PEER_SOURCE%", onlyIds == null ? "ranked_seeds" : "seeds")
                .replace("%ONLY_CANDIDATES%", onlyIds == null ? "" : "where c.id in (:onlyIds)");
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
