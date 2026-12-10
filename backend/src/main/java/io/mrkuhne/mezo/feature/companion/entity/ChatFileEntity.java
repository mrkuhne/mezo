package io.mrkuhne.mezo.feature.companion.entity;

import jakarta.persistence.Basic;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.CreationTimestamp;

/**
 * One file sent with a chat question (mezo-r36n9.314). Like {@code stored_image} there is no soft delete: deleting
 * the conversation releases the bytes. The reading mode, page count and extracted text are decided once at upload.
 */
@Getter
@Setter
@Entity
@Table(name = "chat_file")
public class ChatFileEntity {

    @Id
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "created_by", nullable = false, updatable = false)
    private UUID createdBy;

    @Column(name = "conversation_id", nullable = false, updatable = false)
    private UUID conversationId;

    @Column(nullable = false, updatable = false)
    private String name;

    @Column(name = "mime_type", nullable = false, updatable = false)
    private String mimeType;

    @Column(name = "size_bytes", nullable = false, updatable = false)
    private int sizeBytes;

    @Column(name = "page_count", updatable = false)
    private Integer pageCount;

    @Enumerated(EnumType.STRING)
    @Column(name = "read_mode", nullable = false, updatable = false)
    private ChatFileReadMode readMode;

    @Basic(fetch = FetchType.LAZY)
    @Column(name = "extracted_text", updatable = false)
    private String extractedText;

    @Column(name = "unread_note", updatable = false)
    private String unreadNote;

    @Basic(fetch = FetchType.LAZY)
    @Column(name = "model_bytes", updatable = false)
    private byte[] modelBytes;

    @Column(name = "file_note")
    private String fileNote;

    @Basic(fetch = FetchType.LAZY)
    @Column(nullable = false, updatable = false)
    private byte[] bytes;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;
}
