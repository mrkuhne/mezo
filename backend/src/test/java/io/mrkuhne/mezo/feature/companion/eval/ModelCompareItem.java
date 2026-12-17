package io.mrkuhne.mezo.feature.companion.eval;

import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.List;
import java.util.Map;
import java.util.stream.IntStream;
import tools.jackson.databind.json.JsonMapper;

/**
 * One measured item of the model comparison (mezo-r36n9.466): what went in, what came out, what it cost and how long
 * it took, for ONE arm. One JSON line per item in {@code target/eval/model-compare/<arm>/<feature>.jsonl}; the judge
 * and report scripts under {@code scripts/eval} read exactly these fields.
 *
 * <p>{@code error} is set when the call threw or returned nothing usable; such an item is kept (it scores 0), never
 * dropped. {@code costUsd} is the sum over every llm_log row the item produced, null only when it made no call.
 *
 * <p>Chat only (mezo-r36n9.493): {@code context} is the app's own snapshot of the user's data and {@code lookups} what the
 * tools returned for this answer. Without them the judge marks true, looked-up facts as invented.
 */
public record ModelCompareItem(String arm, String model, String feature, String itemId, String personaId,
                               String input, String output, String error, long latencyMs, BigDecimal costUsd,
                               int calls, Integer cachedTokens, Map<String, Object> check, String modelInput,
                               String context, List<Lookup> lookups) {

    /** One tool call of a chat turn with the text it returned. */
    public record Lookup(String name, String args, String text, boolean failed) { }

    /** What the tools returned for a stored answer, in call order; empty when it looked nothing up. */
    static List<Lookup> lookupsOf(AiMessageEntity message) {
        if (message.getToolOutcomes() == null) {
            return List.of();
        }
        var calls = message.getToolCalls().calls();
        var outcomes = message.getToolOutcomes().outcomes();
        return IntStream.range(0, outcomes.size()).mapToObj(i -> new Lookup(outcomes.get(i).name(),
            calls.get(i).args(), outcomes.get(i).text(), outcomes.get(i).failed())).toList();
    }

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
