package io.mrkuhne.mezo.feature.atlas.core.inference;

import io.mrkuhne.mezo.feature.atlas.core.config.AtlasTaskClass;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import java.util.List;
import java.util.UUID;
import java.util.function.Function;

/**
 * One structured model call. {@code slug} is the {@code llm_log_history} feature (convention
 * {@code atlas_<capability>_<what>}); {@code validator} returns the violations of a parsed answer (empty = valid) and
 * may be null.
 */
public record AtlasInferenceRequest<T>(AtlasTaskClass taskClass, String slug, String operation,
                                       String entityKind, UUID entityId, String systemPrompt, String userMessage,
                                       List<CompanionLlm.InlineImage> images, Class<T> responseType,
                                       Function<T, List<String>> validator) {
}
