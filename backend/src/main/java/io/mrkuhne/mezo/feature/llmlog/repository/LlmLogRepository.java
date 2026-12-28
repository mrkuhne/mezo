package io.mrkuhne.mezo.feature.llmlog.repository;

import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import io.mrkuhne.mezo.feature.llmlog.entity.CallStatus;
import io.mrkuhne.mezo.feature.llmlog.entity.LlmLogEntity;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * Write-and-read-back access to the INSERT-only {@code llm_log_history} audit table (mezo-2zyu).
 * Retention scrubbing: {@link #scrubPayloadsOlderThan} (mezo-1y3p).
 */
public interface LlmLogRepository extends JpaRepository<LlmLogEntity, UUID> {

    List<LlmLogEntity> findByCreatedByAndFeatureAndOperationAndCreatedAtAfterOrderByCreatedAtDesc(
            UUID createdBy, String feature, String operation, Instant since,
            org.springframework.data.domain.Pageable pageable);


    /**
     * Call count + summed cost of every audit row written at or after {@code since} (mezo-h3gb) —
     * the single primitive behind the day/week/month summary, called once per period start.
     *
     * <p>Deliberately NOT filtered by {@code created_by}: cron- and async-written rows carry a null
     * owner, and a user filter would silently drop the highest-volume traffic from the cost report.
     *
     * <p>An ungrouped aggregate always yields exactly one row, so the result is never null: on an
     * empty period it is {@code (0, null)} — {@code sum} over no priced row is SQL NULL, and that
     * null is carried out verbatim rather than coalesced to 0.
     */
    @Query("""
        select new io.mrkuhne.mezo.feature.llmlog.repository.LlmUsageAggregate(
            count(l), sum(l.costUsd))
        from LlmLogEntity l
        where l.createdAt >= :since
        """)
    LlmUsageAggregate aggregateSince(@Param("since") Instant since);

    /**
     * Call count + summed cost over a BOUNDED window {@code [since, until)} (mezo-pfdv) — the
     * previous-month-to-same-day comparator, the only usage read here that needs an upper bound
     * as well as a lower one. Same null-cost semantics as {@link #aggregateSince}: an empty or
     * all-unpriced window reports {@code costUsd = null}, never a confident 0.
     */
    @Query("""
        select new io.mrkuhne.mezo.feature.llmlog.repository.LlmUsageAggregate(
            count(l), sum(l.costUsd))
        from LlmLogEntity l
        where l.createdAt >= :since and l.createdAt < :until
        """)
    LlmUsageAggregate aggregateBetween(@Param("since") Instant since, @Param("until") Instant until);

    /** Per-user napi rollup (mezo-qw37.7) — a Memória/Audit panel csak a saját hívásait látja;
     *  a created_by IS NULL sorok (S6 előtti cron-forgalom) senkihez sem tartoznak. */
    @Query(value = """
        select (l.created_at at time zone :zone)::date as "day",
               count(*) as "calls",
               coalesce(sum(l.prompt_tokens), 0) as "inputTokens",
               coalesce(sum(coalesce(l.candidates_tokens, 0) + coalesce(l.thoughts_tokens, 0)), 0) as "outputTokens",
               sum(l.cost_usd) as "costUsd"
        from llm_log_history l
        where l.created_at >= :since and l.created_by = :userId
        group by 1
        order by 1
        """, nativeQuery = true)
    List<LlmDailyAggregate> aggregatePerDaySinceForUser(@Param("since") Instant since,
            @Param("zone") String zone, @Param("userId") UUID userId);

    /**
     * Per-status slice of a period (mezo-uakh) — call count, cost sum, unpriced count and the
     * prompt/cached token sums (mezo-ozri.5) in ONE grouped pass. Deliberately NOT filtered by {@code created_by}: cron- and stream-written rows
     * carry a null owner, and an ownership filter would hide the highest-volume traffic.
     */
    @Query("""
        select new io.mrkuhne.mezo.feature.llmlog.repository.LlmStatusRow(
            l.status, count(l), sum(l.costUsd),
            sum(case when l.costUsd is null then 1L else 0L end),
            coalesce(sum(coalesce(l.promptTokens, 0)), 0L),
            coalesce(sum(coalesce(l.cachedTokens, 0)), 0L))
        from LlmLogEntity l
        where l.createdAt >= :since
        group by l.status
        """)
    List<LlmStatusRow> aggregateByStatusSince(@Param("since") Instant since);

    /** Feature rollup for the page header; ordering is done in the service (see its javadoc). */
    @Query("""
        select new io.mrkuhne.mezo.feature.llmlog.repository.LlmGroupRow(
            l.feature, count(l), sum(l.costUsd))
        from LlmLogEntity l
        where l.createdAt >= :since
        group by l.feature
        """)
    List<LlmGroupRow> aggregateByFeatureSince(@Param("since") Instant since);

    /**
     * ONE user's priced spend inside the rolling budget window (mezo-ozri.6) — the only read the
     * per-user USD cap makes, and it makes it on the PRE-FLIGHT path of every tagged LLM call, so it
     * must stay a single indexed scalar (idx_llm_log_history_created_by_created_at).
     *
     * <p>Coalesced to zero rather than left null, unlike every other aggregation here: elsewhere a
     * null cost honestly means "unknown", but a ceiling has to DECIDE on every call, and "unknown"
     * would either block a user who has spent nothing or wave through one who has spent everything.
     * An unpriced row therefore contributes nothing and the sum stays a number.
     *
     * <p>ERROR rows are excluded (bd mezo-ozri.6): a provider failure or an internal retry is not
     * the user's money.
     */
    @Query("""
        select coalesce(sum(coalesce(l.costUsd, 0)), 0)
        from LlmLogEntity l
        where l.createdAt >= :since and l.createdBy = :userId and l.status <> :excluded
        """)
    BigDecimal sumCostSince(@Param("since") Instant since, @Param("userId") UUID userId,
            @Param("excluded") CallStatus excluded);

    /**
     * ONE user's priced spend on ONE {@code feature} since {@code since} (mezo-a9bo7.22) — the
     * team chat monthly USD cap's primitive: unlike {@link #sumCostSince}, which totals every
     * feature toward the account-wide ceiling, this scopes to a single call-site slug (here
     * {@code team_chat}) so one feature's spend cannot borrow another's headroom. Coalesced to
     * zero for the same reason as {@link #sumCostSince}: a cap has to decide on every call, and an
     * unpriced or empty window must read as "nothing spent", not "unknown". ERROR rows are NOT
     * excluded here (unlike {@code sumCostSince}) because they carry no cost to begin with
     * ({@code costUsd} is null on every ERROR row) — the coalesce already zeroes them out.
     */
    @Query("""
        select coalesce(sum(l.costUsd), 0)
        from LlmLogEntity l
        where l.createdBy = :owner and l.feature = :feature and l.createdAt >= :since
        """)
    BigDecimal costForOwnerFeatureSince(@Param("owner") UUID owner, @Param("feature") String feature,
            @Param("since") Instant since);

    /**
     * Served-model rollup for the breakdown's model-mix table (mezo-pfdv adds the token sums). A
     * null {@code servedModel} (ERROR rows) forms its own group; null-token rows contribute 0 to
     * the sums (coalesced), unlike the cost sum which stays null when nothing is priced.
     */
    @Query("""
        select new io.mrkuhne.mezo.feature.llmlog.repository.LlmModelGroupRow(
            l.servedModel, count(l), sum(l.costUsd),
            coalesce(sum(coalesce(l.promptTokens, 0)), 0L),
            coalesce(sum(coalesce(l.totalTokens, 0)), 0L))
        from LlmLogEntity l
        where l.createdAt >= :since
        group by l.servedModel
        """)
    List<LlmModelGroupRow> aggregateByModelSince(@Param("since") Instant since);

    /**
     * Per-account rollup (mezo-qw37.3). Ad-hoc left join onto {@code AppUserEntity} for the display
     * name — there is no JPA association from the audit row to the account on purpose (the row must
     * outlive the account). Background rows group under a null user.
     */
    @Query("""
        select new io.mrkuhne.mezo.feature.llmlog.repository.LlmUserRow(
            l.createdBy, u.name, count(l), coalesce(sum(l.totalTokens), 0L), sum(l.costUsd))
        from LlmLogEntity l
        left join AppUserEntity u on u.id = l.createdBy
        where l.createdAt >= :since
        group by l.createdBy, u.name
        """)
    List<LlmUserRow> aggregateByUserSince(@Param("since") Instant since);

    /**
     * The browsable list (mezo-uakh): newest first, metadata only, every filter optional via the
     * {@code (:param is null or …)} idiom. No owner filter — same reason as the aggregates.
     *
     * <p>{@code hasDay}/{@code dayStart}/{@code dayEnd} (mezo-pfdv) are the optional {@code day}
     * query param's report-zone calendar-day bounds. {@code since} here is ALREADY the effective
     * window's start — {@link io.mrkuhne.mezo.feature.llmlog.service.LlmUsageService#listCalls}
     * passes {@code dayStart} as {@code since} when {@code hasDay} (fix round 3, mezo-pfdv H1),
     * so the {@code l.createdAt >= :since} clause below is a deliberate no-op in that case (fully
     * subsumed by the day-bounds AND) — the day REPLACES the period window rather than
     * intersecting with it, so a day before the period's own start (e.g. before the 1st under
     * period=MONTH) still returns its calls, matching the cost_spike alert link and the trend's
     * anomaly dots, both of which can point at a day the current period doesn't cover. Gated on a
     * boolean flag rather than {@code dayStart is null}: binding a null {@code Instant} into a
     * bare {@code ? is null} check (with no other typed usage to pin it) makes Postgres fail with
     * "could not determine data type of parameter" — the other filters avoid this because their
     * null branch always also compares the SAME parameter against a typed column, but
     * {@code dayStart}/{@code dayEnd} are combined with AND, not reused solo. When {@code hasDay}
     * is false, {@code dayStart}/{@code dayEnd} are unused dummies (never null).
     *
     * <p>The caller asks for {@code limit + 1} rows: getting that many is how the service knows
     * more exist, without paying for a second {@code count(*)} on every load-more.
     */
    @Query("""
        select new io.mrkuhne.mezo.feature.llmlog.repository.LlmCallRow(
            l.id, l.createdBy, l.createdAt, l.feature, l.operation, l.callKind, l.status,
            l.requestedModel, l.servedModel, l.latencyMs, l.streamed, l.toolRounds,
            l.totalTokens, l.imageCount, l.embedInputCount, l.embedDimensions,
            l.costUsd, l.errorClass, l.errorCode)
        from LlmLogEntity l
        where l.createdAt >= :since
          and (:hasDay = false or (l.createdAt >= :dayStart and l.createdAt < :dayEnd))
          and (:feature is null or l.feature = :feature)
          and (:status is null or l.status = :status)
          and (:callKind is null or l.callKind = :callKind)
          and (:userId is null or l.createdBy = :userId)
        order by l.createdAt desc
        """)
    List<LlmCallRow> findCalls(@Param("since") Instant since,
                               @Param("hasDay") boolean hasDay,
                               @Param("dayStart") Instant dayStart,
                               @Param("dayEnd") Instant dayEnd,
                               @Param("feature") String feature,
                               @Param("status") CallStatus status,
                               @Param("callKind") CallKind callKind,
                               @Param("userId") UUID userId,
                               Pageable pageable);

    /**
     * The mezo-1y3p retention primitive: one idempotent bulk UPDATE that NULLs the four payload
     * columns of every row older than {@code cutoff} and stamps {@code payloadScrubbedAt}. The
     * payload-presence predicate keeps the stamp honest (embed rows are never stamped) and the
     * {@code payloadScrubbedAt is null} guard makes re-runs free. Everything else on the row —
     * cost, tokens, pricing snapshot, attribution — is deliberately untouched, forever.
     */
    @Modifying(clearAutomatically = true)
    @Query("""
        update LlmLogEntity l
        set l.systemPrompt = null,
            l.conversationHistory = null,
            l.userMessage = null,
            l.responseText = null,
            l.payloadScrubbedAt = :now
        where l.createdAt < :cutoff
          and l.payloadScrubbedAt is null
          and (l.systemPrompt is not null
            or l.conversationHistory is not null
            or l.userMessage is not null
            or l.responseText is not null)
        """)
    int scrubPayloadsOlderThan(@Param("cutoff") Instant cutoff, @Param("now") Instant now);
}
