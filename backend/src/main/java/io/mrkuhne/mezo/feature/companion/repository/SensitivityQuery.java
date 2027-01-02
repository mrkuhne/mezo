package io.mrkuhne.mezo.feature.companion.repository;

import java.sql.Array;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Savepoint;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.ConnectionCallback;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;
import org.springframework.stereotype.Repository;

/** Atlas 4.2 (mezo-r36n9.485.13): what the sensitivity gate and the topic term read — the owner's rows only. */
@Repository
@RequiredArgsConstructor
public class SensitivityQuery {

    /** The stored labels of one memory; {@code sensitivity} is null while it is not labelled. */
    public record Label(String sensitivity, Set<String> topics, String source) {
        public static final Label NONE = new Label(null, Set.of(), null);
    }

    /** More of his messages than one conversation sensibly has; older ones no longer keep an area open. */
    private static final int MAX_MESSAGES = 200;
    private static final String SAVEPOINT_NAME = "atlas_sensitivity";
    private static final String SAID = "select content from ai_message where created_by = :user"
            + " and conversation_id = :conversation and role = 'user' and is_deleted = false"
            + " order by created_at desc, id limit " + MAX_MESSAGES;
    private static final String ITEMS = "select id, sensitivity, topics, source_kind as source from memory_item"
            + " where created_by = :user and id in (:ids)";
    private static final String FACTS = "select id, sensitivity, array_remove(array[topic], null) as topics, source"
            + " from knowledge_fact where created_by = :user and id in (:ids)";

    private static final String SOURCE_LABEL = "select sensitivity from memory_item where created_by = :user"
            + " and source_kind = :kind and source_id = :id and sensitivity is not null"
            + " order by array_position(array['special','relationship','health','none'], sensitivity::text) limit 1";

    /** Every source row's strictest label; a mention has no memory of its own, so it takes the entry's it was read from. */
    private static final String SOURCE_LABELS = "select id, (array_agg(sensitivity order by"
            + " array_position(array['special','relationship','health','none'], sensitivity::text)))[1] as sensitivity"
            + " from (select source_id as id, sensitivity from memory_item where created_by = :user"
            + " and source_id in (:ids) and sensitivity is not null"
            + " union all select m.id, i.sensitivity from mention m join memory_item i on i.created_by = m.created_by"
            + " and i.source_kind = m.source_ref_kind and i.source_id = m.source_ref_id"
            + " where m.created_by = :user and m.id in (:ids) and i.sensitivity is not null) labelled group by id";

    private final NamedParameterJdbcTemplate jdbc;

    /** The owner's own messages of the conversation, newest first. */
    public List<String> said(UUID user, UUID conversation) {
        return underSavepoint(template -> template.queryForList(SAID,
                new MapSqlParameterSource("user", user).addValue("conversation", conversation), String.class));
    }

    public Map<UUID, Label> itemLabels(UUID user, Collection<UUID> ids) {
        return labels(ITEMS, user, ids);
    }

    public Map<UUID, Label> factLabels(UUID user, Collection<UUID> ids) {
        return labels(FACTS, user, ids);
    }

    /** The strictest label among the memory items of one source row; {@code null} while none is labelled. */
    public String sourceLabel(UUID user, String sourceKind, UUID sourceId) {
        return underSavepoint(template -> template.queryForList(SOURCE_LABEL,
                new MapSqlParameterSource("user", user).addValue("kind", sourceKind).addValue("id", sourceId),
                String.class).stream().findFirst().orElse(null));
    }

    /** The same for many source rows at once; a row nobody labelled yet is not in the answer. */
    public Map<UUID, String> sourceLabels(UUID user, Collection<UUID> sourceIds) {
        if (sourceIds.isEmpty()) {
            return Map.of();
        }
        return underSavepoint(template -> {
            Map<UUID, String> found = new HashMap<>();
            template.query(SOURCE_LABELS, new MapSqlParameterSource("user", user).addValue("ids", sourceIds),
                    row -> {
                        found.put(row.getObject("id", UUID.class), row.getString("sensitivity"));
                    });
            return found;
        });
    }

    private Map<UUID, Label> labels(String sql, UUID user, Collection<UUID> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return underSavepoint(template -> {
            Map<UUID, Label> found = new HashMap<>();
            template.query(sql, new MapSqlParameterSource("user", user).addValue("ids", ids),
                    row -> {
                        found.put(row.getObject("id", UUID.class),
                                new Label(row.getString("sensitivity"), topics(row), row.getString("source")));
                    });
            return found;
        });
    }

    private static Set<String> topics(ResultSet row) throws SQLException {
        Array topics = row.getArray("topics");
        return topics == null ? Set.of() : Set.of((String[]) topics.getArray());
    }

    /** An optional read inside the chat turn's transaction: its failure must not abort the turn. */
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
