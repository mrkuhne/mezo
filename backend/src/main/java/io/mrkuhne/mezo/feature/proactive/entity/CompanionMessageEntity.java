package io.mrkuhne.mezo.feature.proactive.entity;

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
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

/**
 * One generated companion-feed message per user+day+kind (companion-feed, spec §4). Regenerable
 * data: uniqueness is a PARTIAL index (uq_companion_message_created_by_date_kind where
 * is_deleted = false), so a staleness path can soft-delete + reinsert.
 */
@Getter
@Setter
@Entity
@Table(name = "companion_message")
@SQLDelete(sql = "update companion_message set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class CompanionMessageEntity extends OwnedEntity {

    public static final String KIND_MORNING = "morning";
    public static final String KIND_SLEEP = "sleep";
    public static final String KIND_WEIGHT = "weight";
    public static final String KIND_MIDDAY = "midday";
    public static final String KIND_EVENING = "evening";
    /** The three messages the app shows on Ma's lead card, in the order of the day (mezo-r36n9.574). */
    public static final List<String> DAILY_KINDS = List.of(KIND_MORNING, KIND_MIDDAY, KIND_EVENING);
    /** W5.2 (bd mezo-b3pp.19): config-text intervention card — the only kind whose envelope
     *  carries an {@code interventionKey}; never LLM-generated. */
    public static final String KIND_INTERVENTION = "intervention";
    /** Emberek S6 (mezo-06o0.8): napi megfigyelés az emberi körről — az Emberek hub
     *  Mezo-sávja ezt mutatja, és a Napi Mezo szálban is megjelenik. */
    public static final String KIND_PEOPLE = "people";
    /** Setup card (S3, bd mezo-d58h.3, spec 2026-09-03 §4 setup table): the user's CONFIGURATION
     *  contradicts what coaching needs (no sleep goal; a sleep plan that cannot fit the evening
     *  schedule). Config text, never LLM-generated; the envelope carries {@code setupKey} so the
     *  weekly re-emit cooldown can be keyed per check. */
    public static final String KIND_SETUP = "setup";
    /** Advice card (S4, bd mezo-d58h.4, spec 2026-09-03 §5): the SINGLE coaching card of the day.
     *  Successor to {@code intervention} and {@code setup} — after S4 nothing writes those two,
     *  and this kind's row is picked across ALL tiers by {@code AdvicePriority}. Its envelope
     *  carries {@code adviceKey} (the severity key: flag key or setup-check key), {@code facts}
     *  (deterministic, rule-provided) and {@code suggestions} (config text); the body is ONE
     *  paragraph of LLM prose over those facts, or the template fallback. */
    public static final String KIND_ADVICE = "advice";

    /** Round 2 S2 (bd mezo-d58h.7.2, spec §12): the ~15:00 training-day hydration checkpoint.
     *  DETERMINISTIC config text (the {@code intervention}/{@code setup} precedent), never LLM
     *  prose, and written ONLY when the pro-rated shortfall holds — so a missing row is the
     *  normal, honest case, not a failure. */
    public static final String KIND_HYDRATION = "hydration";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    /** The day this message is FOR — not when it was generated. */
    @NotNull
    @Column(name = "message_date", nullable = false)
    private LocalDate messageDate;

    /** Which feed slot this message fills (morning/sleep/weight/midday/evening). */
    @NotNull
    @Column(nullable = false, length = 16)
    private String kind;

    /** The generated content — eyebrow + paragraphs + model-selected refs. */
    @NotNull
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(nullable = false, columnDefinition = "jsonb")
    private CompanionMessageEnvelope content;

    /** When the LLM call produced this row. */
    @NotNull
    @Column(name = "generated_at", nullable = false)
    private Instant generatedAt;
}
