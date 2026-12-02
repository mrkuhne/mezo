package io.mrkuhne.mezo.feature.train.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

/**
 * A single logged set of an {@link ExerciseEntity} (FK {@code exercise_id},
 * {@code ON DELETE CASCADE}). Sets are ordered within an exercise by {@code setIndex}; the optional
 * {@code side} is {@code L|B|R} (DB CHECK) and the performance fields stay null until logged.
 *
 * <p>{@code skipped} marks a whole-exercise skip marker row (F3 skip flow).
 *
 * <p>{@code createdBy}, {@code is_deleted} and {@code created_at} come from {@link OwnedEntity}.
 */
@Getter
@Setter
@Entity
@Table(name = "exercise_set")
@SQLDelete(sql = "update exercise_set set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class ExerciseSetEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(name = "exercise_id", nullable = false)
    private UUID exerciseId;

    /** The concrete workout instance this set was logged in (NULL on legacy/template-less rows). */
    @Column(name = "workout_session_id")
    private UUID workoutSessionId;

    @NotNull
    @Column(name = "set_index", nullable = false)
    private Integer setIndex;

    @Column(name = "weight_kg", precision = 6, scale = 2)
    private BigDecimal weightKg;

    @Column
    private Integer reps;

    @Column
    private Integer rir;

    @Column
    private String side; // null|L|B|R (DB CHECK)

    @Column
    private String note;

    @Column(nullable = false)
    private boolean skipped = false;

    @NotNull
    @Column(nullable = false)
    private String kind = "working"; // warmup|working (DB CHECK)

    @Column(name = "done_at")
    private Instant doneAt;

    /** The Progresszió-prescribed load for this set, snapshotted at log time (null = none). */
    @Column(name = "target_weight_kg", precision = 6, scale = 2)
    private BigDecimal targetWeightKg;

    /** The Progresszió-prescribed reps for this set, snapshotted at log time (null = none). */
    @Column(name = "target_reps")
    private Integer targetReps;

    /** Technique this set was logged as (rest_drop|drop|myo|partials); null = straight set. Immutable after create. */
    @Column(updatable = false)
    private String technique;

    /** The trained rep range (floor), snapshotted from the set's own exercise row at create (null = legacy). */
    @Column(name = "target_rep_min")
    private Integer targetRepMin;

    /** The trained rep range (ceiling), snapshotted from the set's own exercise row at create (null = legacy). */
    @Column(name = "target_rep_max")
    private Integer targetRepMax;

    /** The phone's idempotency key (unique per owner, deleted rows included); null when none was sent. */
    @Column(name = "client_ref", updatable = false)
    private UUID clientRef;
}
