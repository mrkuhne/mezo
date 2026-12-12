package io.mrkuhne.mezo.feature.atlas.interaction.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

/** One stored interaction context; read back by id until {@code expiresAt}. */
@Getter
@Setter
@Entity
@Table(name = "atlas_interaction")
@SQLDelete(sql = "update atlas_interaction set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class InteractionEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "origin", nullable = false, columnDefinition = "jsonb")
    private Map<String, Object> origin;

    @Column(name = "intent", nullable = false, length = 20)
    private String intent;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "destination", nullable = false, columnDefinition = "jsonb")
    private Map<String, Object> destination;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "opener", nullable = false, columnDefinition = "jsonb")
    private Map<String, Object> opener;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "context_refs", nullable = false, columnDefinition = "jsonb")
    private List<Map<String, Object>> contextRefs;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;
}
