package io.mrkuhne.mezo.feature.companion.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.type.SqlTypes;

import java.util.UUID;

@Getter
@Setter
@Entity
@Table(name = "ai_message")
@SQLDelete(sql = "update ai_message set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class AiMessageEntity extends OwnedEntity {

    public static final String ROLE_USER = "user";
    public static final String ROLE_ASSISTANT = "assistant";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "conversation_id", nullable = false)
    private AiConversationEntity conversation;

    /** Mirrors ck_ai_message_role. */
    @NotNull
    @Size(max = 16)
    @Pattern(regexp = "user|assistant")
    @Column(nullable = false, length = 16)
    private String role;

    @NotNull
    @Column(nullable = false, columnDefinition = "text")
    private String content;

    /** Tool-call audit envelope — always null in V0.2; V0.5 starts writing it. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "tool_calls", columnDefinition = "jsonb")
    private ToolCallsEnvelope toolCalls;

    /** Data references backing the answer — always null in V0.2; V0.5 starts writing it. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb")
    private RefsEnvelope refs;

    /** W3.1b: the memories ambient recall injected into this answer's prompt — null when none. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "recalled_memories", columnDefinition = "jsonb")
    private RecalledMemoriesEnvelope recalledMemories;

    /** Atlas 4.1 (context-budget): what this answer was given, in numbers and ids — null while the switch is off. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "context_manifest", columnDefinition = "jsonb")
    private ContextManifestEnvelope contextManifest;

    /** S8: what a forget request on THIS user message forgot — null when nothing. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "forgotten_memories", columnDefinition = "jsonb")
    private ForgottenMemoriesEnvelope forgottenMemories;

    /** S8: the per-message no-extract marker (forget request, forget target, widened forget). */
    @Column(name = "extraction_blocked", nullable = false)
    private boolean extractionBlocked;

    /** S9.7: what each planned read returned — NULLed by the retention scrub after 90 days,
     *  while {@link #toolCalls} (the ask) is kept forever. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "tool_outcomes", columnDefinition = "jsonb")
    private ToolOutcomesEnvelope toolOutcomes;

    /** mezo-r36n9.18: the answer mode (adaptive | thinking | fast) — null on user rows and older answers. */
    @Column(name = "answer_mode", length = 16)
    private String answerMode;

    /** mezo-r36n9.458 (D7): the smart model made this answer — null on user rows and on answers before the column. */
    @Column(name = "served_smart")
    private Boolean servedSmart;

    /** mezo-r36n9.458: what „Mélyebben” costs (credit tenths) on a quick answer standing in for a deep one. */
    @Column(name = "deeper_price_tenths")
    private Integer deeperPriceTenths;

    /** mezo-r36n9.18: up to three suggested next questions — null when none. */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "follow_ups", columnDefinition = "jsonb")
    private java.util.List<String> followUps;

    /** mezo-r36n9.313: stored_image ids sent with this user question (at most 4), as strings — null when none.
     *  Strings on purpose: a JSON-typed {@code List<UUID>} would become Hibernate's resolution for every
     *  {@code List<UUID>} and break {@code gym_profile.missing_exercise_ids} (a native uuid[]). */
    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "photo_ids", columnDefinition = "jsonb")
    private java.util.List<String> photoIdStrings;

    /** The photo ids as UUIDs (empty when none). */
    public java.util.List<java.util.UUID> getPhotoIds() {
        return photoIdStrings == null ? java.util.List.of()
                : photoIdStrings.stream().map(java.util.UUID::fromString).toList();
    }

    public void setPhotoIds(java.util.List<java.util.UUID> ids) {
        photoIdStrings = ids == null || ids.isEmpty() ? null : ids.stream().map(java.util.UUID::toString).toList();
    }

    /** mezo-r36n9.313: a short description of {@link #photoIds}, written after the answer — later turns'
     *  history carries it instead of the bytes. */
    @Column(name = "photo_note", columnDefinition = "text")
    private String photoNote;

    /** mezo-r36n9.314: the chat_file sent with this question (user rows); null when none. */
    @Column(name = "file_id", columnDefinition = "uuid")
    private java.util.UUID fileId;

    /** mezo-r36n9.314: the file's history marker, filled for the prompt window only (never stored). */
    @jakarta.persistence.Transient
    private String fileMarker;

    /** V1.3: true when the advisor chain rejected the answer even after the corrective retry. */
    @Column(nullable = false)
    private boolean degraded;
}
