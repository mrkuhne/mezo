package io.mrkuhne.mezo.feature.companion.entity;

import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import jakarta.validation.constraints.AssertTrue;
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
import java.util.UUID;

/** L3 memory: a confirmed, long-lived fact about the user — top-N of these ride in every system prompt (V1.1). */
@Getter
@Setter
@Entity
// only the changed columns: a write that read the row before a forget must not put is_deleted back (mezo-r36n9.485.26)
@DynamicUpdate
@Table(name = "knowledge_fact")
@SQLDelete(sql = "update knowledge_fact set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class KnowledgeFactEntity extends OwnedEntity {

    public static final String SOURCE_CHAT = "chat";
    public static final String SOURCE_PATTERN = "pattern";
    public static final String SOURCE_MANUAL = "manual";
    /** A weekly-review candidate the user accepted (mezo-d20.7.6) — promoted via FactCandidateService. */
    public static final String SOURCE_WEEKLY_REVIEW = "weekly_review";
    /** A once-ever question's answer (round 2 S5, mezo-d58h.7.5) — the user answered a direct
     *  question with one tap, which is a confirmation in its own right and needs no Tudástár
     *  accept step. */
    public static final String SOURCE_QUESTION = "question";
    /** A csapatfal REPLY that closed an ügy with a concrete explanation (S7, mezo-d6ivw.7) —
     *  captured as a durable {@code TeamChatExceptionEntity}, mirrored here for the Tudástár. */
    public static final String SOURCE_TEAM_CHAT = "team_chat";
    /** „Rólam is" (mezo-d6ivw.13): a chat person fact the user also claimed as their own — a copy
     *  linked back through {@link #sourcePersonFactId}; it goes when the person fact goes. */
    public static final String SOURCE_PERSON_FACT = "person_fact";
    /** S9 (mezo-d6ivw.10): an accepted merge proposal — the fact promoted from a
     *  {@code LearnedFactEntity} whose {@code mergeMemberIds} it folds into one sentence. */
    public static final String SOURCE_MERGE = "merge";

    /** S6 (mezo-d6ivw.6): why a fact is muted — mirrors ck_knowledge_fact_muted_reason. */
    public static final String MUTED_USER = "user";
    public static final String MUTED_REFUTED = "refuted";
    public static final String MUTED_SUPERSEDED = "superseded";
    /** S9 (mezo-d6ivw.10): folded into another fact by an accepted merge proposal. */
    public static final String MUTED_MERGED = "merged";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(name = "fact_text", nullable = false, columnDefinition = "text")
    private String factText;

    /** Mirrors ck_knowledge_fact_category. */
    @NotNull
    @Size(max = 16)
    @Pattern(regexp = "train|fuel|health|life")
    @Column(nullable = false, length = 16)
    private String category;

    /** Mirrors ck_knowledge_fact_source — V1.1 creates only 'manual'; 'chat' = V1.2 extraction,
     *  'pattern' = V3.3 promotion, 'weekly_review' = an accepted weekly lesson (mezo-d20.7.6),
     *  'question' = a once-ever question's answer (mezo-d58h.7.5), 'team_chat' = a csapatfal
     *  REPLY exception (S7, mezo-d6ivw.7), 'person_fact' = a „Rólam is" copy (mezo-d6ivw.13),
     *  'merge' = an accepted weekly merge proposal (S9, mezo-d6ivw.10). */
    @NotNull
    @Size(max = 16)
    @Pattern(regexp = "chat|pattern|manual|weekly_review|question|team_chat|person_fact|merge")
    @Column(nullable = false, length = 16)
    private String source;

    /** How many times the fact was re-confirmed/re-detected (V1.3 redundancy + V3.3 recurrence increment it). */
    @Column(name = "reinforcement_count", nullable = false)
    private int reinforcementCount;

    /** Whether the fact competes for the top-N system-prompt injection slots. */
    @Column(name = "include_in_prompt", nullable = false)
    private boolean includeInPrompt = true;

    @Column(name = "last_reinforced_at")
    private Instant lastReinforcedAt;

    /** Pinned active facts remain eligible even when lexical relevance is weak. */
    @Column(nullable = false)
    private boolean pinned;

    @Column(name = "valid_from")
    private LocalDate validFrom;

    @Column(name = "valid_to")
    private LocalDate validTo;

    /** Atlas 2.1 (mezo-r36n9.485.5, copied from the accepted candidate): explicit | inferred — explicit only when the quote was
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

    /** Atlas 2.3 (mezo-r36n9.485.7): the risk policy learned it by itself. */
    public static final String AUTO_LEARNED = "auto";
    /** Atlas 2.3: the owner asked for it („jegyezd meg”). */
    public static final String AUTO_REMEMBERED = "remember";

    /** Atlas 2.3: when the code persisted it without a yes; null = the owner decided it (or it predates 2.3). */
    @Column(name = "auto_learned_at")
    private Instant autoLearnedAt;

    /** Atlas 2.3: {@link #AUTO_LEARNED} | {@link #AUTO_REMEMBERED}; null with {@link #autoLearnedAt}. */
    @Pattern(regexp = "auto|remember")
    @Column(name = "auto_learned_kind", length = 12)
    private String autoLearnedKind;

    /** A superseded fact stays auditable but ordinary retrieval excludes it. */
    @Column(name = "superseded_by", columnDefinition = "uuid")
    private UUID supersededBy;

    /** Unresolved contradictions remain linked so retrieval can surface both sides. */
    @Column(name = "conflicts_with", columnDefinition = "uuid")
    private UUID conflictsWith;

    @NotNull
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(nullable = false, columnDefinition = "jsonb")
    private MemoryProvenanceEnvelope provenance = MemoryProvenanceEnvelope.empty();

    /** U9b (mezo-zpxv7): the team character that owns this fact — mirrors ck_knowledge_fact_owner.
     *  A producer that names none gets the category default at persist time (never null in the DB). */
    @Size(max = 16)
    @Pattern(regexp = "szunya|mocor|falat|deru|mezo")
    @Column(nullable = false, length = 16)
    private String owner;

    /** S6: null while the fact is active; set together with include_in_prompt=false. */
    @Size(max = 16)
    @Pattern(regexp = "user|refuted|superseded|merged")
    @Column(name = "muted_reason", length = 16)
    private String mutedReason;

    /** mezo-d6ivw.13: the person_fact this row copies (source = person_fact only); at most one live
     *  copy per person fact (uq_knowledge_fact_source_person_fact). */
    @Column(name = "source_person_fact_id", columnDefinition = "uuid")
    private UUID sourcePersonFactId;

    /** S6: when it was muted; null when active or when a pre-S6 mute was backfilled. */
    @Column(name = "muted_at")
    private Instant mutedAt;

    /** mezo-r36n9.319 („Így van"): when the owner last confirmed the fact is still true; null = never. */
    @Column(name = "owner_confirmed_at")
    private Instant ownerConfirmedAt;

    @AssertTrue(message = "valid_to must not precede valid_from")
    public boolean isValidityRangeValid() {
        return validFrom == null || validTo == null || !validTo.isBefore(validFrom);
    }

    /** S6: the ONE way to silence a fact — the prompt seat and the reason move together. */
    public void mute(String reason, Instant at) {
        this.includeInPrompt = false;
        this.mutedReason = reason;
        this.mutedAt = at;
    }

    /**
     * mezo-r36n9.485.26: links this fact to the one that replaced it (a supersession or a merge) and remembers the
     * validity end it had of its own, so {@link #releaseSuccessor} can give it back.
     */
    public void replaceBy(UUID successorId) {
        if (supersededBy == null) {
            provenance = envelope().withOwnValidTo(validTo);
        }
        supersededBy = successorId;
    }

    /**
     * Drops the successor link (the successor was forgotten, or the owner revived this fact). The end the supersession
     * wrote goes with it; an end the fact had of its own comes back. Keyed on the link, not the muted reason: a later
     * refute or mute may have rewritten the reason. A row replaced before the own end was remembered: a merge never
     * wrote an end, so there the end is its own; a supersession's is cleared, as before.
     */
    public void releaseSuccessor() {
        if (supersededBy == null) {
            return;
        }
        LocalDate own = envelope().ownValidTo();
        if (own != null) {
            validTo = own;
            provenance = envelope().withOwnValidTo(null);
        } else if (!MUTED_MERGED.equals(mutedReason)) {
            validTo = null;
        }
        supersededBy = null;
    }

    private MemoryProvenanceEnvelope envelope() {
        return provenance == null ? MemoryProvenanceEnvelope.empty() : provenance;
    }

    /** S6: re-enable clears the reason, whatever it was (the user may revive a superseded fact).
     *  A revived superseded fact drops its successor link too — retrieval and the S7 owner read
     *  both skip rows with {@code superseded_by} set, so keeping it would re-enable in name only. */
    public void unmute() {
        releaseSuccessor(); // Atlas 1.2: the supersession's validity end goes with the link (before the reason does)
        this.includeInPrompt = true;
        this.mutedReason = null;
        this.mutedAt = null;
    }

    @PrePersist
    void defaultOwner() {
        if (owner == null) {
            owner = FactOwner.forCategory(category);
        }
    }
}
