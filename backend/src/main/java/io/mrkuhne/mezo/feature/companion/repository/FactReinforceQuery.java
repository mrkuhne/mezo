package io.mrkuhne.mezo.feature.companion.repository;

import java.time.Instant;
import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 3.2 residual (mezo-r36n9.485.31): the nightly pattern detection's reinforcement of a promoted fact as ONE
 * guarded {@code UPDATE}. Every condition the owner can change lives in the {@code WHERE} clause, and only the two
 * counters are written, so an edit, mute, forget or supersession that lands between the detection's read and its
 * write is neither overwritten (the old read-modify-save rewrote the whole row) nor strengthened.
 */
@Repository
@RequiredArgsConstructor
public class FactReinforceQuery {

    /** What a reinforcement produced: the new count and the fact's text (for the announcement). */
    public record Reinforced(int count, String factText) {
    }

    private final NamedParameterJdbcTemplate jdbc;

    /**
     * Bumps the fact's reinforcement when it is still the owner's, current on {@code today}, in the prompt, not muted,
     * not replaced, and not reinforced after {@code cooldownFloor}. Empty when any of that no longer holds.
     */
    public Optional<Reinforced> reinforce(UUID owner, UUID factId, LocalDate today, Instant cooldownFloor, Instant now) {
        return jdbc.query("update knowledge_fact set reinforcement_count = reinforcement_count + 1,"
                        + " last_reinforced_at = :now"
                        + " where id = :id and created_by = :owner and not is_deleted and include_in_prompt"
                        + " and muted_at is null and superseded_by is null"
                        + " and (valid_from is null or valid_from <= :today) and (valid_to is null or valid_to >= :today)"
                        + " and (last_reinforced_at is null or last_reinforced_at <= :floor)"
                        + " returning reinforcement_count, fact_text",
                new MapSqlParameterSource("id", factId).addValue("owner", owner).addValue("today", today)
                        .addValue("floor", java.sql.Timestamp.from(cooldownFloor))
                        .addValue("now", java.sql.Timestamp.from(now)),
                rs -> rs.next() ? Optional.of(new Reinforced(rs.getInt("reinforcement_count"), rs.getString("fact_text")))
                        : Optional.<Reinforced>empty());
    }
}
