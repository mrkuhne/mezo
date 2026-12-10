package io.mrkuhne.mezo.feature.companion.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * "Mit tud rólam Boop" (mezo-r36n9.319): the stored portrait, ONE row per user (PK = the user, FK
 * cascades with the account). A read model, not a user-authored record — so no soft delete and no
 * {@code OwnedEntity} audit columns; the row is rewritten whenever the facts move enough to regenerate.
 */
@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "knowledge_portrait")
public class KnowledgePortraitEntity {

    @Id
    @Column(name = "user_id", columnDefinition = "uuid")
    private UUID userId;

    /** The 3-4 sentence Boop-voice paragraph; null when the model gave only groups. */
    @Column(columnDefinition = "text")
    private String text;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(nullable = false, columnDefinition = "jsonb")
    private List<PortraitGroup> groups = new ArrayList<>();

    /** Fact id → sha of its text at generation time: tells an edit from an addition. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "input_digest", nullable = false, columnDefinition = "jsonb")
    private Map<String, String> inputDigest = new LinkedHashMap<>();

    @Column(nullable = false, length = 64)
    private String fingerprint;

    @Column(name = "generated_at", nullable = false)
    private Instant generatedAt;
}
