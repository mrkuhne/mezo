package io.mrkuhne.mezo.feature.companion.repository;

import java.time.Instant;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 3.3 (mezo-r36n9.485.11): {@code knowledge_fact_revision} — the wording a fact had before an in-place rewrite
 * (an accepted correction / refinement, or the Tudás editor). Rows are personal text: they are hard-deleted when their
 * fact is forgotten, and no reader returns them without the forget checks of {@code FactHistoryService}.
 */
@Repository
@RequiredArgsConstructor
public class FactRevisionQuery {

    public static final String KIND_CORRECTED = "corrected";
    public static final String KIND_REFINED = "refined";
    public static final String KIND_EDITED = "edited";

    /** One stored earlier wording. */
    public record Revision(UUID id, UUID factId, String textBefore, LocalDate validFromBefore, String kind,
                           Instant changedAt) {}

    private final NamedParameterJdbcTemplate jdbc;

    /**
     * Stores one revision. {@code candidateId} (nullable) is the proposal behind it: the same proposal never leaves a
     * second row on the same fact.
     *
     * @return true when a row was written
     */
    public boolean insert(UUID owner, UUID factId, String textBefore, LocalDate validFromBefore, String kind,
                          UUID candidateId) {
        return jdbc.update("insert into knowledge_fact_revision (fact_id, created_by, text_before, valid_from_before,"
                        + " change_kind, source_candidate_id, changed_at)"
                        + " values (:fact, :owner, :text, :validFrom, :kind, :candidate, clock_timestamp())"
                        + " on conflict (fact_id, source_candidate_id) where source_candidate_id is not null do nothing",
                new MapSqlParameterSource("owner", owner).addValue("fact", factId).addValue("text", textBefore)
                        .addValue("validFrom", validFromBefore).addValue("kind", kind)
                        .addValue("candidate", candidateId)) > 0;
    }

    /** Every revision of the owner's still existing facts, oldest first. */
    public List<Revision> of(UUID owner) {
        return jdbc.query("select r.id, r.fact_id, r.text_before, r.valid_from_before, r.change_kind, r.changed_at"
                        + " from knowledge_fact_revision r join knowledge_fact f on f.id = r.fact_id"
                        + " where r.created_by = :owner and f.created_by = :owner and f.is_deleted = false"
                        + " order by r.changed_at, r.id",
                new MapSqlParameterSource("owner", owner), (rs, i) -> new Revision(
                        rs.getObject("id", UUID.class), rs.getObject("fact_id", UUID.class),
                        rs.getString("text_before"), rs.getObject("valid_from_before", LocalDate.class),
                        rs.getString("change_kind"), rs.getTimestamp("changed_at").toInstant()));
    }

    /** A forgotten fact takes every earlier wording with it (hard delete). */
    public int deleteOfFact(UUID owner, UUID factId) {
        return jdbc.update("delete from knowledge_fact_revision where created_by = :owner and fact_id = :fact",
                new MapSqlParameterSource("owner", owner).addValue("fact", factId));
    }

    /** Hands every revision of {@code from} to {@code to}; one whose proposal already left a row there stays behind. */
    public int moveToFact(UUID owner, UUID from, UUID to) {
        return jdbc.update("update knowledge_fact_revision r set fact_id = :to where r.created_by = :owner"
                        + " and r.fact_id = :from and not exists (select 1 from knowledge_fact_revision t"
                        + " where t.fact_id = :to and t.source_candidate_id = r.source_candidate_id)",
                new MapSqlParameterSource("owner", owner).addValue("from", from).addValue("to", to));
    }

    public int delete(UUID owner, Collection<UUID> ids) {
        if (ids.isEmpty()) {
            return 0;
        }
        return jdbc.update("delete from knowledge_fact_revision where created_by = :owner and id in (:ids)",
                new MapSqlParameterSource("owner", owner).addValue("ids", ids));
    }

    /**
     * Of {@code factIds}, the facts the owner closed: an accepted ARCHIVE proposal points at them. Asked only for
     * ended facts, so a chat turn with none never reads the proposals.
     */
    public Set<UUID> closedAmong(UUID owner, Collection<UUID> factIds) {
        if (factIds.isEmpty()) {
            return Set.of();
        }
        return Set.copyOf(jdbc.query("select distinct target_fact_id from learned_fact where created_by = :owner"
                        + " and is_deleted = false and decision = 'ARCHIVE' and target_fact_id in (:ids)"
                        + " and user_decision in ('accept', 'refine', 'auto')",
                new MapSqlParameterSource("owner", owner).addValue("ids", factIds),
                (rs, i) -> rs.getObject("target_fact_id", UUID.class)));
    }

    /** The heal: revisions whose fact was soft-deleted (a forget that could not finish, or a purge). */
    public int deleteOrphans(UUID owner) {
        return jdbc.update("delete from knowledge_fact_revision r using knowledge_fact f"
                        + " where r.created_by = :owner and f.id = r.fact_id and f.is_deleted = true",
                new MapSqlParameterSource("owner", owner));
    }
}
