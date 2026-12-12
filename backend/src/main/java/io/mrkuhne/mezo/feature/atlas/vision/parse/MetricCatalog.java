package io.mrkuhne.mezo.feature.atlas.vision.parse;

import java.text.Normalizer;
import java.util.List;
import java.util.Locale;
import java.util.Optional;

/**
 * The metrics the import knows by name (hu + en labels), the unit each is normalised to, its plausible range and the
 * duplicate tolerance. Only {@code weight} has a domain write service the import may call; every other metric, and
 * every label it does not know, is preview-only.
 */
public final class MetricCatalog {

    /** One known metric. */
    public record Metric(String key, String unit, Dimension dimension, double plausibleMin, double plausibleMax,
                         double hardMin, double hardMax, double tolerance, boolean writable, List<String> aliases) {
    }

    public static final String WEIGHT = "weight";

    private static final List<Metric> METRICS = List.of(
        new Metric(WEIGHT, "kg", Dimension.MASS, 30, 300, 0, 999.99, 0.1, true,
            List.of("weight", "body weight", "weight kg", "suly", "testsuly", "testtomeg", "meres", "mass")),
        new Metric("body_fat_pct", "%", Dimension.PERCENT, 3, 60, 0, 100, 0.5, false,
            List.of("body fat", "fat", "bodyfat", "testzsir", "zsir", "testzsirszazalek")),
        new Metric("resting_hr", "bpm", Dimension.RATE, 30, 120, 0, 250, 2, false,
            List.of("resting heart rate", "resting hr", "heart rate", "pulse", "pulzus", "nyugalmi pulzus", "szivritmus")),
        new Metric("steps", "steps", Dimension.COUNT, 0, 60000, 0, 200000, 100, false,
            List.of("steps", "step count", "lepes", "lepesszam")),
        new Metric("energy_kcal", "kcal", Dimension.ENERGY, 0, 6000, 0, 20000, 10, false,
            List.of("calories", "energy", "kcal", "kaloria", "energia", "bevitel")),
        new Metric("sleep_h", "hours", Dimension.TIME, 0, 14, 0, 24, 0.1, false,
            List.of("sleep", "sleep duration", "alvas", "alvasido", "alvas hossza")),
        new Metric("waist_cm", "cm", Dimension.LENGTH, 40, 200, 0, 400, 1, false,
            List.of("waist", "waist circumference", "dereke", "derek", "derekbosag")));

    private MetricCatalog() {
    }

    /** The metric a column header or label names, or empty (then the field is preview-only under {@code other:<label>}). */
    public static Optional<Metric> byLabel(String label) {
        String folded = fold(label);
        if (folded.isEmpty()) {
            return Optional.empty();
        }
        for (Metric metric : METRICS) {
            if (metric.aliases().contains(folded)) {
                return Optional.of(metric);
            }
        }
        return Optional.empty();
    }

    public static Optional<Metric> byKey(String key) {
        return METRICS.stream().filter(m -> m.key().equals(key)).findFirst();
    }

    /** A stable key for a label the catalogue does not know. */
    public static String otherKey(String label) {
        String slug = fold(label).replaceAll("[^a-z0-9]+", "_").replaceAll("^_|_$", "");
        String cut = slug.length() > 40 ? slug.substring(0, 40) : slug;
        return "other:" + (cut.isEmpty() ? "value" : cut);
    }

    static String fold(String text) {
        if (text == null) {
            return "";
        }
        String folded = Normalizer.normalize(text, Normalizer.Form.NFD).replaceAll("\\p{M}+", "");
        return folded.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9 ]+", " ").replaceAll("\\s+", " ").strip();
    }
}
