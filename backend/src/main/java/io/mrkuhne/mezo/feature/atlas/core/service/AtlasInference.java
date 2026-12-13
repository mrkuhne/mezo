package io.mrkuhne.mezo.feature.atlas.core.service;

import io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasTaskClass;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasTier;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceRequest;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceResult;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceResult.Status;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceStats;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/**
 * The one entry for Atlas model calls (architecture §5): the tier comes from {@code mezo.atlas.routing}, the call runs
 * inside an {@link LlmCallContext} so the router, the budget gate and the {@code llm_log_history} writer apply, and a
 * structured answer is parsed strictly, validated and, when it fails, repaired a bounded number of times. A malformed
 * answer never throws; a budget refusal propagates as everywhere else.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AtlasInference {

    static final String REPAIR_NOTE = "\n\n[Javítás] Az előző válaszod nem volt elfogadható. Hibák:\n%s\n"
        + "Válaszolj újra, kizárólag a javított JSON-nal, minden más szöveg nélkül.";

    private static final JsonMapper STRICT = JsonMapper.builder()
        .enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES)
        .build();

    private final ObjectProvider<CompanionLlm> llm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final AtlasProperties properties;
    private final AtlasInferenceStats stats;

    public <T> AtlasInferenceResult<T> infer(UUID owner, AtlasInferenceRequest<T> request) {
        CompanionLlm model = llm.getIfAvailable();
        if (model == null) {
            stats.record(request.taskClass(), AtlasInferenceStats.UNAVAILABLE, 0);
            return new AtlasInferenceResult<>(Status.UNAVAILABLE, null, 0, List.of("no_model"));
        }
        int maxLaps = properties.inference().maxRepairAttempts();
        String user = request.userMessage();
        List<String> violations = List.of();
        int attempts = 0;
        for (int lap = 0; lap <= maxLaps; lap++) {
            attempts++;
            String raw;
            try {
                raw = call(model, request, user);
            } catch (SystemRuntimeErrorException e) {
                throw e; // the budget gate and the call quota refuse with their own status
            } catch (RuntimeException e) {
                log.warn("Atlas model call failed: slug={} operation={} error={}",
                    request.slug(), request.operation(), e.getClass().getSimpleName());
                stats.record(request.taskClass(), AtlasInferenceStats.UNAVAILABLE, attempts - 1);
                return new AtlasInferenceResult<>(Status.UNAVAILABLE, null, attempts, List.of("provider_error"));
            }
            Parsed<T> parsed = parse(raw, request);
            violations = parsed.violations();
            if (parsed.value() != null) {
                List<String> checked = request.validator() == null ? List.of() : request.validator().apply(parsed.value());
                violations = checked == null ? List.of() : checked;
                if (violations.isEmpty()) {
                    Status status = lap == 0 ? Status.VALID : Status.REPAIRED;
                    stats.record(request.taskClass(), lap == 0 ? AtlasInferenceStats.VALID : AtlasInferenceStats.REPAIRED, attempts - 1);
                    return new AtlasInferenceResult<>(status, parsed.value(), attempts, List.of());
                }
            }
            user = request.userMessage() + REPAIR_NOTE.formatted(String.join("\n", violations));
        }
        stats.record(request.taskClass(), AtlasInferenceStats.INVALID, attempts - 1);
        return new AtlasInferenceResult<>(Status.INVALID, null, attempts, violations);
    }

    /**
     * {@link #infer} for OPTIONAL model use (a rewording on top of a computed result): a budget or quota refusal does
     * not propagate, it comes back as {@code UNAVAILABLE} with the violation {@code refused}, so the caller keeps its
     * computed fallback instead of failing the whole request.
     */
    public <T> AtlasInferenceResult<T> tryInfer(UUID owner, AtlasInferenceRequest<T> request) {
        try {
            return infer(owner, request);
        } catch (SystemRuntimeErrorException e) {
            stats.record(request.taskClass(), AtlasInferenceStats.UNAVAILABLE, 0);
            return new AtlasInferenceResult<>(Status.UNAVAILABLE, null, 1, List.of("refused"));
        }
    }

    /** {@link #text} for OPTIONAL model use: {@code ""} also when the budget or the quota refuses the call. */
    public String tryText(UUID owner, AtlasTaskClass taskClass, String slug, String operation,
                          String systemPrompt, String userMessage) {
        try {
            return text(owner, taskClass, slug, operation, systemPrompt, userMessage);
        } catch (SystemRuntimeErrorException e) {
            stats.record(taskClass, AtlasInferenceStats.UNAVAILABLE, 0);
            return "";
        }
    }

    /** Prose (a caption, a sentence): the trimmed answer, {@code ""} when no model is there or the call failed. */
    public String text(UUID owner, AtlasTaskClass taskClass, String slug, String operation,
                       String systemPrompt, String userMessage) {
        CompanionLlm model = llm.getIfAvailable();
        if (model == null) {
            stats.record(taskClass, AtlasInferenceStats.UNAVAILABLE, 0);
            return "";
        }
        try {
            String answer = run(model, taskClass, new LlmCallContext(slug, operation, null, null),
                systemPrompt, userMessage, List.of());
            String text = answer == null ? "" : answer.strip();
            stats.record(taskClass, text.isEmpty() ? AtlasInferenceStats.UNAVAILABLE : AtlasInferenceStats.VALID, 0);
            return text;
        } catch (SystemRuntimeErrorException e) {
            throw e;
        } catch (RuntimeException e) {
            log.warn("Atlas text call failed: slug={} operation={} error={}", slug, operation, e.getClass().getSimpleName());
            stats.record(taskClass, AtlasInferenceStats.UNAVAILABLE, 0);
            return "";
        }
    }

    private <T> String call(CompanionLlm model, AtlasInferenceRequest<T> request, String user) {
        LlmCallContext context = new LlmCallContext(request.slug(), request.operation(), request.entityKind(), request.entityId());
        return run(model, request.taskClass(), context, request.systemPrompt(), user, request.images());
    }

    private String run(CompanionLlm model, AtlasTaskClass taskClass, LlmCallContext context,
                       String system, String user, List<CompanionLlm.InlineImage> images) {
        boolean smart = properties.routing().tierOf(taskClass) == AtlasTier.SMART;
        return llmCallContextHolder.runWith(context, smart, () -> {
            if (images != null && !images.isEmpty()) {
                return model.complete(system, user, images);
            }
            return smart ? model.completeSmart(system, user) : model.complete(system, user);
        });
    }

    private <T> Parsed<T> parse(String raw, AtlasInferenceRequest<T> request) {
        if (raw == null || raw.isBlank()) {
            return new Parsed<>(null, List.of("empty_answer"));
        }
        if (raw.length() > properties.inference().maxResponseChars()) {
            return new Parsed<>(null, List.of("answer_too_long"));
        }
        int start = raw.indexOf('{');
        int end = raw.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return new Parsed<>(null, List.of("no_json_object"));
        }
        try {
            T value = STRICT.readValue(raw.substring(start, end + 1), request.responseType());
            return value == null ? new Parsed<>(null, List.of("empty_object")) : new Parsed<>(value, List.of());
        } catch (JacksonException e) {
            String reason = e.getOriginalMessage() == null ? "unreadable" : e.getOriginalMessage().replaceAll("\\s+", " ");
            List<String> violations = new ArrayList<>();
            violations.add("json_invalid: " + (reason.length() <= 200 ? reason : reason.substring(0, 200)));
            return new Parsed<>(null, violations);
        }
    }

    private record Parsed<T>(T value, List<String> violations) {
    }
}
