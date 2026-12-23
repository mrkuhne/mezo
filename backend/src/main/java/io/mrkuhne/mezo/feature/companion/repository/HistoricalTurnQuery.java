package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import java.sql.SQLException;
import java.sql.Savepoint;
import java.time.LocalDate;
import java.util.Collection;
import java.util.HashSet;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.ConnectionCallback;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;
import org.springframework.stereotype.Repository;

/**
 * Atlas 1.2 (mezo-r36n9.485.2): which recalled past chat turns stated something that is no longer current. A
 * {@code chat_turn} memory points at the assistant reply; its user message (the latest user row at or before it in the
 * conversation — the pairing {@code MemorySourceRepairQuery} builds the turn with) minted candidates, and when every
 * fact promoted from them is still stored but no longer current (superseded, validity ended) the turn is historical.
 */
@Repository
@RequiredArgsConstructor
public class HistoricalTurnQuery {

    private static final String PROMOTED_FROM_TURN = """
        from learned_fact lf join knowledge_fact t on t.id = lf.promoted_fact_id and t.is_deleted = false
        where lf.created_by = :user and not lf.is_deleted and lf.derived_from_message_id = (
            select u.id from ai_message u
            where u.created_by = :user and u.conversation_id = a.conversation_id and not u.is_deleted
              and u.role = 'user' and u.created_at <= a.created_at
            order by u.created_at desc, u.id limit 1)
        """;

    private static final String SQL = "select a.id from ai_message a where a.created_by = :user and a.id in (:ids)"
            + " and exists (select 1 " + PROMOTED_FROM_TURN + " and not " + CurrentFactRule.sql("t") + ")"
            + " and not exists (select 1 " + PROMOTED_FROM_TURN + " and " + CurrentFactRule.sql("t") + ")";

    /** Atlas 4.2: ... or the fact stands, but with other words since the turn (corrected in place). */
    private static final String SQL_OR_CORRECTED = SQL + " union select a.id from ai_message a where a.created_by = :user"
            + " and a.id in (:ids) and exists (select 1 " + PROMOTED_FROM_TURN + " and exists (select 1"
            + " from knowledge_fact_revision r where r.fact_id = t.id and r.created_by = :user"
            + " and r.change_kind = 'corrected' and r.changed_at > a.created_at))";
    private static final String SAVEPOINT_NAME = "atlas_historical_turn";

    private final NamedParameterJdbcTemplate jdbc;

    public Set<UUID> historical(UUID user, Collection<UUID> assistantMessageIds, LocalDate asOf) {
        return historical(user, assistantMessageIds, asOf, false);
    }

    /** {@code orCorrected}: a turn whose fact was corrected in place after it counts too (Atlas 4.2, query-intent). */
    public Set<UUID> historical(UUID user, Collection<UUID> assistantMessageIds, LocalDate asOf, boolean orCorrected) {
        if (assistantMessageIds.isEmpty()) {
            return Set.of();
        }
        var parameters = new MapSqlParameterSource("user", user).addValue("ids", assistantMessageIds)
                .addValue(CurrentFactRule.AS_OF_PARAM, asOf);
        // runs inside the chat turn's transaction: a failure must not abort it (house rule — optional read, savepoint)
        return jdbc.getJdbcTemplate().execute((ConnectionCallback<Set<UUID>>) connection -> {
            NamedParameterJdbcTemplate current =
                    new NamedParameterJdbcTemplate(new SingleConnectionDataSource(connection, true));
            Savepoint savepoint = connection.getAutoCommit() ? null : connection.setSavepoint(SAVEPOINT_NAME);
            try {
                Set<UUID> result = new HashSet<>(current.queryForList(orCorrected ? SQL_OR_CORRECTED : SQL, parameters, UUID.class));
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
