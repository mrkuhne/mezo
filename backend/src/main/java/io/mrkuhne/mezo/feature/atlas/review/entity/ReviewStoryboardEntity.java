package io.mrkuhne.mezo.feature.atlas.review.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

/** The stored storyboard of one completed period; reused while {@code inputHash} (taken over the period's facts) is unchanged. */
@Getter
@Setter
@Entity
@Table(name = "atlas_review_storyboard")
@SQLDelete(sql = "update atlas_review_storyboard set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class ReviewStoryboardEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "kind", nullable = false, length = 10)
    private String kind;

    @Column(name = "period_from", nullable = false)
    private LocalDate periodFrom;

    @Column(name = "period_to", nullable = false)
    private LocalDate periodTo;

    @Column(name = "input_hash", nullable = false, length = 64)
    private String inputHash;

    @Column(name = "narrative_source", nullable = false, length = 10)
    private String narrativeSource;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "payload", nullable = false, columnDefinition = "jsonb")
    private Map<String, Object> payload;
}
