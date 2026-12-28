package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemorySourceVisibilitySql;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 1.3 (mezo-r36n9.485.3, {@code forget-v2}): the writes that carry a forget into derived rows — the summaries
 * that quote forgotten chat material — and the semantic veto's vectors. Soft
 * deletes only; every statement is scoped to one owner.
 */
@Repository
@RequiredArgsConstructor
public class ForgetPropagationQuery {

    private final NamedParameterJdbcTemplate jdbc;

    /** A summarised period whose stored text was stale-marked: regenerate it (week before month). */
    public record Period(String granularity, LocalDate periodStart) {
    }

    /** Daily summaries of {@code days} are hidden (soft-deleted); returns the days that had one. */
    public List<LocalDate> staleDailySummaries(UUID owner, Collection<LocalDate> days) {
        if (days.isEmpty()) {
            return List.of();
        }
        return jdbc.queryForList("update daily_summary set is_deleted = true where created_by = :owner and not is_deleted"
                        + " and summary_date in (:days) returning summary_date",
                new MapSqlParameterSource("owner", owner).addValue("days", days), LocalDate.class);
    }

    /**
     * Runs {@code work} holding a per-owner session advisory lock, so two quick forgets of one owner propagate one
     * after the other: otherwise a regeneration reading the day before the second forget committed would rewrite the
     * second forget's text into a summary nothing marks stale again. The lock lives on one pooled connection held for
     * the duration; the work itself uses its own transactions. Works across replicas.
     */
    public void underOwnerLock(UUID owner, Runnable work) {
        jdbc.getJdbcTemplate().execute((org.springframework.jdbc.core.ConnectionCallback<Void>) connection -> {
            lock(connection, "select pg_advisory_lock(hashtext('atlas-forget'), hashtext(?))", owner);
            try {
                work.run();
            } finally {
                lock(connection, "select pg_advisory_unlock(hashtext('atlas-forget'), hashtext(?))", owner);
            }
            return null;
        });
    }

    private static void lock(java.sql.Connection connection, String sql, UUID owner) throws java.sql.SQLException {
        try (var statement = connection.prepareStatement(sql)) {
            statement.setString(1, owner.toString());
            statement.execute();
        }
    }

    /** Week and month rungs covering any of {@code days} are hidden (soft-deleted); returns them, weeks first. A month
     *  is built from the weeks whose Monday falls in it, so a day's month AND its week's month are both stale. */
    public List<Period> stalePeriodSummaries(UUID owner, Collection<LocalDate> days) {
        if (days.isEmpty()) {
            return List.of();
        }
        String sql = """
                update period_summary p set is_deleted = true
                where p.created_by = :owner and not p.is_deleted and exists (select 1 from unnest(cast(:days as date[])) d(day)
                  where (p.granularity = 'week' and d.day between p.period_start and p.period_start + 6)
                     or (p.granularity = 'month' and (date_trunc('month', d.day)::date = p.period_start
                         or date_trunc('month', date_trunc('week', d.day))::date = p.period_start)))
                returning p.granularity, p.period_start
                """;
        List<Period> periods = jdbc.query(sql, new MapSqlParameterSource("owner", owner)
                        .addValue("days", days.stream().map(java.sql.Date::valueOf).toArray(java.sql.Date[]::new)),
                (rs, row) -> new Period(rs.getString("granularity"), rs.getObject("period_start", LocalDate.class)));
        return periods.stream()
                .sorted(java.util.Comparator.comparing((Period p) -> !"week".equals(p.granularity()))
                        .thenComparing(Period::periodStart))
                .toList();
    }

    /** Atlas 3.2: one rung is hidden (soft-deleted) because what it was condensed from changed; whether it existed. */
    public boolean hidePeriod(UUID owner, Period period) {
        return jdbc.update("update period_summary set is_deleted = true where created_by = :owner and not is_deleted"
                        + " and granularity = :granularity and period_start = :start",
                new MapSqlParameterSource("owner", owner).addValue("granularity", period.granularity())
                        .addValue("start", period.periodStart())) > 0;
    }

    /**
     * A stale week/month rung is replaced, not revived: {@code uq_period_summary} is a full unique constraint (a
     * soft-deleted rung would block the regenerated one), so the hidden row and its legacy vector are removed for good
     * right before the rung is written again. Its canonical memory items were already suppressed (vectors gone).
     */
    public void dropStalePeriod(UUID owner, Period period) {
        var parameters = new MapSqlParameterSource("owner", owner).addValue("granularity", period.granularity())
                .addValue("start", period.periodStart());
        // Its canonical items too, here and not only in the orphan sweep: once the row is gone the visibility rule has
        // nothing left to hide them by (a rung dropped by the self-heal in PeriodSummaryService had no sweep before).
        jdbc.update("""
                with gone as (select p.id from period_summary p where p.created_by = :owner and p.is_deleted
                    and p.granularity = :granularity and p.period_start = :start),
                  items as (update memory_item i set state = 'suppressed' from gone where i.created_by = :owner
                    and i.source_id = gone.id and i.source_kind in ('weekly_summary', 'monthly_summary')
                    and i.state = 'active' returning i.id)
                delete from memory_vector v using items where v.created_by = :owner and v.memory_item_id = items.id
                """, parameters);
        jdbc.update("delete from memory_embedding e using period_summary p where e.created_by = :owner"
                + " and e.ref_id = p.id and e.kind in ('weekly_summary', 'monthly_summary') and p.created_by = :owner"
                + " and p.is_deleted and p.granularity = :granularity and p.period_start = :start", parameters);
        jdbc.update("delete from period_summary where created_by = :owner and is_deleted and granularity = :granularity"
                + " and period_start = :start", parameters);
    }

    /**
     * Atlas 5.2b (single-store): the legacy rows of every source that is hidden (forgotten, deleted, written in a
     * pause) or whose memory is suppressed are removed for good; how many. With one store nothing refreshes or hides a
     * legacy row any more, so a forgotten turn written before the switch would keep its text there until the table is
     * dropped (5.2c). The source decides, not only its memory item: a turn that never had one (its projection failed)
     * is forgotten all the same (Atlas 5.3). Run after the suppression step of a forget, and every night.
     */
    public int dropLegacyRowsOfSuppressedSources(UUID owner) {
        return jdbc.update("delete from memory_embedding where created_by = :owner and id in (select l.id from"
                + " (select e.id, e.kind as source_kind, e.ref_id as source_id from memory_embedding e"
                + " where e.created_by = :owner) l where not (" + MemorySourceVisibilitySql.predicate("l", "owner")
                + ") or exists (select 1 from memory_item i where i.created_by = :owner"
                + " and i.source_kind = l.source_kind and i.source_id = l.source_id"
                + " and i.chunk_index = 0 and i.state = 'suppressed'))", new MapSqlParameterSource("owner", owner));
    }

    /** Stores the embedding of the {@code fact_text} veto with {@code vetoKey}; returns whether a row took it. */
    public boolean storeVetoVector(UUID owner, String vetoKey, float[] vector, String version) {
        return jdbc.update("update memory_forget_veto set embedding = cast(:v as vector), embedding_version = :version"
                        + " where created_by = :owner and not is_deleted and domain = :domain and veto_key = :key"
                        + " and (embedding is null or embedding_version is distinct from :version)",
                new MapSqlParameterSource("owner", owner).addValue("v", PgVectorLiteral.of(vector))
                        .addValue("version", version).addValue("domain", MemoryForgetVetoEntity.DOMAIN_FACT_TEXT).addValue("key", vetoKey)) > 0;
    }

    /** Atlas 2.4: the ids of the owner's {@code fact_text} vetoes with these keys (a forget's job carries ids, never text). */
    public List<UUID> vetoIds(UUID owner, Collection<String> vetoKeys) {
        if (vetoKeys.isEmpty()) {
            return List.of();
        }
        return jdbc.queryForList("select id from memory_forget_veto where created_by = :owner and not is_deleted"
                        + " and domain = :domain and veto_key in (:keys) order by created_at",
                new MapSqlParameterSource("owner", owner).addValue("domain", MemoryForgetVetoEntity.DOMAIN_FACT_TEXT)
                        .addValue("keys", vetoKeys), UUID.class);
    }

    /**
     * Atlas 2.4: the keys of the vetoes {@code ids} that still have no vector of {@code version} — a lost forget's
     * texts. Only the forget's own vetoes: a plain inbox rejection has no vector on purpose (it must never hide a
     * message), so it is never embedded here.
     */
    public List<String> vetoKeysWithoutVector(UUID owner, Collection<UUID> ids, String version) {
        if (ids.isEmpty()) {
            return List.of();
        }
        return jdbc.queryForList("select veto_key from memory_forget_veto where created_by = :owner and not is_deleted"
                        + " and domain = :domain and id in (:ids)"
                        + " and (embedding is null or embedding_version is distinct from :version) order by created_at",
                new MapSqlParameterSource("owner", owner).addValue("domain", MemoryForgetVetoEntity.DOMAIN_FACT_TEXT)
                        .addValue("ids", ids).addValue("version", version), String.class);
    }

    /**
     * Atlas memória B3 (mezo-r36n9.485.23): the keys of the owner's {@code fact_text} vetoes that carry no vector of
     * {@code version} — a rejected proposal's (no vector on purpose) and a forget whose embedding step failed or has
     * not run. The decision engine compares a new candidate to these texts so a paraphrase is never auto-learned.
     */
    public List<String> vetoKeysWithoutVector(UUID owner, String version) {
        return jdbc.queryForList("select veto_key from memory_forget_veto where created_by = :owner and not is_deleted"
                        + " and domain = :domain and (embedding is null or embedding_version is distinct from :version)"
                        + " order by created_at desc",
                new MapSqlParameterSource("owner", owner).addValue("domain", MemoryForgetVetoEntity.DOMAIN_FACT_TEXT)
                        .addValue("version", version), String.class);
    }

    /** Whether the owner has any veto vector of this generation (the cheap check before an embedding call). */
    public boolean hasVetoVectors(UUID owner, String version) {
        return Boolean.TRUE.equals(jdbc.queryForObject("select exists (select 1 from memory_forget_veto where created_by ="
                        + " :owner and not is_deleted and embedding is not null and embedding_version = :version)",
                new MapSqlParameterSource("owner", owner).addValue("version", version), Boolean.class));
    }

    /** The highest cosine similarity of {@code vector} to the owner's veto vectors of this generation. */
    public double maxVetoSimilarity(UUID owner, float[] vector, String version) {
        Double best = jdbc.queryForObject("select max(1 - (embedding <=> cast(:v as vector))) from memory_forget_veto"
                        + " where created_by = :owner and not is_deleted and embedding is not null"
                        + " and embedding_version = :version",
                new MapSqlParameterSource("owner", owner).addValue("v", PgVectorLiteral.of(vector))
                        .addValue("version", version), Double.class);
        return best == null ? 0 : best;
    }

    /** Atlas 4.5: the owner's forgotten texts (veto keys) whose vector is at least this close to {@code vector}. */
    public List<String> vetoTextsAtLeast(UUID owner, float[] vector, String version, double similarity) {
        return jdbc.queryForList("select veto_key from memory_forget_veto where created_by = :owner and not is_deleted"
                        + " and embedding is not null and embedding_version = :version"
                        + " and 1 - (embedding <=> cast(:v as vector)) >= :similarity",
                new MapSqlParameterSource("owner", owner).addValue("v", PgVectorLiteral.of(vector))
                        .addValue("version", version).addValue("similarity", similarity), String.class);
    }
}
