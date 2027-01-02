package io.mrkuhne.mezo.feature.boop.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

/** Atlas's written evaluation of the night the owner woke from on {@code date} (mezo-r36n9.595). */
@Getter
@Setter
@Entity
@Table(name = "boop_night_review")
@SQLDelete(sql = "update boop_night_review set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class BoopNightReviewEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(nullable = false)
    private LocalDate date;

    /** The serialized evaluation. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(nullable = false)
    private String payload;

    /** What the night looked like when this was written; another key means the night was corrected. */
    @Column(name = "night_key", nullable = false, length = 64)
    private String nightKey;

    /**
     * The night's own figures and tonight's bedtime, without the evening (mezo-r36n9.634): while it stands, the words
     * are still true of the night. Null on rows written before it was kept.
     */
    @Column(name = "night_part", length = 64)
    private String nightPart;

    /** False for the rule words: the model was asked and gave nothing usable. */
    @Column(name = "ai_words", nullable = false)
    private boolean aiWords;

    @Column(name = "generated_at", nullable = false)
    private Instant generatedAt;
}
