package io.mrkuhne.mezo.feature.meal.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Basic;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

/**
 * One background AI meal draft (mezo-r36n9.303): submitted by the phone, filled by the worker, consumed when he
 * saved or dropped it. {@code draft} holds the serialized {@code MealAiDraftResponse}; the photo bytes are cleared
 * as soon as the worker has finished with them.
 */
@Getter
@Setter
@Entity
@Table(name = "meal_draft_job")
public class MealDraftJobEntity extends OwnedEntity {

    public static final String PENDING = "pending";
    public static final String RUNNING = "running";
    public static final String READY = "ready";
    public static final String FAILED = "failed";
    public static final String CONSUMED = "consumed";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "client_ref", nullable = false, columnDefinition = "uuid")
    private UUID clientRef;

    @Column(nullable = false)
    private String status = PENDING;

    @Column(name = "meal_date", nullable = false)
    private LocalDate mealDate;

    @Column(name = "input_text")
    private String inputText;

    @Basic(fetch = FetchType.LAZY)
    @JdbcTypeCode(SqlTypes.VARBINARY)
    @Column(name = "photo_bytes", columnDefinition = "bytea")
    private byte[] photoBytes;

    @Column(name = "photo_mime")
    private String photoMime;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb")
    private String draft;

    @Column(name = "error_code")
    private String errorCode;

    @Column(name = "started_at")
    private Instant startedAt;

    @Column(name = "finished_at")
    private Instant finishedAt;
}
