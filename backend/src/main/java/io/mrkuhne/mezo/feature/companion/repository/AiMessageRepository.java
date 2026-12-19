package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Child-table repository (MealItemRepository style) — always accessed conversation- and owner-scoped. */
public interface AiMessageRepository extends JpaRepository<AiMessageEntity, UUID> {

    /** Full history, oldest first — the read surface of GET .../messages. */
    List<AiMessageEntity> findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(
            UUID conversationId, UUID createdBy);

    /**
     * Atlas 1.3 (mezo-r36n9.485.3, {@code forget-v2}): the model's newest-first window without forgotten turns — a
     * blocked user row, and an assistant row whose turn is forgotten. The pairing is the one rule every memory reader
     * uses ({@code MemorySourceVisibilitySql.forgottenTurn}: the latest non-deleted user row of the conversation at or
     * before the reply, ties by id); keep the two in step.
     */
    @Query(value = """
            select m.* from ai_message m
            where m.conversation_id = :conversationId and m.created_by = :createdBy and not m.is_deleted
              and not (m.role = 'user' and m.extraction_blocked)
              and not (m.role = 'assistant' and coalesce((select u.extraction_blocked from ai_message u
                    where u.created_by = :createdBy and u.conversation_id = m.conversation_id and not u.is_deleted
                      and u.role = 'user' and u.created_at <= m.created_at
                    order by u.created_at desc, u.id limit 1), false))
            order by m.created_at desc, m.id desc
            """, nativeQuery = true)
    List<AiMessageEntity> historyForModel(@Param("conversationId") UUID conversationId,
            @Param("createdBy") UUID createdBy, Pageable pageable);

    /** Newest-first page for prompt windowing — ChatService reverses it. */
    List<AiMessageEntity> findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtDesc(
            UUID conversationId, UUID createdBy, Pageable pageable);

    /** V2.2 turn-embedding catch-up: recent assistant rows to probe for missing vectors. */
    List<AiMessageEntity> findByCreatedByAndRoleAndDeletedFalseAndCreatedAtGreaterThanEqualOrderByCreatedAtAsc(
            UUID createdBy, String role, Instant since);

    /** Karakter round-3 read layer: the owner's own chat timestamps in a window, upper-bounded so a
     *  catch-up run for a past day cannot see later activity. */
    List<AiMessageEntity> findByCreatedByAndRoleAndDeletedFalseAndCreatedAtGreaterThanEqualAndCreatedAtLessThanOrderByCreatedAtAsc(
            UUID createdBy, String role, Instant from, Instant toExclusive);

    /** mezo-o8tcu: the owner's role rows in a window whose conversation is still LIVE, with the
     *  conversation fetched in the same query. A soft-deleted conversation can leave live messages
     *  behind; dereferencing such a message's lazy conversation proxy throws
     *  EntityNotFoundException ({@code @SQLRestriction} hides the row) and marks the caller's
     *  transaction rollback-only — this read never hands one out. */
    @Query("""
        select m from AiMessageEntity m join fetch m.conversation c
        where m.createdBy = :createdBy and m.role = :role and m.deleted = false and c.deleted = false
          and m.createdAt >= :from and m.createdAt < :toExclusive
        order by m.createdAt asc
        """)
    List<AiMessageEntity> findLiveConversationRowsInWindow(
            @Param("createdBy") UUID createdBy, @Param("role") String role,
            @Param("from") Instant from, @Param("toExclusive") Instant toExclusive);

    /** S8 (mezo-d6ivw.12): the owner's chat rows in a window MINUS the ones "ezt ne jegyezd meg"
     *  blocked — the input of every day-level learning pass (nightly people extraction, the chat-day
     *  text signal). A forgotten message must not be re-read and re-learned in other words. */
    List<AiMessageEntity> findByCreatedByAndRoleAndDeletedFalseAndExtractionBlockedFalseAndCreatedAtGreaterThanEqualAndCreatedAtLessThanOrderByCreatedAtAsc(
            UUID createdBy, String role, Instant from, Instant toExclusive);

    /**
     * V2.2 turn-embedding catch-up: the user half of a turn = the closest not-later user row
     * (≤, not < — the two rows of a turn can share a flush timestamp; role disambiguates).
     */
    Optional<AiMessageEntity> findFirstByConversationIdAndRoleAndDeletedFalseAndCreatedAtLessThanEqualOrderByCreatedAtDesc(
            UUID conversationId, String role, Instant atOrBefore);

    /** Feature-abandonment usage reads (round 2 S5, bd mezo-d58h.7.5, spec 2026-09-05 §(17)) —
     *  ROLE-SCOPED: the assistant's own replies are not the user using the chat. */
    long countByCreatedByAndRole(UUID createdBy, String role);

    boolean existsByCreatedByAndRoleAndCreatedAtAfter(UUID createdBy, String role, Instant createdAt);

    /**
     * The S9.7 provenance retention primitive (mezo-rj214.7), mirroring
     * {@code LlmLogRepository#scrubPayloadsOlderThan}: one idempotent bulk UPDATE that NULLs the
     * RESULT half of every row older than {@code cutoff}. {@code toolCalls} (the ask, including
     * its {@code why}) is deliberately untouched — irreversible by design, no row is ever
     * deleted, only this one column is cleared. The {@code tool_outcomes is not null} guard keeps
     * re-runs free: an already-scrubbed row is not counted again.
     *
     * <p>{@code clearAutomatically = true} avoids stale first-level-cache reads when a caller
     * reloads the scrubbed row in the same session.
     */
    @Modifying(clearAutomatically = true)
    @Query("""
        update AiMessageEntity m
           set m.toolOutcomes = null
         where m.createdAt < :cutoff
           and m.toolOutcomes is not null
        """)
    int scrubToolOutcomesOlderThan(@Param("cutoff") Instant cutoff);

    /** mezo-r36n9.485.29: the owner's closest EARLIER message of the given role in a conversation (linked person-fact context). */
    Optional<AiMessageEntity> findFirstByConversationIdAndRoleAndCreatedByAndDeletedFalseAndCreatedAtLessThanOrderByCreatedAtDesc(
            UUID conversationId, String role, UUID createdBy, Instant before);

    /** S8 (mezo-d6ivw.12): one owned, live message of one conversation (turn-memory / forget-learned). */
    Optional<AiMessageEntity> findByIdAndConversationIdAndCreatedByAndDeletedFalse(
            UUID id, UUID conversationId, UUID createdBy);

    /** S8: the conversation's USER message ids, oldest first — ids only, the prompt path runs this
     *  every turn and needs no entity (turn-memory, forget, [Ebben a beszélgetésben]). */
    @Query("""
        select m.id from AiMessageEntity m
         where m.conversation.id = :conversationId
           and m.createdBy = :createdBy
           and m.role = 'user'
           and m.deleted = false
         order by m.createdAt asc
        """)
    List<UUID> findUserMessageIds(@Param("conversationId") UUID conversationId, @Param("createdBy") UUID createdBy);

    /** S8: FOR SHARE waits for an uncommitted forget's row lock — see MessageExtractionGate. */
    @Query(value = "select extraction_blocked from ai_message where id = :id for share", nativeQuery = true)
    Optional<Boolean> lockExtractionBlocked(@Param("id") UUID id);

    /** mezo-r36n9.313: the background photo note, written without touching the rest of the row. */
    @Modifying
    @Query("update AiMessageEntity m set m.photoNote = :note where m.id = :id")
    int updatePhotoNote(@Param("id") UUID id, @Param("note") String note);

    /** mezo-r36n9.318/.321: the background follow-ups, written without touching the rest of the row. */
    @Modifying
    @Query("update AiMessageEntity m set m.followUps = :followUps where m.id = :id")
    int updateFollowUps(@Param("id") UUID id, @Param("followUps") java.util.List<String> followUps);

    /** mezo-r36n9.371: the answer row locked for a read-modify-write of its recall disclosure — the experts' view
     *  store and the answer attribution both rewrite the same jsonb after commit and must not lose each other. */
    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("select m from AiMessageEntity m where m.id = :id")
    java.util.Optional<io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity> findForUpdate(@Param("id") UUID id);

    /** mezo-r36n9.371: one fact an attributed chat answer built on — the fact, when, and the question it answered. */
    interface AttributedFactRow {
        UUID getFactId();
        Instant getUsedAt();
        String getQuestion();
    }

    /**
     * mezo-r36n9.371: the facts chat answers since {@code since} actually built on (attribution done), newest first —
     * the chat place of „Legutóbb ehhez kellett”. jsonb_exists, never the bare {@code ?} operator (JDBC placeholder).
     */
    @Query(value = """
            select cast(item ->> 'refId' as uuid) as factId, m.created_at as usedAt,
                   coalesce((select left(u.content, 120) from ai_message u
                             where u.conversation_id = m.conversation_id and u.role = 'user' and u.is_deleted = false
                               and u.created_at < m.created_at order by u.created_at desc limit 1), '') as question
            from ai_message m
            cross join lateral jsonb_array_elements(m.recalled_memories -> 'items') item
            where m.created_by = :userId and m.is_deleted = false and m.role = 'assistant'
              and m.created_at >= :since
              and jsonb_exists(m.recalled_memories, 'attribution')
              and m.recalled_memories ->> 'attribution' = 'done'
              and item ->> 'kind' = 'knowledge_fact' and item ->> 'refId' is not null
            order by m.created_at desc
            """, nativeQuery = true)
    List<AttributedFactRow> findAttributedFacts(@Param("userId") UUID userId, @Param("since") Instant since);

    /** mezo-r36n9.321: the recall disclosure with the experts' used views, written without touching the rest. */
    @Modifying
    @Query("update AiMessageEntity m set m.recalledMemories = :recalled where m.id = :id")
    int updateRecalledMemories(@Param("id") UUID id,
            @Param("recalled") io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope recalled);

    /** mezo-r36n9.313: the photo ids of a conversation, read without loading the rows into the session. */
    @Query(value = "select jsonb_array_elements_text(photo_ids) from ai_message "
            + "where conversation_id = :conversationId and created_by = :userId and photo_ids is not null",
            nativeQuery = true)
    List<String> findPhotoIdsOfConversation(@Param("conversationId") UUID conversationId, @Param("userId") UUID userId);
}
