package io.mrkuhne.mezo.feature.proactive.entity;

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
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

/**
 * One N=1 experiment (proactive P2): the companion proposes it, Daniel accepts/dismisses (L2),
 * the outcome cron evaluates the window deterministically. Lifecycle proposed → active →
 * completed | proposed → dismissed. {@code startDate} is null until accepted; {@code outcomeGood}
 * is null until the window closes (and stays null when the window has no data — honest
 * "inconclusive"). The metric/direction vocabularies are shared with {@code PredictionEntity}.
 */
@Getter
@Setter
@Entity
@Table(name = "experiment")
@SQLDelete(sql = "update experiment set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class ExperimentEntity extends OwnedEntity {

    public static final String STATUS_PROPOSED = "proposed";
    public static final String STATUS_ACTIVE = "active";
    public static final String STATUS_COMPLETED = "completed";
    public static final String STATUS_DISMISSED = "dismissed";

    public static final String SOURCE_PROPOSAL = "proposal";
    public static final String SOURCE_DIAGNOSIS = "diagnosis";
    /** Szakértők (mezo-r36n9.362): proposed by an expert of the council, ticked daily, closed by the result rule. */
    public static final String SOURCE_COUNCIL = "council";

    public static final String VERDICT_BETTER = "better";
    public static final String VERDICT_WORSE = "worse";
    public static final String VERDICT_SAME = "same";
    public static final String VERDICT_INSUFFICIENT = "insufficient";

    public static final String DECISION_KEPT = "kept";
    public static final String DECISION_DROPPED = "dropped";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(nullable = false, length = 200)
    private String title;

    @NotNull
    @Column(nullable = false, columnDefinition = "text")
    private String hypothesis;

    @NotNull
    @Pattern(regexp = "proposed|active|completed|dismissed")
    @Column(nullable = false, length = 10)
    private String status = STATUS_PROPOSED;

    @NotNull
    @Column(name = "metric_key", nullable = false, length = 40)
    private String metricKey;

    @NotNull
    @Pattern(regexp = "up|down|stable")
    @Column(name = "expected_direction", nullable = false, length = 8)
    private String expectedDirection;

    @Column(name = "start_date")
    private LocalDate startDate;

    @NotNull
    @Column(name = "total_days", nullable = false)
    private Integer totalDays;

    @Column(columnDefinition = "text")
    private String outcome;

    @Column(name = "outcome_good")
    private Boolean outcomeGood;

    @NotNull
    @Column(name = "generated_at", nullable = false)
    private Instant generatedAt;

    /** S2 (mezo-tk88.2): the grounding pattern (loose ref, ON DELETE SET NULL) — the detail page's impact list. */
    @Column(name = "source_pattern_id", columnDefinition = "uuid")
    private UUID sourcePatternId;

    /** Which origin produced this experiment (mezo-hqfi.3). Pre-existing rows are 'proposal'. */
    @NotNull
    @Pattern(regexp = "proposal|diagnosis|council")
    @Column(nullable = false, length = 20)
    private String source = SOURCE_PROPOSAL;

    /** The diagnosis whose suspect probe this is (loose ref, ON DELETE SET NULL). */
    @Column(name = "source_diagnosis_id", columnDefinition = "uuid")
    private UUID sourceDiagnosisId;

    // ---- Szakértők council experiments (mezo-r36n9.362); all null on the proposal / diagnosis rows ----

    /** The expert who proposed it (a council expert key). */
    @Column(name = "expert_key", length = 40)
    private String expertKey;

    /** The opinion it grew from (loose ref, no FK — the claim may be retired later). */
    @Column(name = "source_claim_id", columnDefinition = "uuid")
    private UUID sourceClaimId;

    /** The one-line daily question, e.g. „Képernyő nélkül voltál 22:30 után tegnap?”. */
    @Column(name = "ask_text", length = 80)
    private String askText;

    /** The result rule's verdict: better | worse | same | insufficient (null while running). */
    @Column(length = 12)
    private String verdict;

    @Column(name = "yes_mean", precision = 6, scale = 2)
    private java.math.BigDecimal yesMean;

    @Column(name = "no_mean", precision = 6, scale = 2)
    private java.math.BigDecimal noMean;

    @Column(name = "yes_days")
    private Short yesDays;

    @Column(name = "no_days")
    private Short noDays;

    /** What he did with the result: kept | dropped (null until he decides). */
    @Column(length = 8)
    private String decision;

    /** A „kevés adat” result can be extended by 7 days once. */
    @Column(nullable = false)
    private boolean extended;

    @Column(name = "decided_at")
    private Instant decidedAt;
}
