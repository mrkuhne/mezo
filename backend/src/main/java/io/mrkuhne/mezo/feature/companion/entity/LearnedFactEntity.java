package io.mrkuhne.mezo.feature.companion.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.DynamicUpdate;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * An extraction candidate on its way to becoming a {@link KnowledgeFactEntity}:
 * candidate → user decision (accept/reject/refine, null until decided) → promoted_fact_id.
 * Table-only in V1.1; the extraction + confirm flow arrives with V1.2 (roadmap §V1.2).
 */
@Getter
@Setter
@Entity
// only the changed columns: a write that read the row before a forget must not put is_deleted back (mezo-r36n9.485.26)
@DynamicUpdate
@Table(name = "learned_fact")
@SQLDelete(sql = "update learned_fact set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class LearnedFactEntity extends OwnedEntity {

    /** Mirrors ck_learned_fact_source — where the proposal came from (the promoted fact inherits it). */
    public static final String SOURCE_CHAT = "chat";
    public static final String SOURCE_WEEKLY_REVIEW = "weekly_review";
    /** S9 (mezo-d6ivw.10): a weekly merge proposal — folds {@link #mergeMemberIds} into one sentence. */
    public static final String SOURCE_MERGE = "merge";

    public static final String DECISION_ACCEPT = "accept";
    public static final String DECISION_REJECT = "reject";
    public static final String DECISION_REFINE = "refine";
    public static final String DECISION_SNOOZE = "snooze";
    /** Atlas 2.3 (mezo-r36n9.485.7): the code persisted the candidate by itself (risk policy or „jegyezd meg”). */
    public static final String DECISION_AUTO = "auto";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(name = "candidate_text", nullable = false, columnDefinition = "text")
    private String candidateText;

    /** Mirrors ck_learned_fact_category — classified by the extractor at capture time (V1.2). */
    @NotNull
    @Size(max = 16)
    @Pattern(regexp = "train|fuel|health|life")
    @Column(nullable = false, length = 16)
    private String category;

    /** Mirrors ck_learned_fact_source: 'chat' = V1.2 post-turn extraction, 'weekly_review' = the
     *  Monday weekly round's proposal (mezo-d20.7.6), 'merge' = a weekly merge proposal (S9,
     *  mezo-d6ivw.10). {@code FactCandidateService.decide} derives the promoted knowledge fact's
     *  source from this — promotion must not re-label the origin. */
    @NotNull
    @Size(max = 16)
    @Pattern(regexp = "chat|weekly_review|merge")
    @Column(nullable = false, length = 16)
    private String source = SOURCE_CHAT;

    /** The ISO Monday of the weekly review that proposed this — NOT NULL exactly for
     *  source='weekly_review' (ck_learned_fact_week_start_source), null for chat candidates. */
    @Column(name = "week_start")
    private LocalDate weekStart;

    /** What the candidate rests on, in the proposer's own words — weekly candidates only; the
     *  chat extractor produces none, and an unknown evidence stays null (never a placeholder). */
    @Column(columnDefinition = "text")
    private String evidence;

    /** The chat message the candidate was extracted from (loose ref — ON DELETE SET NULL);
     *  null for a weekly candidate, which has no message behind it. */
    @Column(name = "derived_from_message_id", columnDefinition = "uuid")
    private UUID derivedFromMessageId;

    /** Mirrors ck_learned_fact_user_decision; null = undecided (the V1.2 pending inbox). */
    @Size(max = 16)
    @Pattern(regexp = "accept|reject|refine|auto")
    @Column(name = "user_decision", length = 16)
    private String userDecision;

    /** The user-edited wording when the decision is 'refine'. */
    @Column(name = "refined_text", columnDefinition = "text")
    private String refinedText;

    /** The knowledge_fact this candidate was promoted into (loose ref — ON DELETE SET NULL). */
    @Column(name = "promoted_fact_id", columnDefinition = "uuid")
    private UUID promotedFactId;

    /** Atlas 1.2 (mezo-r36n9.485.2): the current knowledge_fact this candidate replaces, as the extractor proposed and
     *  code validated; accepting the candidate supersedes it (loose ref — ON DELETE SET NULL). */
    @Column(name = "replaces_fact_id", columnDefinition = "uuid")
    private UUID replacesFactId;

    /** Atlas 2.1 (mezo-r36n9.485.5, switch structured-extraction): explicit | inferred — explicit only when the quote was
     *  found in the user's own words. Null on rows written before 2.1 or with the switch off ("unknown"). */
    @Pattern(regexp = "explicit|inferred")
    @Column(name = "explicitness", length = 10)
    private String explicitness;

    /** Atlas 2.1: none | relationship | health | special — raised by code from the category and word lists, never
     *  lowered below the model's label. */
    @Pattern(regexp = "none|relationship|health|special")
    @Column(name = "sensitivity", length = 16)
    private String sensitivity;

    /** Atlas 2.1: the closed topic tag (d-2026-12-14-nincs-projekt-memoria), owner fallback when the model gave none. */
    @Pattern(regexp = "edzes|etkezes|alvas|egeszseg|kapcsolatok|munka|szabadido|egyeb")
    @Column(name = "topic", length = 16)
    private String topic;

    /** Atlas 2.1: the model's own confidence (high | medium | low); null when it gave none. */
    @Pattern(regexp = "high|medium|low")
    @Column(name = "confidence", length = 8)
    private String confidence;

    /** Atlas 2.1: durable | temporary (a temporary fact always carries an end). */
    @Pattern(regexp = "durable|temporary")
    @Column(name = "duration", length = 10)
    private String duration;

    /** Atlas 2.1: the validity window the user stated („januárban”, „mától”), proposed; copied on acceptance. */
    @Column(name = "valid_from")
    private LocalDate validFrom;

    @Column(name = "valid_to")
    private LocalDate validTo;

    /** Atlas 2.1: the user's own words the fact rests on, as the model copied them (verified or not, see explicitness). */
    @Column(name = "evidence_quote", columnDefinition = "text")
    private String evidenceQuote;

    /** Atlas 2.2 (mezo-r36n9.485.6, switch decision-engine): the action code decided for this proposal — CREATE |
     *  SUPERSEDE | CORRECT | REFINE | ARCHIVE | REQUEST_CONFIRMATION. Null on rows written by the pre-2.2 path. */
    @Pattern(regexp = "CREATE|SUPERSEDE|CORRECT|REFINE|ARCHIVE|REQUEST_CONFIRMATION")
    @Column(name = "decision", length = 24)
    private String decision;

    /** Atlas 2.2: why (a short code string, e.g. {@code vector:0.91+label:REFINEMENT}) — never user text. */
    @Column(name = "decision_reason", length = 120)
    private String decisionReason;

    /** Atlas 2.2: the live fact a CORRECT / REFINE / ARCHIVE proposal acts on (SUPERSEDE keeps
     *  {@link #replacesFactId}); loose ref — ON DELETE SET NULL. */
    @Column(name = "target_fact_id", columnDefinition = "uuid")
    private UUID targetFactId;

    /** Atlas 2.2: how many turns said this same pending thing (a MERGE adds one instead of a duplicate proposal). */
    @Column(name = "support_count", nullable = false)
    private int supportCount = 1;

    /** Atlas 2.2: on accepting a CORRECT / REFINE, the target's text before the in-place rewrite (its history). */
    @Column(name = "previous_text", columnDefinition = "text")
    private String previousText;

    /** U9b (mezo-zpxv7): the team character that owns this fact — mirrors ck_learned_fact_owner.
     *  A producer that names none gets the category default at persist time (never null in the DB). */
    @Size(max = 16)
    @Pattern(regexp = "szunya|mocor|falat|deru|mezo")
    @Column(nullable = false, length = 16)
    private String owner;

    /** „Most ne” (U9b): hidden from the pending inbox until this instant; null = not snoozed. */
    @Column(name = "snoozed_until")
    private Instant snoozedUntil;

    /** S9 (mezo-d6ivw.10): the 2–3 knowledge facts a merge proposal would fold into one sentence —
     *  NOT NULL exactly for source='merge' (ck_learned_fact_merge_members). */
    @JdbcTypeCode(SqlTypes.ARRAY)
    @Column(name = "merge_member_ids", columnDefinition = "uuid[]")
    private List<UUID> mergeMemberIds;

    @PrePersist
    void defaultOwner() {
        if (owner == null) {
            owner = FactOwner.forCategory(category);
        }
    }
}
