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

    /** Name, pages and note without the bytes (the entity has no bytecode enhancement, so LAZY columns load eagerly). */
    interface FileRef {
        UUID getId();
        String getName();
        Integer getPageCount();
        String getFileNote();
    }

    @Query("select f.id as id, f.name as name, f.pageCount as pageCount, f.fileNote as fileNote "
            + "from ChatFileEntity f where f.createdBy = :userId and f.id in :ids")
    java.util.List<FileRef> findRefs(@Param("userId") UUID userId, @Param("ids") java.util.Collection<UUID> ids);

    /**
     * The file that stays in Boop's view: the one the newest question of this conversation carried (ordered by the
     * question, not the upload — a retried older upload wins over a newer one sent before it).
     */
    @Query(value = """
            select f.id from chat_file f join ai_message m on m.file_id = f.id
            where f.created_by = :userId and f.conversation_id = :conversationId
            group by f.id order by max(m.created_at) desc limit 1
            """, nativeQuery = true)
    Optional<UUID> findIdInView(@Param("userId") UUID userId, @Param("conversationId") UUID conversationId);

    /** Owner check without the bytes. */
    interface Owner {
        UUID getId();
        UUID getConversationId();
    }

    @Query("select f.id as id, f.conversationId as conversationId from ChatFileEntity f "
            + "where f.id = :id and f.createdBy = :userId")
    Optional<Owner> findOwner(@Param("userId") UUID userId, @Param("id") UUID id);

    /** What a model call needs: the PDF only in FILE mode (the cut copy when one exists), the text otherwise. */
    interface Doc {
        String getName();
        String getReadMode();
        String getUnreadNote();
        String getExtractedText();
        byte[] getPdf();
        String getFileNote();
    }

    @Query(value = """
            select f.name as "name", f.read_mode as "readMode", f.unread_note as "unreadNote",
                   f.extracted_text as "extractedText",
                   case when f.read_mode = 'FILE' then coalesce(f.model_bytes, f.bytes) end as "pdf",
                   f.file_note as "fileNote"
            from chat_file f where f.id = :id and f.created_by = :userId
            """, nativeQuery = true)
    Optional<Doc> findDoc(@Param("userId") UUID userId, @Param("id") UUID id);

    /** What the download serves. */
    interface Blob {
        String getName();
        String getMimeType();
        byte[] getBytes();
    }

    @Query("select f.name as name, f.mimeType as mimeType, f.bytes as bytes from ChatFileEntity f "
            + "where f.id = :id and f.createdBy = :userId")
    Optional<Blob> findBlob(@Param("userId") UUID userId, @Param("id") UUID id);

    @org.springframework.data.jpa.repository.Modifying
    @Query("delete from ChatFileEntity f where f.id = :id and f.createdBy = :userId")
    int deleteOwned(@Param("userId") UUID userId, @Param("id") UUID id);

    @Query(value = "select exists (select 1 from ai_message m where m.file_id = :fileId)", nativeQuery = true)
    boolean isReferenced(@Param("fileId") UUID fileId);

    @Modifying
    @Query("delete from ChatFileEntity f where f.createdBy = :userId and f.conversationId = :conversationId")
    int deleteAllOfConversation(@Param("userId") UUID userId, @Param("conversationId") UUID conversationId);

    @Modifying
    @Query("update ChatFileEntity f set f.fileNote = :note where f.id = :id")
    int updateFileNote(@Param("id") UUID id, @Param("note") String note);
}
