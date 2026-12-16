package io.mrkuhne.mezo.feature.companion.eval;

import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.Map;
import tools.jackson.databind.json.JsonMapper;

/**
 * One measured item of the model comparison (mezo-r36n9.466): what went in, what came out, what it cost and how long
 * it took, for ONE arm. One JSON line per item in {@code target/eval/model-compare/<arm>/<feature>.jsonl}; the judge
 * and report scripts under {@code scripts/eval} read exactly these fields.
 *
 * <p>{@code error} is set when the call threw or returned nothing usable; such an item is kept (it scores 0), never
 * dropped. {@code costUsd} is the sum over every llm_log row the item produced, null only when it made no call.
 */
public record ModelCompareItem(String arm, String model, String feature, String itemId, String personaId,
                               String input, String output, String error, long latencyMs, BigDecimal costUsd,
                               int calls, Integer cachedTokens, Map<String, Object> check, String modelInput) {

    private static final JsonMapper JSON = JsonMapper.builder().build();

    /** The arm's output directory; created on demand. */
    public static Path dir(String armId) {
        return Path.of(System.getProperty("mezo.eval.output-root", "target/eval/model-compare"), armId);
    }

    /** Appends this item to {@code <dir>/<file>.jsonl}. */
    public void appendTo(Path dir, String file) {
        try {
            Files.createDirectories(dir);
            Files.writeString(dir.resolve(file + ".jsonl"), JSON.writeValueAsString(this) + "\n",
                StandardOpenOption.CREATE, StandardOpenOption.APPEND);
        } catch (java.io.IOException e) {
            throw new IllegalStateException("Cannot write " + file + ".jsonl", e);
        }
    }

    /** Starts the feature file afresh, so a re-run never mixes two runs. */
    public static void truncate(Path dir, String file) {
        try {
            Files.createDirectories(dir);
            Files.deleteIfExists(dir.resolve(file + ".jsonl"));
        } catch (java.io.IOException e) {
            throw new IllegalStateException("Cannot reset " + file + ".jsonl", e);
        }
    }
}
