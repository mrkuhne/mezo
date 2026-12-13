package io.mrkuhne.mezo.feature.atlas.agent.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

/** The ledger row of one step of an agent plan card: what ran, under which key, and what taking it back needs. */
@Getter
@Setter
@Entity
@Table(name = "atlas_plan_step")
@SQLDelete(sql = "update atlas_plan_step set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class AtlasPlanStepEntity extends OwnedEntity {

    public static final String PENDING = "pending";
    public static final String DONE = "done";
    public static final String FAILED = "failed";
    public static final String SKIPPED = "skipped";
    public static final String UNDONE = "undone";
    public static final String UNDO_REFUSED = "undo_refused";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    /** The chat_action id (no foreign key: see the changeset). */
    @Column(name = "action_id", nullable = false, updatable = false)
    private UUID actionId;

    @Column(name = "step_index", nullable = false, updatable = false)
    private short stepIndex;

    @Column(nullable = false, length = 24)
    private String type;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb", nullable = false)
    private Map<String, Object> args;

    @Column(nullable = false, length = 16)
    private String state = PENDING;

    @Column(name = "idempotency_key", nullable = false, updatable = false)
    private UUID idempotencyKey;

    /** What the child handler's own undo needs; null = the step cannot be taken back. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb")
    private Map<String, Object> undo;

    @Column(name = "error_code", length = 64)
    private String errorCode;

    @Column(name = "executed_at")
    private Instant executedAt;

    @Column(name = "undone_at")
    private Instant undoneAt;
}
