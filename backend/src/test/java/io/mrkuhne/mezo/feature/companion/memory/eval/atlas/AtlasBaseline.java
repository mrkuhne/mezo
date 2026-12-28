package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasEvalMetrics.AtlasReport;
import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasEvalMetrics.Direction;
import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasEvalMetrics.Metric;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import org.springframework.core.io.ClassPathResource;

/**
 * The ratchet (mezo-r36n9.485.1): {@code eval/memory/atlas-v1/baseline.json} holds the committed value of every
 * directional metric per switch set; a run that is worse on any of them fails. A slice updates the file only when a
 * number improves, in the same commit as the change that improved it.
 */
public final class AtlasBaseline {

    static final String RESOURCE = "eval/memory/atlas-v1/baseline.json";
    private static final double EPSILON = 1e-9;
    private static final ObjectMapper MAPPER = new ObjectMapper().enable(SerializationFeature.INDENT_OUTPUT);

    private AtlasBaseline() {
    }

    /** switch set → metric → committed value; empty when the file does not exist yet. */
    public static Map<String, Map<String, Double>> load() {
        ClassPathResource resource = new ClassPathResource(RESOURCE);
        if (!resource.exists()) {
            return Map.of();
        }
        try (InputStream in = resource.getInputStream()) {
            return MAPPER.readValue(in, new TypeReference<Map<String, Map<String, Double>>>() { });
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /**
     * Every directional metric that is worse than its committed value, as readable lines (empty = holds). A metric the
     * row has no value for, and a committed one the run no longer measures, are listed too: neither is being held.
     */
    public static List<String> regressions(AtlasReport report, Map<String, Double> committed) {
        List<String> worse = new ArrayList<>();
        report.metrics().forEach((name, metric) -> {
            Double base = committed.get(name);
            if (metric.direction() == Direction.INFO) {
                return;
            }
            if (base == null) {
                worse.add(name + ": " + metric.value() + " has no committed value in the baseline");
                return;
            }
            boolean regressed = metric.direction() == Direction.HIGHER
                    ? metric.value() < base - EPSILON
                    : metric.value() > base + EPSILON;
            if (regressed) {
                worse.add(name + ": " + metric.value() + " is worse than the baseline " + base);
            }
        });
        committed.keySet().stream().filter(name -> !report.metrics().containsKey(name)).sorted()
                .forEach(name -> worse.add(name + ": in the baseline, but no longer measured"));
        return worse;
    }

    /** The directional values of {@code report}, in the file's shape, for a new or improved baseline. */
    public static Map<String, Double> directional(AtlasReport report) {
        Map<String, Double> values = new TreeMap<>();
        report.metrics().forEach((name, metric) -> {
            if (metric.direction() != Direction.INFO) {
                values.put(name, metric.value());
            }
        });
        return values;
    }

    /** Writes report.json and report.md under {@code dir}. */
    public static void write(AtlasReport report, String switchSet, Map<String, Long> counts, Path dir) {
        try {
            Files.createDirectories(dir);
            Map<String, Object> json = new LinkedHashMap<>();
            json.put("switchSet", switchSet);
            json.put("counts", counts);
            json.put("metrics", report.metrics());
            json.put("baselineShape", Map.of(switchSet, directional(report)));
            MAPPER.writeValue(dir.resolve("report.json").toFile(), json);
            StringBuilder md = new StringBuilder("# Atlas memory eval — " + switchSet + "\n\n")
                    .append("| Metric | Value | n | Direction | Failures |\n|---|---|---|---|---|\n");
            report.metrics().forEach((name, m) -> md.append("| ").append(name).append(" | ")
                    .append(String.format(java.util.Locale.ROOT, "%.4f", m.value())).append(" | ").append(m.n())
                    .append(" | ").append(m.direction()).append(" | ").append(m.failures().size()).append(" |\n"));
            md.append("\n## Failures\n\n");
            report.metrics().forEach((name, m) -> m.failures().forEach(f -> md.append("- ").append(name).append(": ")
                    .append(f).append('\n')));
            Files.writeString(dir.resolve("report.md"), md);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /** Every probe's observation, for failure analysis. */
    public static void writeObservations(List<ProbeObservation> observations, Path dir) {
        try {
            Files.createDirectories(dir);
            MAPPER.writeValue(dir.resolve("observations.json").toFile(), observations);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    static Metric metric(double value, Direction direction) {
        return new Metric(value, 1, direction, List.of());
    }
}
