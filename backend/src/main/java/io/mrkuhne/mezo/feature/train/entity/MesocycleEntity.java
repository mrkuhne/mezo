package io.mrkuhne.mezo.feature.train.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

/**
 * A training mesocycle: the planning block that groups workout sessions and per-muscle volume
 * landmarks. {@code phaseCurve} is the project's first typed Postgres {@code text[]} mapping and
 * {@code volumeRecompute} the weekly recompute audit as typed jsonb — both proven in
 * {@code TrainServiceIT}.
 *
 * <p>{@code createdBy}, {@code is_deleted} and {@code created_at} come from {@link OwnedEntity}.
 */
@Getter
@Setter
@Entity
@Table(name = "mesocycle")
@SQLDelete(sql = "update mesocycle set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class MesocycleEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(nullable = false)
    private String title;

    @NotNull
    @Column(name = "short_title", nullable = false)
    private String shortTitle;

    @NotNull
    @Column(nullable = false)
    private String status; // active|planned|archived (DB CHECK)

    @Column
    private String goal;

    /** Machine key of the wizard's goal choice (hypertrophy/strength/…); null = unknown/legacy (mezo-dq60). */
    @Column(name = "goal_preset")
    private String goalPreset;

    /** Sparse per-coarse-muscle priority tiers ("emphasize"/"maintain"; absent key = grow); null = all grow (mezo-3m5m). */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "muscle_priorities", columnDefinition = "jsonb")
    private Map<String, String> musclePriorities;

    /** Coarse muscle groups a sport already loads (lowers their volume band); null = none (mezo-r36n9.77). */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "sport_groups", columnDefinition = "jsonb")
    private List<String> sportGroups;

    /** Whether a sport already loads this coarse muscle group (its volume band is lowered). */
    public boolean isSportLoaded(String group) {
        return sportGroups != null && sportGroups.contains(group);
    }

    @NotNull
    @Column(name = "start_date", nullable = false)
    private LocalDate startDate;

    @NotNull
    @Column(name = "end_date", nullable = false)
    private LocalDate endDate;

    @NotNull
    @Column(nullable = false)
    private Integer weeks;

    @NotNull
    @Column(name = "current_week", nullable = false)
    private Integer currentWeek = 0;

    @NotNull
    @Column(nullable = false)
    private String split;

    @NotNull
    @Column(nullable = false)
    private String style;

    /** Block flag: techniques may be prescribed in this plan / run (mezo-r36n9.80). */
    @Column(name = "techniques_enabled", nullable = false)
    private boolean techniquesEnabled = false;

    /** Training style wire value inherited from the template at start; null = unstyled (mezo-r36n9.79). */
    @Column(name = "training_style")
    private String trainingStyle;

    /** The run's own weekly review mode (auto|manual, DB CHECK); null = the server default (mezo-r36n9.83). */
    @Column(name = "weekly_review_mode")
    private String weeklyReviewMode;

    @NotNull
    @JdbcTypeCode(SqlTypes.ARRAY)
    @Column(name = "phase_curve", nullable = false, columnDefinition = "text[]")
    // List (not String[]) so Hibernate dirty-checks element changes — required since the
    // T1 write path (create/lifecycle) started mutating mesocycles.
    private List<String> phaseCurve;

    @Column
    private String notes;

    @Column
    private String summary;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "volume_recompute", columnDefinition = "jsonb")
    private VolumeRecomputeJson volumeRecompute;

    /** Which volume engine drives the run: 1 = legacy, 2 = volume engine v2 (set at run start; older runs by VolumeAmountMigrationRunner). */
    @Column(name = "volume_model", nullable = false)
    private short volumeModel = 1;

    /** The {@link MesoTemplateEntity} this mesocycle was started from; null for hand-built ones. */
    @Column(name = "template_id")
    private UUID templateId;

    /** When this mesocycle actually closed (archived/finished) — null while active or planned. */
    @Column(name = "closed_at")
    private Instant closedAt;

    /** The day the run was paused (mezo-r36n9.288.28); null unless status is paused. */
    @Column(name = "paused_on")
    private java.time.LocalDate pausedOn;

    /** The meso-week the run stopped in; resume restarts that week from its first day. Null unless paused. */
    @Column(name = "paused_week")
    private Integer pausedWeek;
}
