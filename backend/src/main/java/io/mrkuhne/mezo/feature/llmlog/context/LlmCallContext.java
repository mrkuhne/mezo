package io.mrkuhne.mezo.feature.llmlog.context;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.ai.DerivedOperation;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/**
 * WHY a call happened — the grouping axes of every cost report (mezo-2zyu). The LLM adapter knows
 * the model and the token counts but nothing about the caller; this is the ambient breadcrumb the
 * call site leaves behind (see {@link LlmCallContextHolder}).
 *
 * <p>It can only be made from an {@link AiFeature} (mezo-r36n9.585), so a call that is not on that list — and
 * therefore has not said what it sees of the owner's life and how it stays true — does not compile.
 */
public final class LlmCallContext {

    /** What {@link LlmCallContextHolder} reports when a call site named nothing: stored as {@code unbound}. */
    public static final LlmCallContext UNBOUND = new LlmCallContext("unbound", null, null, null);

    private final String feature;
    private final String operation;
    private final String entityKind;
    private final UUID entityId;

    LlmCallContext(String feature, String operation, String entityKind, UUID entityId) {
        this.feature = feature;
        this.operation = operation;
        this.entityKind = entityKind;
        this.entityId = entityId;
    }

    /** For a feature with one operation, or none. */
    public static LlmCallContext of(AiFeature feature) {
        if (feature.operations().size() > 1) {
            throw refused(feature, null);
        }
        return new LlmCallContext(feature.feature(), feature.operations().stream().findFirst().orElse(null), null,
            null);
    }

    public static LlmCallContext of(AiFeature feature, String operation) {
        return of(feature, operation, null, null);
    }

    /**
     * @param operation  which of the feature's own operations
     * @param entityKind domain object the call was about (e.g. {@code meal}) — free-form, no FK
     * @param entityId   that object's id, when there is one
     */
    public static LlmCallContext of(AiFeature feature, String operation, String entityKind, UUID entityId) {
        if (!feature.operations().contains(operation)) {
            throw refused(feature, operation);
        }
        return new LlmCallContext(feature.feature(), operation, entityKind, entityId);
    }

    /** The same call, about this object. */
    public LlmCallContext about(String aboutKind, UUID aboutId) {
        return new LlmCallContext(feature, operation, aboutKind, aboutId);
    }

    /** A helper call made for this one: the same feature, the operation marked. */
    public LlmCallContext derived(DerivedOperation helper) {
        return derived(helper, entityKind, entityId);
    }

    public LlmCallContext derived(DerivedOperation helper, String helperEntityKind, UUID helperEntityId) {
        return new LlmCallContext(feature, helper.of(operation), helperEntityKind, helperEntityId);
    }

    /** Call-site slug, the primary grouping axis (e.g. {@code companion_chat}). */
    public String feature() {
        return feature;
    }

    /** Finer-grained operation inside the feature (optional). */
    public String operation() {
        return operation;
    }

    public String entityKind() {
        return entityKind;
    }

    public UUID entityId() {
        return entityId;
    }

    /** False when nobody said what the call is for. */
    public boolean bound() {
        return !UNBOUND.feature.equals(feature);
    }

    /**
     * False for a call whose prompt and answer must never be persisted in the audit log — the row keeps cost,
     * tokens and the true payload size, and is stamped scrubbed at write time: the money and the mail features.
     */
    public boolean keepsPayload() {
        return AiFeature.keepsPayload(feature);
    }

    /** True when this context is the admin explorer's dry-run replay. */
    public boolean isAdminReplay() {
        return AiFeature.ADMIN_REPLAY.feature().equals(feature);
    }

    private static SystemRuntimeErrorException refused(AiFeature feature, String operation) {
        return new SystemRuntimeErrorException(SystemMessage.error("LIFELOG_AI_OPERATION_UNKNOWN")
            .params(List.of(feature.name(), String.valueOf(operation))).build(),
            HttpStatus.INTERNAL_SERVER_ERROR);
    }

    @Override
    public boolean equals(Object other) {
        return other instanceof LlmCallContext that && Objects.equals(feature, that.feature)
            && Objects.equals(operation, that.operation) && Objects.equals(entityKind, that.entityKind)
            && Objects.equals(entityId, that.entityId);
    }

    @Override
    public int hashCode() {
        return Objects.hash(feature, operation, entityKind, entityId);
    }

    @Override
    public String toString() {
        return feature + "/" + operation + (entityKind == null ? "" : " (" + entityKind + " " + entityId + ")");
    }
}
