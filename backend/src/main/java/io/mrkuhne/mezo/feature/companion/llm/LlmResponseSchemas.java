package io.mrkuhne.mezo.feature.companion.llm;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import org.springframework.core.io.ClassPathResource;

/**
 * The strict answer schema a feature's call must follow, by {@code LlmCallContext.feature()}
 * (mezo-r36n9.225). Without one the cheap tier misplaces braces and quotes in long nested JSON, on
 * every reasoning level; a strict schema makes the structure the provider's job. A feature listed
 * here must use the same answer shape on ALL its calls. OpenAI only — Gemini ignores it.
 */
final class LlmResponseSchemas {

    private static final Map<String, String> BY_FEATURE =
        Map.of("recipe_breakdown", load("llm-schema/recipe_breakdown.json"),
            "meal_draft", load("llm-schema/meal_draft.json"));

    private LlmResponseSchemas() {
    }

    /** {@code null} = no schema, free-form answer. */
    static String forFeature(String feature) {
        return feature == null ? null : BY_FEATURE.get(feature);
    }

    private static String load(String path) {
        try (InputStream in = new ClassPathResource(path).getInputStream()) {
            return new String(in.readAllBytes(), StandardCharsets.UTF_8);
        } catch (IOException e) {
            throw new UncheckedIOException("Missing LLM response schema " + path, e);
        }
    }
}
