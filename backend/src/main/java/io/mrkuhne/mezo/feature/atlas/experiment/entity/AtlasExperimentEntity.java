package io.mrkuhne.mezo.feature.atlas.experiment.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.annotations.UpdateTimestamp;
import org.hibernate.type.SqlTypes;

/**
 * One personal experiment started through Atlas (mezo-r36n9.420, W4): hypothesis, protocol, watched metrics, window,
 * and the owner's decision. The days he followed it live in {@link AtlasExperimentDayEntity}. Season, council and
 * proactive experiments stay in their own tables and are only read.
 */
@Getter
@Setter
@Entity
@Table(name = "atlas_experiment")
@SQLDelete(sql = "update atlas_experiment set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class AtlasExperimentEntity extends OwnedEntity {

    public static final String STATUS_RUNNING = "running";
    public static final String STATUS_COMPLETED = "completed";
    public static final String STATUS_ABORTED = "aborted";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(nullable = false, length = 120)
    private String title;

    @NotNull
    @Column(nullable = false, length = 400)
    private String hypothesis;

    @Column(length = 300)
    private String goal;

    @NotNull
    @Column(nullable = false, length = 600)
    private String protocol;

    @NotNull
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(nullable = false, columnDefinition = "jsonb")
    private ExperimentMetricsJson metrics;

    /** up or down: which way the primary metric is expected to move. */
    @NotNull
    @Pattern(regexp = "up|down")
    @Column(name = "expected_direction", nullable = false, length = 4)
    private String expectedDirection;

    @NotNull
    @Pattern(regexp = "running|completed|aborted")
    @Column(nullable = false, length = 12)
    private String status = STATUS_RUNNING;

    @NotNull
    @Column(name = "start_date", nullable = false)
    private LocalDate startDate;

    @Column(name = "planned_days", nullable = false)
    private int plannedDays;

    /** Days added by "extend" decisions; the window is plannedDays + extendedDays. */
    @Column(name = "extended_days", nullable = false)
    private int extendedDays;

    @Column(name = "baseline_days", nullable = false)
    private int baselineDays;

    /** The pattern row (discovery) this experiment tests; loose ref, no FK. */
    @Column(name = "source_pattern_id", columnDefinition = "uuid")
    private UUID sourcePatternId;

    @Column(name = "overlap_acknowledged", nullable = false)
    private boolean overlapAcknowledged;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb")
    private ExperimentSafetyJson safety;

    @Column(name = "aborted_on")
    private LocalDate abortedOn;

    @Column(name = "abort_reason", length = 300)
    private String abortReason;

    @Pattern(regexp = "keep|drop|extend|repeat")
    @Column(length = 8)
    private String decision;

    @Column(name = "decision_note", length = 400)
    private String decisionNote;

    @Column(name = "decided_at")
    private Instant decidedAt;

    @Column(name = "follow_up", length = 400)
    private String followUp;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    /** Days of the whole window (planned plus extensions). */
    public int windowDays() {
        return plannedDays + extendedDays;
    }

    /** The first day of the window. */
    public LocalDate from() {
        return startDate;
    }

    /** The last day of the window. */
    public LocalDate to() {
        return startDate.plusDays(windowDays() - 1L);
    }

    public boolean is(String s) {
        return s.equals(status);
    }
}
