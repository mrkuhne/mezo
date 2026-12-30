package io.mrkuhne.mezo.feature.companion.repository;

import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 3.2 (mezo-r36n9.485.10, {@code background-synthesis}): the ledger of what each background step last saw —
 * {@code memory_synthesis_state}, one row per owner, step and scope. Never any user text: the value is a digest (or a
 * day). A step writes its digest in the transaction that writes its output, so the two cannot drift apart.
 */
@Repository
@RequiredArgsConstructor
public class MemorySynthesisStateQuery {

    public static final String STEP_WEEK = "week_summary";
    public static final String STEP_MONTH = "month_summary";
    public static final String STEP_MERGE = "fact_merge";
    public static final String STEP_ENDED_FACTS = "ended_facts";

    private final NamedParameterJdbcTemplate jdbc;

    /** What the step last saw for this scope; empty when it never ran for it. */
    public Optional<String> lastSeen(UUID owner, String step, String scope) {
        return jdbc.queryForList("select input_digest from memory_synthesis_state where created_by = :owner"
                        + " and step = :step and scope_key = :scope", parameters(owner, step, scope), String.class)
                .stream().findFirst();
    }

    /** Records what the step saw (insert or replace). */
    public void record(UUID owner, String step, String scope, String digest) {
        jdbc.update("insert into memory_synthesis_state (created_by, step, scope_key, input_digest, done_at)"
                + " values (:owner, :step, :scope, :digest, now())"
                + " on conflict (created_by, step, scope_key) do update set input_digest = excluded.input_digest,"
                + " done_at = excluded.done_at", parameters(owner, step, scope).addValue("digest", digest));
    }

    /** In place of a digest: the scope is owed a rebuild (its input changed or went away and no new text exists yet). */
    public static final String OWED = "owed";

    /** The scopes of a step still owed a rebuild, oldest first. */
    public java.util.List<String> owed(UUID owner, String step) {
        return jdbc.queryForList("select scope_key from memory_synthesis_state where created_by = :owner"
                        + " and step = :step and input_digest = :owed order by scope_key",
                new MapSqlParameterSource("owner", owner).addValue("step", step).addValue("owed", OWED), String.class);
    }

    /** The scope no longer exists (a rung with no days left): the next writer starts clean. */
    public void forget(UUID owner, String step, String scope) {
        jdbc.update("delete from memory_synthesis_state where created_by = :owner and step = :step"
                + " and scope_key = :scope", parameters(owner, step, scope));
    }

    /** The first synthesis night only takes stock: a summary written before 3.2 gets its digest, nothing is rewritten. */
    public void stockDailyDigest(UUID owner, UUID summaryId, String seen, String digest) {
        jdbc.update("update daily_summary set input_digest = :digest where created_by = :owner and id = :id"
                        + " and input_digest is not distinct from cast(:seen as varchar)",
                new MapSqlParameterSource("owner", owner).addValue("id", summaryId).addValue("seen", seen)
                        .addValue("digest", digest));
    }

    /** The owner's facts whose validity ended on a day in {@code [since, before)} ({@code since} null = any earlier day). */
    public java.util.List<UUID> factsEndedBetween(UUID owner, java.time.LocalDate since, java.time.LocalDate before, int limit) {
        return factsEndedBetween(owner, since, before, limit, 0);
    }

    /** {@link #factsEndedBetween(UUID, java.time.LocalDate, java.time.LocalDate, int)} from the {@code offset}th row on (stable order). */
    public java.util.List<UUID> factsEndedBetween(UUID owner, java.time.LocalDate since, java.time.LocalDate before,
                                                  int limit, int offset) {
        return jdbc.queryForList("select id from knowledge_fact where created_by = :owner and not is_deleted"
                        + " and valid_to is not null and valid_to < :before"
                        + (since == null ? "" : " and valid_to >= :since")
                        + " order by valid_to, id limit :limit offset :offset",
                new MapSqlParameterSource("owner", owner).addValue("before", before).addValue("since", since)
                        .addValue("limit", limit).addValue("offset", offset), UUID.class);
    }

    private static MapSqlParameterSource parameters(UUID owner, String step, String scope) {
        return new MapSqlParameterSource("owner", owner).addValue("step", step).addValue("scope", scope);
    }
}
