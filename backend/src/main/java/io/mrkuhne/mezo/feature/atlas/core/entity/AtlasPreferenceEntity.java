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
import org.hibernate.annotations.UpdateTimestamp;
import org.hibernate.type.SqlTypes;

/**
 * One owner setting. The column holds {@code {"v": <value>}}: wrapping keeps a bare boolean or number a valid
 * JSON object, so every preference reads and writes through the same mapping.
 */
@Getter
@Setter
@Entity
@Table(name = "atlas_preference")
@SQLDelete(sql = "update atlas_preference set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class AtlasPreferenceEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "pref_key", nullable = false, length = 60)
    private String prefKey;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "value", columnDefinition = "jsonb", nullable = false)
    private Map<String, Object> value;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;
}
