package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.memory.repository.MemorySourceVisibilitySql;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

/**
 * Atlas 4.2 (mezo-r36n9.485.13): the memories and facts still without a label, and the write of one label. A row that is
 * forgotten, hidden or muted by the owner is never read; a write fills only empty label fields and only while the text
 * is still the one that was read.
 */
@Repository
@RequiredArgsConstructor
public class MemoryLabelQuery {

    /** One text to label; {@code fact}: a {@code knowledge_fact} row, else a {@code memory_item} one. */
    public record Line(UUID id, boolean fact, String text, String category, String source, Instant createdAt) {
    }

    private static final String ITEMS = "select mi.id, coalesce(mi.title || ': ', '') || mi.content as text, mi.created_at"
            + " from memory_item mi where mi.created_by = :user and mi.sensitivity is null and mi.is_deleted = false"
            + " and mi.state = 'active' and " + MemorySourceVisibilitySql.predicate("mi", "user")
            + " order by mi.created_at desc, mi.id limit :limit";
    private static final String FACTS = "select id, fact_text as text, category, source, created_at from knowledge_fact"
            + " where created_by = :user and is_deleted = false and (sensitivity is null or topic is null)"
            + " and (include_in_prompt or muted_reason = 'superseded') order by created_at desc, id limit :limit";
    private static final String LABEL_ITEM = "update memory_item set sensitivity = :sensitivity,"
            + " topics = case when cardinality(topics) = 0 then array[:topic]::text[] else topics end"
            + " where id = :id and created_by = :user and sensitivity is null and is_deleted = false and state = 'active'"
            + " and coalesce(title || ': ', '') || content = :text";
    private static final String LABEL_FACT = "update knowledge_fact set sensitivity = coalesce(sensitivity, :sensitivity),"
            + " topic = coalesce(topic, :topic) where id = :id and created_by = :user and is_deleted = false"
            + " and (sensitivity is null or topic is null) and fact_text = :text";

    private final NamedParameterJdbcTemplate jdbc;

    @Transactional(readOnly = true)
    public List<Line> unlabelledItems(UUID user, int limit) {
        return jdbc.query(ITEMS, new MapSqlParameterSource("user", user).addValue("limit", limit),
                (row, n) -> new Line(row.getObject("id", UUID.class), false, row.getString("text"), null, null,
                        row.getTimestamp("created_at").toInstant()));
    }

    @Transactional(readOnly = true)
    public List<Line> unlabelledFacts(UUID user, int limit) {
        return jdbc.query(FACTS, new MapSqlParameterSource("user", user).addValue("limit", limit),
                (row, n) -> new Line(row.getObject("id", UUID.class), true, row.getString("text"),
                        row.getString("category"), row.getString("source"), row.getTimestamp("created_at").toInstant()));
    }

    /** False when the row was labelled, rewritten or forgotten since it was read: nothing is written then. */
    @Transactional
    public boolean label(UUID user, Line line, String sensitivity, String topic) {
        return jdbc.update(line.fact() ? LABEL_FACT : LABEL_ITEM, new MapSqlParameterSource("user", user)
                .addValue("id", line.id()).addValue("text", line.text()).addValue("sensitivity", sensitivity)
                .addValue("topic", topic)) == 1;
    }
}
