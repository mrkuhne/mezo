package io.mrkuhne.mezo.feature.atlas.core.entity;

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

/** One semantic event of the owner's data; written once (idempotent on {@code dedupeKey}), only {@code seenAt} ever changes. */
@Getter
@Setter
@Entity
@Table(name = "atlas_event")
@SQLDelete(sql = "update atlas_event set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class AtlasEventEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "type", nullable = false, length = 40)
    private String type;

    @Column(name = "object_kind", length = 40)
    private String objectKind;

    @Column(name = "object_id", columnDefinition = "uuid")
    private UUID objectId;

    @Column(name = "occurred_at", nullable = false)
    private Instant occurredAt;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "payload", columnDefinition = "jsonb")
    private Map<String, Object> payload;

    @Column(name = "dedupe_key", nullable = false, length = 160)
    private String dedupeKey;

    @Column(name = "seen_at")
    private Instant seenAt;
}
