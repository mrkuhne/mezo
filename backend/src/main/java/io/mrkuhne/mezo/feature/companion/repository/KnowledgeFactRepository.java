package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface KnowledgeFactRepository extends JpaRepository<KnowledgeFactEntity, UUID> {

    /** The list surface: strongest reinforcement first, then newest. */
    List<KnowledgeFactEntity> findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(
            UUID createdBy);

    /** The top-N prompt-injection window (idx_knowledge_fact_created_by_include_reinforcement). */
    @Query("select f from KnowledgeFactEntity f where f.createdBy = :createdBy and " + FactVisibility.CURRENT
            + "order by f.reinforcementCount desc, f.createdAt desc")
    List<KnowledgeFactEntity> findByCreatedByAndIncludeInPromptTrueAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(
            UUID createdBy, Pageable pageable);

    Optional<KnowledgeFactEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    /** S8 (mezo-d6ivw.12): which of these facts are still live — ONE query for a whole
     *  conversation's accepted candidates instead of one lookup per candidate. */
    @Query("select f.id from KnowledgeFactEntity f where f.id in :ids and f.createdBy = :createdBy and f.deleted = false")
    List<UUID> findLiveIds(@Param("ids") Collection<UUID> ids, @Param("createdBy") UUID createdBy);

    /** S6: the originals a drift successor superseded — released when the successor is forgotten. */
    List<KnowledgeFactEntity> findByCreatedByAndSupersededByAndDeletedFalse(UUID createdBy, UUID supersededBy);

    /** The V3.3 in-chat acknowledgment window — freshly promoted, still-prompt-enabled facts. */
    @Query("select f from KnowledgeFactEntity f where f.createdBy = :createdBy and f.source = :source and f.createdAt >= :since and " + FactVisibility.CURRENT
            + "order by f.createdAt desc")
    List<KnowledgeFactEntity> findByCreatedByAndSourceAndIncludeInPromptTrueAndCreatedAtGreaterThanEqualAndDeletedFalseOrderByCreatedAtDesc(
            UUID createdBy, String source, Instant since);

    /** Weekly review gather (mezo-p2tr): facts CREATED inside the review's week — the ÚJ TÉNYEK
     *  section's candidate source. */
    List<KnowledgeFactEntity> findByCreatedByAndCreatedAtGreaterThanEqualAndCreatedAtLessThanAndDeletedFalse(
            UUID createdBy, Instant from, Instant to);

    /** Round 2 S5 (bd mezo-d58h.7.5): every fact minted by a once-ever question's answer — the
     *  flip-detection input. Single-user volumes: the caller matches the text in memory against the
     *  two answers that question can produce, which needs no schema for the question key. */
    List<KnowledgeFactEntity> findByCreatedByAndSourceAndDeletedFalse(UUID createdBy, String source);

    /** S7 (mezo-d6ivw.7): the csapatfal knowledge block — active, in-prompt, non-superseded facts
     *  owned by any of the given team characters, strongest first. */
    @Query("select f from KnowledgeFactEntity f where f.createdBy = :createdBy and f.owner in :owners and " + FactVisibility.CURRENT
            + "order by f.reinforcementCount desc, f.createdAt desc")
    List<KnowledgeFactEntity>
            findByCreatedByAndOwnerInAndIncludeInPromptTrueAndSupersededByIsNullAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(
                    UUID createdBy, Collection<String> owners, Pageable page);

    /** S7 (mezo-d6ivw.7): which of these facts still exist and still ride the prompt — the team
     *  chat exception follows its fact (a deleted or muted fact silences the exception). */
    @Query("select f from KnowledgeFactEntity f where f.createdBy = :createdBy and f.id in :ids and " + FactVisibility.CURRENT)
    List<KnowledgeFactEntity> findByIdInAndCreatedByAndIncludeInPromptTrueAndDeletedFalse(
            Collection<UUID> ids, UUID createdBy);

    /** mezo-d6ivw.13 („Rólam is"): the live copies of these person facts (one per fact at most —
     *  uq_knowledge_fact_source_person_fact). */
    List<KnowledgeFactEntity> findByCreatedByAndSourcePersonFactIdInAndDeletedFalse(
            UUID createdBy, Collection<UUID> sourcePersonFactIds);
}
