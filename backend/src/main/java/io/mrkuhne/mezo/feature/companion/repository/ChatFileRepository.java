package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.entity.ChatFileEntity;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Chat files (mezo-r36n9.314); every lookup is owner-scoped. */
public interface ChatFileRepository extends JpaRepository<ChatFileEntity, UUID> {

    Optional<ChatFileEntity> findByIdAndCreatedBy(UUID id, UUID createdBy);

    /** The newest file of a conversation that a question actually carried — the one that stays in Boop's view. */
    @Query(value = """
            select f.* from chat_file f
            where f.created_by = :userId and f.conversation_id = :conversationId
              and exists (select 1 from ai_message m where m.file_id = f.id)
            order by f.created_at desc limit 1
            """, nativeQuery = true)
    Optional<ChatFileEntity> findNewestSentInConversation(@Param("userId") UUID userId, @Param("conversationId") UUID conversationId);

    @Query(value = "select exists (select 1 from ai_message m where m.file_id = :fileId)", nativeQuery = true)
    boolean isReferenced(@Param("fileId") UUID fileId);

    @Modifying
    @Query("delete from ChatFileEntity f where f.createdBy = :userId and f.conversationId = :conversationId")
    int deleteAllOfConversation(@Param("userId") UUID userId, @Param("conversationId") UUID conversationId);

    @Modifying
    @Query("update ChatFileEntity f set f.fileNote = :note where f.id = :id")
    int updateFileNote(@Param("id") UUID id, @Param("note") String note);
}
