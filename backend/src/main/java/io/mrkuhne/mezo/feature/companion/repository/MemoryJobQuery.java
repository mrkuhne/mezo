package io.mrkuhne.mezo.feature.companion.repository;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 2.4 (mezo-r36n9.485.8, {@code durable-jobs}): the {@code memory_job} rows — post-turn memory work that must
 * survive a restart. Every status change is one conditional {@code UPDATE}, so two runners (the after-commit fast path
 * and the recovery sweep) can never both own a job: whoever's update matched owns it. Times come from the caller's
 * clock (the recovery is tested clock-driven); {@code created_at} is the database's.
 */
@Repository
@RequiredArgsConstructor
public class MemoryJobQuery {

    public static final String PENDING = "pending";
    public static final String RUNNING = "running";
    public static final String DONE = "done";
    public static final String FAILED = "failed";
    public static final String ABANDONED = "abandoned";

    /** A job as the runners see it — never any user text. */
    public record Job(UUID id, UUID owner, String kind, UUID sourceId, UUID refId, String payload, String status,
                      int attempts) {
    }

    private static final RowMapper<Job> JOB = (rs, i) -> new Job(rs.getObject("id", UUID.class),
            rs.getObject("created_by", UUID.class), rs.getString("kind"), rs.getObject("source_id", UUID.class),
            rs.getObject("ref_id", UUID.class), rs.getString("payload"), rs.getString("status"), rs.getInt("attempts"));

    private static final String COLUMNS = "id, created_by, kind, source_id, ref_id, payload::text as payload, status,"
            + " attempts";

    private final NamedParameterJdbcTemplate jdbc;

    /** Writes the job unless one exists for (kind, source); returns whether a row was written. */
    public boolean insert(UUID owner, String kind, UUID sourceId, UUID refId, String payloadJson) {
        return jdbc.update("insert into memory_job (created_by, kind, source_id, ref_id, payload)"
                        + " values (:owner, :kind, :source, :ref, cast(:payload as jsonb))"
                        + " on conflict on constraint uq_memory_job_kind_source do nothing",
                new MapSqlParameterSource("owner", owner).addValue("kind", kind).addValue("source", sourceId)
                        .addValue("ref", refId).addValue("payload", payloadJson)) > 0;
    }

    public Optional<Job> find(String kind, UUID sourceId) {
        return jdbc.query("select " + COLUMNS + " from memory_job where kind = :kind and source_id = :source",
                new MapSqlParameterSource("kind", kind).addValue("source", sourceId), JOB).stream().findFirst();
    }

    /** The fast path: a fresh {@code pending} job becomes {@code running} (attempt 1). Empty if it is not pending. */
    public Optional<Job> claimPending(String kind, UUID sourceId, Instant now) {
        return jdbc.query("update memory_job set status = 'running', attempts = attempts + 1, updated_at = :now"
                        + " where kind = :kind and source_id = :source and status = 'pending' returning " + COLUMNS,
                new MapSqlParameterSource("kind", kind).addValue("source", sourceId).addValue("now", ts(now)), JOB)
                .stream().findFirst();
    }

    /** The sweep's due predicate (also re-checked inside the claim, so a job that changed in between is left). */
    private static final String DUE = "((status = 'pending' and created_at < :pending)"
            + " or (status = 'failed' and next_attempt_at <= :now)"
            + " or (status = 'running' and updated_at < :stale))";

    /**
     * The sweep: takes job {@code id} if it is still due and has attempts left. {@code SKIP LOCKED}: a row another
     * runner is changing is left alone.
     */
    public Optional<Job> claimDue(UUID id, Instant now, Instant pendingBefore, Instant staleBefore, int maxAttempts) {
        return jdbc.query("update memory_job set status = 'running', attempts = attempts + 1, updated_at = :now"
                        + " where id = (select id from memory_job where id = :id and attempts < :max and " + DUE
                        + " for update skip locked) returning " + COLUMNS,
                new MapSqlParameterSource("id", id).addValue("now", ts(now)).addValue("pending", ts(pendingBefore))
                        .addValue("stale", ts(staleBefore)).addValue("max", maxAttempts), JOB)
                .stream().findFirst();
    }

    /**
     * The ids due for the sweep: forgets first (a lost forget must reach its vetoes before a lost turn of the same
     * owner is replayed against them), then oldest first. Only jobs with attempts left.
     */
    public List<UUID> due(Instant now, Instant pendingBefore, Instant staleBefore, int maxAttempts, int limit) {
        return jdbc.queryForList("select id from memory_job where attempts < :max and " + DUE
                        + " order by (kind = 'FORGET_PROPAGATION') desc, created_at limit :limit",
                new MapSqlParameterSource("now", ts(now)).addValue("pending", ts(pendingBefore))
                        .addValue("stale", ts(staleBefore)).addValue("max", maxAttempts).addValue("limit", limit),
                UUID.class);
    }

    /** A job whose runner died on its last attempt (a crash, not a caught failure) is abandoned, not retried. */
    public int abandonExhausted(Instant now, Instant staleBefore, int maxAttempts) {
        return jdbc.update("update memory_job set status = 'abandoned', next_attempt_at = null,"
                        + " last_error = coalesce(last_error, 'runner lost'), updated_at = :now"
                        + " where status = 'running' and updated_at < :stale and attempts >= :max",
                new MapSqlParameterSource("now", ts(now)).addValue("stale", ts(staleBefore))
                        .addValue("max", maxAttempts));
    }

    /**
     * A running job finished. Fenced by the attempt that claimed it: a slow earlier runner never finishes a later
     * claim's run. A job already done (its write transaction marked it) stays done.
     */
    public void complete(UUID id, int attempt, Instant now) {
        jdbc.update("update memory_job set status = 'done', last_error = null, next_attempt_at = null,"
                + " updated_at = :now where id = :id and status = 'running' and attempts = :attempt",
                new MapSqlParameterSource("id", id).addValue("now", ts(now)).addValue("attempt", attempt));
    }

    /** A running job's attempt failed: retried at {@code nextAttemptAt}, or {@code abandoned} when that is null. */
    public void fail(UUID id, int attempt, Instant now, Instant nextAttemptAt, String error) {
        jdbc.update("update memory_job set status = :status, next_attempt_at = :next, last_error = :error,"
                        + " updated_at = :now where id = :id and status = 'running' and attempts = :attempt",
                new MapSqlParameterSource("id", id).addValue("now", ts(now)).addValue("attempt", attempt)
                        .addValue("status", nextAttemptAt == null ? ABANDONED : FAILED)
                        .addValue("next", ts(nextAttemptAt)).addValue("error", error));
    }

    /**
     * Inside the consumer's write transaction: marks the job done together with what the job wrote. Returns
     * {@code true} when this transaction may write — the job was not done yet, or there is no job for the source
     * (a turn from before the switch). {@code false}: an earlier run already wrote this turn's output. The row lock
     * taken here makes a concurrent second writer wait and then see {@code done}.
     */
    public boolean markWritten(String kind, UUID sourceId, Instant now) {
        int updated = jdbc.update("update memory_job set status = 'done', next_attempt_at = null, last_error = null,"
                        + " updated_at = :now where kind = :kind and source_id = :source and status <> 'done'",
                new MapSqlParameterSource("kind", kind).addValue("source", sourceId).addValue("now", ts(now)));
        return updated > 0 || find(kind, sourceId).isEmpty();
    }

    /**
     * Atlas 2.3 follow-up (mezo-r36n9.485.29): merges {@code payloadJson} into the job's payload (replacing a key it
     * already has, so a replay never adds up) — counts only, no user text. Leaves status and times alone. Returns
     * whether a job row existed.
     */
    public boolean recordOutcome(String kind, UUID sourceId, String payloadJson) {
        return jdbc.update("update memory_job set payload = coalesce(payload, '{}'::jsonb) || cast(:payload as jsonb)"
                        + " where kind = :kind and source_id = :source",
                new MapSqlParameterSource("kind", kind).addValue("source", sourceId)
                        .addValue("payload", payloadJson)) > 0;
    }

    /** Retention: done jobs older than {@code doneBefore} and abandoned ones older than {@code abandonedBefore}. */
    public int purge(Instant doneBefore, Instant abandonedBefore) {
        return jdbc.update("delete from memory_job where (status = 'done' and updated_at < :done)"
                        + " or (status = 'abandoned' and updated_at < :abandoned)",
                new MapSqlParameterSource("done", ts(doneBefore)).addValue("abandoned", ts(abandonedBefore)));
    }

    private static Timestamp ts(Instant instant) {
        return instant == null ? null : Timestamp.from(instant);
    }
}
