package io.mrkuhne.mezo.feature.auth.entity;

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
import org.hibernate.annotations.SQLRestriction;

/** One "Most ne tanulj" interval (mezo-rrjxe). In effect until
 *  {@code coalesce(endedAt, plannedEndAt, +infinity)}; never deleted. */
@Getter
@Setter
@Entity
@Table(name = "learning_pause")
@SQLRestriction("is_deleted = false")
public class LearningPauseEntity extends OwnedEntity {
    public static final String TODAY = "TODAY";
    public static final String UNTIL_MORNING = "UNTIL_MORNING";
    public static final String UNTIL_RESUMED = "UNTIL_RESUMED";
    public static final String END_USER = "user";
    public static final String END_EXPIRED = "expired";

    @Id @GeneratedValue @Column(columnDefinition = "uuid")
    private UUID id;
    @Column(name = "started_at", nullable = false)
    private Instant startedAt;
    @Column(name = "planned_end_at")
    private Instant plannedEndAt;
    @Column(name = "ended_at")
    private Instant endedAt;
    @Column(name = "duration_choice", nullable = false, length = 20)
    private String durationChoice;
    @Column(name = "end_reason", length = 8)
    private String endReason;
    @Column(name = "reminded_at")
    private Instant remindedAt;

    /** The instant this interval stops applying; null = still open-ended. */
    public Instant effectiveEnd() {
        return endedAt != null ? endedAt : plannedEndAt;
    }
}
