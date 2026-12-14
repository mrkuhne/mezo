package io.mrkuhne.mezo.feature.proactive.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

/**
 * One pattern-grounded weekly prediction (proactive P1). The validity window is CODE-set to the
 * generation week; {@code confidence} is COPIED from the grounding pattern (null = „tanulom" —
 * the no-fabricated-numbers rule); the daily validation run flips pending → validated|missed
 * deterministically and writes the code-formatted {@code actual}.
 */
@Getter
@Setter
@Entity
@Table(name = "prediction")
@SQLDelete(sql = "update prediction set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class PredictionEntity extends OwnedEntity {

    public static final String STATUS_PENDING = "pending";
    public static final String STATUS_VALIDATED = "validated";
    public static final String STATUS_MISSED = "missed";
    /** An expert prediction that never counts: its condition did not happen, or its data never came (Szakértők). */
    public static final String STATUS_EXPIRED = "expired";

    public static final String OP_LT = "lt";
    public static final String OP_GT = "gt";

    public static final String DIRECTION_UP = "up";
    public static final String DIRECTION_DOWN = "down";
    public static final String DIRECTION_STABLE = "stable";

    public static final String METRIC_WEIGHT_TREND = "weight_trend";
    public static final String METRIC_SLEEP_AVG = "sleep_avg";
    public static final String METRIC_TRAINING_VOLUME = "training_volume";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(name = "week_start", nullable = false)
    private LocalDate weekStart;

    @NotNull
    @Column(nullable = false, length = 200)
    private String title;

    @NotNull
    @Column(nullable = false, columnDefinition = "text")
    private String basis;

    @Column(precision = 4, scale = 3)
    private BigDecimal confidence;

    @NotNull
    @Column(name = "metric_key", nullable = false, length = 40)
    private String metricKey;

    @NotNull
    @Column(name = "expected_direction", nullable = false, length = 8)
    private String expectedDirection;

    @NotNull
    @Column(name = "valid_from", nullable = false)
    private LocalDate validFrom;

    @NotNull
    @Column(name = "valid_to", nullable = false)
    private LocalDate validTo;

    @NotNull
    @Column(nullable = false, length = 10)
    private String status = STATUS_PENDING;

    @Column(columnDefinition = "text")
    private String actual;

    @NotNull
    @Column(name = "generated_at", nullable = false)
    private Instant generatedAt;

    /** S2 (mezo-tk88.2): the grounding pattern (loose ref, ON DELETE SET NULL) — the detail page's impact list. */
    @Column(name = "source_pattern_id", columnDefinition = "uuid")
    private UUID sourcePatternId;

    // ---- Szakértők (mezo-r36n9.362 S3): an expert's code-judged prediction. All null on the legacy weekly rows.

    /** The expert who predicts („edzo”…); null = a legacy weekly prediction. */
    @Column(name = "expert_key", length = 40)
    private String expertKey;

    /** The opinion (claim) the expert grounded it on — a loose ref. */
    @Column(name = "source_claim_id", columnDefinition = "uuid")
    private UUID sourceClaimId;

    /** {@code lt|gt}: the daily mean of {@code metricKey} over {@code validFrom…validTo} must be below / above the value. */
    @Column(name = "target_op", length = 2)
    private String targetOp;

    @Column(name = "target_value", precision = 8, scale = 2)
    private BigDecimal targetValue;

    /** mezo-r36n9.457: a number-based weekly prediction's last-week value („múlt héten 6,9”); null elsewhere. */
    @Column(name = "baseline_value", precision = 8, scale = 2)
    private BigDecimal baselineValue;

    /** Optional condition: counts only when {@code conditionMetric} on {@code conditionDay} is {@code lt|gt} the value. */
    @Column(name = "condition_metric", length = 40)
    private String conditionMetric;

    @Column(name = "condition_op", length = 2)
    private String conditionOp;

    @Column(name = "condition_value", precision = 8, scale = 2)
    private BigDecimal conditionValue;

    @Column(name = "condition_day")
    private LocalDate conditionDay;

    /** When code judged it (validated, missed or expired). */
    @Column(name = "resolved_at")
    private Instant resolvedAt;
}
