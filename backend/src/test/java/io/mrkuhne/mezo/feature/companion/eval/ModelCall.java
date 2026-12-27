package io.mrkuhne.mezo.feature.companion.eval;

import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecord;

/**
 * One model call of a measured case, uncut (mezo-r36n9.534): what the model received and what it answered. The judge
 * grounds on these, so a statement is checked against everything the model was shown, not only the first call's first
 * 6000 characters.
 */
public record ModelCall(String feature, String operation, String model, String system, String history, String user,
                        String response, String status, String callKind, long latencyMs) {

    static ModelCall of(LlmCallRecord record) {
        LlmCallContext context = record.context() == null ? LlmCallContext.UNKNOWN : record.context();
        return new ModelCall(context.feature(), context.operation(),
            record.servedModel() != null ? record.servedModel() : record.requestedModel(),
            record.systemPrompt(), record.conversationHistory(), record.userMessage(), record.responseText(),
            record.status() == null ? null : record.status().name(),
            record.callKind() == null ? null : record.callKind().name(), record.latencyMs());
    }

    /** Embedding calls carry no instruction and no answer: they are billed, not judged. */
    static boolean isEmbedding(ModelCall call) {
        return call.callKind() != null && call.callKind().startsWith("EMBED");
    }
}
