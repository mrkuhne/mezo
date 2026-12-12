package io.mrkuhne.mezo.feature.atlas.vision.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

/**
 * A reviewable import proposal (mezo-r36n9.420, W6). The file bytes are never stored: only the hash, the read fields,
 * and the ledger of what a confirm wrote. The JSON columns hold the {@code model} records serialised by
 * {@code ImportProposalCodec}.
 */
@Getter
@Setter
@Entity
@Table(name = "atlas_import_proposal")
@SQLDelete(sql = "update atlas_import_proposal set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class ImportProposalEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @Column(name = "kind", nullable = false, length = 24)
    private String kind;

    @Column(name = "status", nullable = false, length = 12)
    private String status;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "source", columnDefinition = "jsonb", nullable = false)
    private String source;

    @Column(name = "source_sha256", nullable = false, length = 64)
    private String sourceSha256;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "fields", columnDefinition = "jsonb", nullable = false)
    private String fields;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "duplicates", columnDefinition = "jsonb", nullable = false)
    private String duplicates;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "warnings", columnDefinition = "jsonb", nullable = false)
    private String warnings;

    @Column(name = "target", nullable = false, length = 24)
    private String target;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "result", columnDefinition = "jsonb")
    private String result;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "history", columnDefinition = "jsonb", nullable = false)
    private String history;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;
}
