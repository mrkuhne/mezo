package io.mrkuhne.mezo.feature.companion.memory.repository;

import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryRetrievalResultEntity;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface MemoryRetrievalResultRepository extends JpaRepository<MemoryRetrievalResultEntity, UUID> {

    Optional<MemoryRetrievalResultEntity> findByIdAndRunIdAndCreatedBy(
            UUID id, UUID runId, UUID createdBy);

    /** Serializes first feedback writes and excludes ranked candidates that were never disclosed. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<MemoryRetrievalResultEntity> findByIdAndRunIdAndCreatedByAndSelectedTrue(
            UUID id, UUID runId, UUID createdBy);

    /**
     * One run's candidates in stored (final, post-rerank) rank order. Also the admin explorer's
     * run-detail read (mezo-4qyt) — deliberately the SAME finder rather than an {@code …RankAsc}
     * twin: two derived queries with identical semantics would drift.
     */
    List<MemoryRetrievalResultEntity> findByRunIdAndCreatedByOrderByRank(UUID runId, UUID createdBy);

    /**
     * mezo-4qyt: per-run candidate and selected counts for ONE page of the admin explorer's run
     * list, in a single statement. Loading each run's candidates just to size them would be an
     * N+1 over 25 runs; the counts are all the list column needs.
     */
    @Query(value = """
            select r.run_id as runId,
                   count(*) as candidateCount,
                   count(*) filter (where r.selected) as selectedCount
            from memory_retrieval_result r
            where r.created_by = :createdBy
              and r.is_deleted = false
              and r.run_id in (:runIds)
            group by r.run_id
            """, nativeQuery = true)
    List<MemoryRetrievalRunCountRow> countByRunIds(
            @Param("createdBy") UUID createdBy, @Param("runIds") Collection<UUID> runIds);

    /**
     * mezo-r36n9.319 („Legutóbb ehhez kellett"): how often each of the owner's live facts was
     * actually SELECTED into a prompt since {@code since}, bucketed by the run's consumer policy and
     * whether the run was the nightly day-summary's own extraction query.
     */
    @Query(value = """
            select r.candidate_ref_id as factId,
                   p.consumer_policy as consumerPolicy,
                   starts_with(btrim(p.raw_query), 'NAPI ÖSSZEFOGLALÓ') as daySummary,
                   count(*) as picks,
                   max(p.created_at) as lastUsedAt
            from memory_retrieval_result r
            join memory_retrieval_run p on p.id = r.run_id and p.created_by = r.created_by
            join knowledge_fact f on f.id = r.candidate_ref_id and f.created_by = r.created_by
            where r.created_by = :createdBy
              and r.candidate_kind = 'knowledge_fact'
              and r.selected = true
              and r.is_deleted = false
              and p.is_deleted = false
              and f.is_deleted = false
              and p.created_at >= :since
            group by r.candidate_ref_id, p.consumer_policy, starts_with(btrim(p.raw_query), 'NAPI ÖSSZEFOGLALÓ')
            """, nativeQuery = true)
    List<FactUsageCountRow> countFactUsage(
            @Param("createdBy") UUID createdBy, @Param("since") Instant since);

    /** The newest three selected picks of every used fact — same window and filters as the aggregate. */
    @Query(value = """
            select ranked.fact_id as factId,
                   ranked.consumer_policy as consumerPolicy,
                   ranked.query_head as queryHead,
                   ranked.used_at as usedAt
            from (
                select r.candidate_ref_id as fact_id,
                       p.consumer_policy as consumer_policy,
                       left(btrim(p.raw_query), 120) as query_head,
                       p.created_at as used_at,
                       row_number() over (partition by r.candidate_ref_id
                                          order by p.created_at desc, r.id) as rn
                from memory_retrieval_result r
                join memory_retrieval_run p on p.id = r.run_id and p.created_by = r.created_by
                join knowledge_fact f on f.id = r.candidate_ref_id and f.created_by = r.created_by
                where r.created_by = :createdBy
                  and r.candidate_kind = 'knowledge_fact'
                  and r.selected = true
                  and r.is_deleted = false
                  and p.is_deleted = false
                  and f.is_deleted = false
                  and p.created_at >= :since
            ) ranked
            where ranked.rn <= 3
            order by ranked.fact_id, ranked.used_at desc
            """, nativeQuery = true)
    List<FactUsagePickRow> recentFactPicks(
            @Param("createdBy") UUID createdBy, @Param("since") Instant since);
}
