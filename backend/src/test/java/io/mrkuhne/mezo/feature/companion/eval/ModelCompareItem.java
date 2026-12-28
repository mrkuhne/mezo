package io.mrkuhne.mezo.feature.companion.eval;

import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.tools.RecordingToolCallback;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.IntStream;
import tools.jackson.databind.JsonNode;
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
                               String context, List<Lookup> lookups, List<ModelCall> modelCalls, boolean empty,
                               JsonNode expected, String half) {

    /** The model comparison's item (mezo-r36n9.466): no captured calls, no expected answer, no half. */
    public ModelCompareItem(String arm, String model, String feature, String itemId, String personaId,
                            String input, String output, String error, long latencyMs, BigDecimal costUsd,
                            int calls, Integer cachedTokens, Map<String, Object> check, String modelInput,
                            String context, List<Lookup> lookups) {
        this(arm, model, feature, itemId, personaId, input, output, error, latencyMs, costUsd, calls, cachedTokens,
            check, modelInput, context, lookups, null, false, null, null);
    }

    /**
     * A case of the full measurement (mezo-r36n9.534). {@code empty} marks a function that returned nothing without
     * failing: that is a decision ("nothing worth saying"), judged as one, not an error scored 0 and not a text.
     */
    public static ModelCompareItem measured(String arm, String model, EvalCase c, String input, String output,
                                            String error, long latencyMs, BigDecimal costUsd, int calls,
                                            Integer cachedTokens, Map<String, Object> check, String context,
                                            List<Lookup> lookups, List<ModelCall> modelCalls) {
        boolean empty = error == null && (output == null || output.isBlank());
        return new ModelCompareItem(arm, model, c.feature(), c.id(), c.persona(), input, empty ? null : output, error,
            latencyMs, costUsd, calls, cachedTokens, check, null, context, lookups, modelCalls, empty, c.expected(),
            c.half());
    }

    /**
     * The steps of a measured case as items of their own: every captured call whose key is in {@code stageKeys} (and
     * is not the case's own function) becomes one item under that key, with the call's answer as the output and the
     * call itself as the grounding. A step that ran more than once gets {@code #2}, {@code #3} after the case id. The
     * step carries no cost: the case's money is on the case's own item.
     */
    public static List<ModelCompareItem> stagesOf(Set<String> stageKeys, EvalCase c, ModelCompareItem measured) {
        if (measured.modelCalls() == null || stageKeys.isEmpty()) {
            return List.of();
        }
        Map<String, Integer> seen = new java.util.HashMap<>();
        List<ModelCompareItem> stages = new java.util.ArrayList<>();
        Map<String, Object> check = new java.util.LinkedHashMap<>(Map.of("stageOf", c.feature()));
        if (measured.check() != null && measured.check().get("config") != null) {
            check.put("config", measured.check().get("config")); // a round refuses results of other settings
        }
        for (ModelCall call : measured.modelCalls()) {
            String key = call.operation() == null ? call.feature() : call.feature() + "/" + call.operation();
            if (key.equals(c.feature()) || !stageKeys.contains(key)) {
                continue;
            }
            int nth = seen.merge(key, 1, Integer::sum);
            EvalCase stage = new EvalCase(nth == 1 ? c.id() : c.id() + "#" + nth, key, c.persona(), c.asOf(), c.half(),
                c.input(), null);
            stages.add(measured(measured.arm(), call.model(), stage, measured.input(), call.response(),
                "SUCCESS".equals(call.status()) ? null : "call " + call.status(), call.latencyMs(), null, 1, null,
                check, null, measured.lookups(), List.of(call)));
        }
        return stages;
    }

    /** The result file of a function key: {@code feature/operation} becomes {@code feature__operation}. */
    public static String fileOf(String feature) {
        return feature.replace("/", "__");
    }

    /**
     * Ids already measured without an error in {@code <dir>/<file>.jsonl}. A re-run skips them, so an interrupted
     * round continues where it stopped and paid results are never thrown away; a failed case is run again and its new
     * line is appended (readers take the last line of an id).
     */
    /**
     * The configurations ({@code check.config}) a round's file already holds; a line from before the field existed
     * counts as {@code base}. A round name stands for one configuration: mixing two would average two products.
     */
    public static Set<String> configsOf(Path dir, String file) {
        Path path = dir.resolve(file + ".jsonl");
        if (!Files.exists(path)) {
            return Set.of();
        }
        try {
            Set<String> configs = new HashSet<>();
            for (String line : Files.readAllLines(path)) {
                if (!line.isBlank()) {
                    JsonNode config = JSON.readTree(line).path("check").path("config");
                    configs.add(config.isMissingNode() || config.isNull() ? "base" : config.asString());
                }
            }
            return configs;
        } catch (java.io.IOException e) {
            throw new IllegalStateException("Cannot read " + path, e);
        }
    }

    public static Set<String> finishedIds(Path dir, String file) {
        Path path = dir.resolve(file + ".jsonl");
        if (!Files.exists(path)) {
            return Set.of();
        }
        try {
            Set<String> done = new HashSet<>();
            for (String line : Files.readAllLines(path)) {
                if (line.isBlank()) {
                    continue;
                }
                JsonNode item = JSON.readTree(line);
                if (item.hasNonNull("error")) {
                    done.remove(item.get("itemId").asString());
                } else {
                    done.add(item.get("itemId").asString());
                }
            }
            return done;
        } catch (java.io.IOException e) {
            throw new IllegalStateException("Cannot read " + path, e);
        }
    }

    /** One tool call of a chat turn with the text it returned. */
    public record Lookup(String name, String args, String text, boolean failed) { }

    /** What the tools returned for a stored answer, in call order; empty when it looked nothing up. */
    public static List<Lookup> lookupsOf(AiMessageEntity message) {
        if (message.getToolOutcomes() == null) {
            return List.of();
        }
        var calls = message.getToolCalls().calls();
        var outcomes = message.getToolOutcomes().outcomes();
        return IntStream.range(0, outcomes.size()).mapToObj(i -> new Lookup(outcomes.get(i).name(),
            calls.get(i).args(), outcomes.get(i).text(), outcomes.get(i).failed())).toList();
    }

    /** What the council's tools returned; a refused or never finished read is marked as failed. */
    public static List<Lookup> lookupsOf(List<ToolCallAudit> audits) {
        return audits.stream().flatMap(audit -> audit.toolOutcomes().stream())
            .map(o -> new Lookup(o.name(), o.args(), o.result(),
                o.result() == null || o.result().equals(RecordingToolCallback.BUDGET_EXHAUSTED))).toList();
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
