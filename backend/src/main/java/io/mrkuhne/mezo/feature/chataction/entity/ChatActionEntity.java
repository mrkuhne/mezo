package io.mrkuhne.mezo.feature.chataction.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

/** One action card under an answer (mezo-r36n9.407): proposed by Boop, executed only by the owner's tap. */
@Getter
@Setter
@Entity
@Table(name = "chat_action")
@SQLDelete(sql = "update chat_action set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class ChatActionEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "conversation_id", nullable = false, updatable = false)
    private UUID conversationId;

    @Column(name = "message_id", nullable = false, updatable = false)
    private UUID messageId;

    /** The card's place under its answer. */
    @Column(nullable = false)
    private short position;

    @Column(nullable = false, length = 24)
    private String type;

    /** What the card shows and the tap executes; the owner's edit replaces it at the tap. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb", nullable = false)
    private Map<String, Object> payload;

    /** {@link ChatActionStatus} in lower case. */
    @Column(nullable = false, length = 12)
    private String status = ChatActionStatus.PENDING.wire();

    /** The message key saying why it expired; null otherwise. */
    @Column(length = 64)
    private String reason;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "executed_at")
    private Instant executedAt;

    /** What taking it back needs (the written row's id, the state it replaced). */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb")
    private Map<String, Object> undo;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();
}
