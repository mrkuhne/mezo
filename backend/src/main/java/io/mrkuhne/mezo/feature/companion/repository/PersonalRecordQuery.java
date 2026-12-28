package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseSql;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemorySourceVisibilitySql;
import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/** Native JSON projection is deliberate: heterogeneous, allowlisted, read-only domain records. */
@Repository
@RequiredArgsConstructor
public class PersonalRecordQuery {
    /** {@code day}: the row's own day as ISO text, null for undated sources. */
    public record Row(UUID id, String content, String day) {}
    private final NamedParameterJdbcTemplate jdbc;

    public List<Row> read(UUID user, PersonalRecordSource source, UUID id, UUID parent,
            LocalDate from, LocalDate to, String query, int offset, int limit) {
        return read(user, source, id, parent, from, to, query, offset, limit, null);
    }

    /**
     * Atlas 1.2 (mezo-r36n9.485.2): with {@code currentAsOf} set (the current-rule switch is on), knowledge facts carry
     * a {@code status} of {@code current} or {@code historical} by {@link CurrentFactRule}, and historical ones are
     * returned only when asked for history — a record id or a date window. Null: the old read, byte-identical.
     */
    public List<Row> read(UUID user, PersonalRecordSource source, UUID id, UUID parent,
            LocalDate from, LocalDate to, String query, int offset, int limit, LocalDate currentAsOf) {
        return read(user, source, id, parent, from, to, query, offset, limit, currentAsOf, false);
    }

    /**
     * Atlas 1.4 (mezo-r36n9.485.4): with {@code parity} on (the tool-parity switch; the current rule applies only when
     * {@code currentAsOf} is set, exactly like the prompt) the tool sees what the prompt sees — a knowledge fact the owner muted is hidden (a superseded one stays
     * readable as history), and a learned fact only once the owner accepted it and its promoted fact is still
     * visible: an undecided or rejected proposal, or one whose fact was since forgotten, is never returned (F19).
     */
    public List<Row> read(UUID user, PersonalRecordSource source, UUID id, UUID parent,
            LocalDate from, LocalDate to, String query, int offset, int limit, LocalDate currentAsOf, boolean parity) {
        var parameters = new MapSqlParameterSource("user", user).addValue("offset", offset)
                .addValue("limit", limit);
        String where = visible(source, "t", 0);
        if (id != null) {
            where += " and t.id = :id";
            parameters.addValue("id", id);
        }
        if (parent != null) {
            where += " and t." + source.parentColumn() + " = :parent";
            parameters.addValue("parent", parent);
        }
        String date = dateExpression(source, "t");
        if (from != null) {
            where += " and (" + date + ")::date >= :from";
            parameters.addValue("from", from);
        }
        if (to != null) {
            where += " and (" + date + ")::date <= :to";
            parameters.addValue("to", to);
        }
        String fields = source.fields().stream().map(f -> "t." + f).collect(Collectors.joining(","))
                + exerciseNames(source);
        if (parity) {
            boolean history = id != null || from != null || to != null || currentAsOf == null;
            if (source.name().equals("knowledge_fact")) {
                where += " and " + promptVisible("t");
            } else if (source.name().equals("knowledge_node")) {
                // a forget or a mute only archives the node: the tool sees active nodes only (the prompt does too)
                where += " and t.status = 'active'";
            } else if (source.name().equals("knowledge_edge")) {
                where += " and exists (select 1 from knowledge_node f where f.id = t.from_node_id and f.is_deleted = false"
                        + " and f.status = 'active') and exists (select 1 from knowledge_node g where g.id = t.to_node_id"
                        + " and g.is_deleted = false and g.status = 'active')";
            } else if (source.name().equals("learned_fact")) {
                if (currentAsOf != null) {
                    parameters.addValue(CurrentFactRule.AS_OF_PARAM, currentAsOf);
                }
                where += " and t.user_decision in ('accept', 'refine', 'auto') and exists (select 1 from knowledge_fact k"
                        + " where k.id = t.promoted_fact_id and k.created_by = :user and " + promptVisible("k")
                        + " and " + (history ? "k.is_deleted = false" : CurrentFactRule.sql("k")) + ")";
            }
        }
        if (currentAsOf != null && source.name().equals("knowledge_fact")) {
            parameters.addValue(CurrentFactRule.AS_OF_PARAM, currentAsOf);
            fields += ",case when " + CurrentFactRule.sql("t") + " then 'current' else 'historical' end as status";
            if (id == null && from == null && to == null) {
                where += " and " + CurrentFactRule.sql("t");
            }
        }
        // The identifier fragments above come ONLY from the static catalogue, never model input.
        String projection = "(select row_to_json(projected)::text from (select " + fields + ") projected)";
        if (query != null && !query.isBlank()) {
            where += " and strpos(lower(" + projection + "), lower(:query)) > 0";
            parameters.addValue("query", query);
        }
        String sql = "select t.id, " + projection + " as content, ((" + date + ")::date)::text as day from "
                + source.name() + " t where " + where + " order by " + date + " desc nulls last, "
                + withinDay(source) + "t.id limit :limit offset :offset";
        return jdbc.query(sql, parameters,
                (rs, row) -> new Row(rs.getObject("id", UUID.class), rs.getString("content"), rs.getString("day")));
    }

    private static final List<String> TIME_COLUMNS = List.of("logged_at", "administered_at", "taken_at",
            "done_at", "slot_time", "ts", "occurred_at", "time");

    /** Rows of one day in a stable, readable order, so a page boundary never scatters a day (mezo-r36n9.573). */
    private static String withinDay(PersonalRecordSource source) {
        StringBuilder order = new StringBuilder();
        if (source.dateColumn().contains(".")) {
            order.append("t.").append(source.parentColumn()).append(", ");
        }
        TIME_COLUMNS.stream().filter(source.fields()::contains).findFirst()
                .ifPresent(column -> order.append("t.").append(column).append(" desc nulls last, "));
        for (String column : List.of("exercise_id", "set_index", "line_order")) {
            if (source.fields().contains(column)) {
                order.append("t.").append(column).append(", ");
            }
        }
        if (source.fields().contains("created_at")) {
            order.append("t.created_at desc, ");
        }
        return order.toString();
    }

    /** Sets, feedback and workouts name their exercises, under the exercise source's own visibility rules. */
    private String exerciseNames(PersonalRecordSource source) {
        boolean one = source.name().equals("exercise_set") || source.name().equals("exercise_feedback");
        if (!one && !source.name().equals("workout_session")) {
            return "";
        }
        String where = visible(PersonalRecordSource.named("exercise"), "x", 5);
        return one
                ? ",(select x.name from exercise x where x.id = t.exercise_id and " + where + ") as exercise_name"
                : ",(select string_agg(x.name, ', ' order by x.order_index) from exercise x"
                        + " where x.workout_session_id = t.id and " + where + ") as exercise_names";
    }

    /** Atlas 1.4: not muted by the owner — a superseded fact is muted by the drift convention and stays history. */
    private static String promptVisible(String alias) {
        return "(" + alias + ".include_in_prompt or " + alias + ".superseded_by is not null)";
    }

    /** The narrative text sources: a row created inside a pause is invisible here. */
    private static final java.util.Set<String> PAUSE_HIDDEN = java.util.Set.of("journal_entry",
            "gratitude_entry", "decision_entry", "activity_log", "check_in", "sleep_log", "weight_log",
            "workout_session", "exercise", "exercise_set", "sport_session", "run_session_log", "daily_intention",
            "intention_focus");

    private String visible(PersonalRecordSource source, String alias, int depth) {
        String predicate = alias + ".is_deleted = false"
                + (source.shared() ? "" : " and " + alias + ".created_by = :user");
        if (!source.parentSource().isEmpty()) {
            String parentAlias = "p" + depth;
            var parent = PersonalRecordSource.named(source.parentSource());
            predicate += " and (" + alias + "." + source.parentColumn() + " is null or exists (select 1 from "
                    + parent.name() + " " + parentAlias + " where " + parentAlias + ".id = "
                    + alias + "." + source.parentColumn() + " and " + visible(parent, parentAlias, depth + 1) + "))";
        }
        if (source.name().equals("exercise_set") || source.name().equals("exercise_feedback")) {
            predicate += " and exists (select 1 from exercise e where e.id = " + alias
                    + ".exercise_id and e.created_by = :user and e.is_deleted = false)";
        }
        if (source.name().equals("ai_message")) {
            // mezo-tdabt ("ezt ne jegyezd meg" really forgets): this catalogue feeds the LLM (the
            // personal-record tool) and the reflection evidence (ObservationContextService), so a
            // forgotten turn is hidden here at the source — the blocked user row itself AND the
            // assistant reply paired with it (the reply usually restates what was said). Filtering
            // here rather than in each consumer keeps exists()/fetch() revalidation consistent too.
            // The forget REQUEST row is blocked as well, so it is hidden alike; the conversation's
            // own history window does not read through here and is unaffected.
            predicate += " and not " + alias + ".extraction_blocked and not (" + alias + ".role = 'assistant' and "
                    + MemorySourceVisibilitySql.forgottenTurn(alias, "user") + ")";
        }
        if (source.name().equals("pattern")) {
            // a forgotten observation is gone for every consumer; its events follow through the parent rule
            predicate += " and " + alias + ".status <> 'forgotten'";
        }
        if (PAUSE_HIDDEN.contains(source.name())) {
            // mezo-rrjxe ("Most ne tanulj"): text written inside a pause is paused material - no learning or
            // recall path may read it (this catalogue feeds the personal-record tool and the reflection evidence)
            predicate += " and " + LearningPauseSql.notPaused(alias, source.name());
        }
        if (source.name().equals("ai_message")) {
            predicate += " and not " + LearningPauseSql.turnPaused(alias);
        }
        if (source.name().equals("ritual_day")) {
            // the reflection text is written when the day closes - judged by closed_at
            predicate += " and not " + LearningPauseSql.pausedOrTainted(alias, "ritual_day", alias + ".closed_at");
        }
        if (source.name().equals("memory_item")) {
            predicate += " and " + alias + ".state = 'active' and " + MemorySourceVisibilitySql.predicate(alias, "user");
        }
        return predicate;
    }

    private String dateExpression(PersonalRecordSource source, String alias) {
        if (source.dateColumn().isEmpty()) return "null::date";
        if (source.dateColumn().contains(".")) {
            var parts = source.dateColumn().split("\\.");
            return "(select d." + parts[1] + " from " + parts[0] + " d where d.id = "
                    + alias + "." + source.parentColumn() + ")";
        }
        return alias + "." + source.dateColumn();
    }
}
