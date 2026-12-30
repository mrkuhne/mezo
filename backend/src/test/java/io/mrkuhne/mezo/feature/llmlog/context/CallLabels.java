package io.mrkuhne.mezo.feature.llmlog.context;

import java.util.UUID;

/**
 * A label a test makes up. Production code can only name a constant of {@code AiFeature}; the tests of the label's
 * own machinery (routing, caps, the audit row) need labels that belong to nobody.
 */
public final class CallLabels {

    private CallLabels() {
    }

    public static LlmCallContext label(String feature, String operation, String entityKind, UUID entityId) {
        return new LlmCallContext(feature, operation, entityKind, entityId);
    }

    /** For a test that calls a model or an embedding directly, without a feature of the app around it. */
    public static LlmCallContext direct() {
        return new LlmCallContext("test_direct", null, null, null);
    }
}
