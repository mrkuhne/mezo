package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import java.time.LocalDate;
import java.util.Collection;
import java.util.HashSet;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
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

    private final NamedParameterJdbcTemplate jdbc;

    public Set<UUID> historical(UUID user, Collection<UUID> assistantMessageIds, LocalDate asOf) {
        if (assistantMessageIds.isEmpty()) {
            return Set.of();
        }
        var parameters = new MapSqlParameterSource("user", user).addValue("ids", assistantMessageIds)
                .addValue(CurrentFactRule.AS_OF_PARAM, asOf);
        return new HashSet<>(jdbc.queryForList(SQL, parameters, UUID.class));
    }
}
