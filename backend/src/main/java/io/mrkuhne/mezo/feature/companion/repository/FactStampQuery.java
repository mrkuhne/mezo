package io.mrkuhne.mezo.feature.companion.repository;

import java.util.Collection;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 3.2 (mezo-r36n9.485.10, the stale-input guard): a stamp of everything about a fact its owner can change —
 * the wording, the category, the prompt seat, the successor link, the validity window, the confirmation and mute times, deletion. A
 * background writer takes the stamps of the facts it read BEFORE its slow step (a model call) and compares them again
 * in the transaction that writes: a different stamp means the owner (or a forget) was there in between, and the
 * write is refused. Reinforcement counters are not part of it: they are the background's own bookkeeping.
 *
 * <p>Read by SQL, never through the persistence context: an entity loaded earlier in the transaction would answer
 * with its own stale copy.
 */
@Repository
@RequiredArgsConstructor
public class FactStampQuery {

    private static final String STAMP = "md5(concat_ws('|', f.fact_text, f.category, f.include_in_prompt, f.is_deleted,"
            + " coalesce(f.superseded_by::text, ''), coalesce(f.valid_from::text, ''), coalesce(f.valid_to::text, ''),"
            + " coalesce(f.owner_confirmed_at::text, ''), coalesce(f.muted_at::text, ''), coalesce(f.muted_reason, '')))";

    private final NamedParameterJdbcTemplate jdbc;

    /** fact id → stamp, for the owner's facts among {@code ids} that still exist (a hard-deleted one is absent). */
    public Map<UUID, String> stamps(UUID owner, Collection<UUID> ids) {
        return read(owner, ids, false);
    }

    /**
     * Every fact of the owner, stamped. A background step that reads a whole work list takes this BEFORE it loads the
     * list: a change that lands between the two reads then shows as a stale stamp and the write is refused, instead
     * of slipping through as "the stamp already knows the new text, the model judged the old one".
     */
    public Map<UUID, String> stampsOf(UUID owner) {
        Map<UUID, String> out = new HashMap<>();
        jdbc.query("select f.id, " + STAMP + " as stamp from knowledge_fact f where f.created_by = :owner",
                new MapSqlParameterSource("owner", owner),
                rs -> {
                    out.put(rs.getObject("id", UUID.class), rs.getString("stamp"));
                });
        return out;
    }

    /**
     * Whether every fact of {@code expected} still carries its stamp — and locks those rows until the caller's
     * transaction ends, so an owner's change cannot slip in between this check and the write.
     */
    public boolean unchanged(UUID owner, Map<UUID, String> expected) {
        return expected.isEmpty() || read(owner, expected.keySet(), true).equals(expected);
    }

    private Map<UUID, String> read(UUID owner, Collection<UUID> ids, boolean lock) {
        Map<UUID, String> out = new HashMap<>();
        if (ids.isEmpty()) {
            return out;
        }
        jdbc.query("select f.id, " + STAMP + " as stamp from knowledge_fact f where f.created_by = :owner"
                        + " and f.id in (:ids)" + (lock ? " order by f.id for update" : ""),
                new MapSqlParameterSource("owner", owner).addValue("ids", ids),
                rs -> {
                    out.put(rs.getObject("id", UUID.class), rs.getString("stamp"));
                });
        return out;
    }
}
