package io.mrkuhne.mezo.feature.atlas.twin;

import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/** Which data-use domain (the owner's switches, {@code AtlasDataUseService}) each kind of item was derived from. */
public final class TwinDomains {

    /** What each domain feeds, as the program declares it; every capability enforces it through {@code AtlasDataUseService.allowed}. */
    public static final List<String> DEFAULT_AFFECTS = List.of("twin", "typed_answers", "discoveries", "experiments", "reviews");
    public static final Map<String, List<String>> AFFECTS = Map.of("documents", List.of("twin", "imports"));

    private static final Map<String, String> LABEL_HU = Map.ofEntries(
        Map.entry("sleep", "Alvás"), Map.entry("recovery", "Regeneráció"), Map.entry("training", "Edzés"),
        Map.entry("nutrition", "Étkezés"), Map.entry("body", "Test"), Map.entry("mood", "Hangulat"),
        Map.entry("habits", "Szokások"), Map.entry("journal", "Napló"), Map.entry("memory", "Emlékek"),
        Map.entry("people", "Emberek"), Map.entry("documents", "Dokumentumok"));
    private static final Map<String, String> LABEL_EN = Map.ofEntries(
        Map.entry("sleep", "Sleep"), Map.entry("recovery", "Recovery"), Map.entry("training", "Training"),
        Map.entry("nutrition", "Nutrition"), Map.entry("body", "Body"), Map.entry("mood", "Mood"),
        Map.entry("habits", "Habits"), Map.entry("journal", "Journal"), Map.entry("memory", "Memories"),
        Map.entry("people", "People"), Map.entry("documents", "Documents"));

    private TwinDomains() {
    }

    public static String label(String domain, boolean hu) {
        return (hu ? LABEL_HU : LABEL_EN).getOrDefault(domain, domain);
    }

    public static List<String> affects(String domain) {
        return AFFECTS.getOrDefault(domain, DEFAULT_AFFECTS);
    }

    /** The domain a metric belongs to; empty set for a metric with no domain of its own. */
    public static Set<String> ofMetric(MetricKey key) {
        return switch (key) {
            case HRV_MS, RESTING_HR -> Set.of("recovery");
            case HABITS_DONE, RITUAL_CLOSED, DAILY_XP -> Set.of("habits");
            case TEXT_MOOD, TEXT_ENERGY, TEXT_STRESS, TEXT_SOCIAL_CONTACT -> Set.of("journal");
            case SOCIAL_MENTIONS -> Set.of("people");
            default -> switch (key.domain()) {
                case SLEEP -> Set.of("sleep");
                case TRAIN -> Set.of("training");
                case FUEL -> Set.of("nutrition");
                case BODY -> Set.of("body");
                case MIND -> Set.of("mood");
                case OTHER -> Set.of();
            };
        };
    }

    /** A stored fact's category (train | fuel | health | life) to its domain. */
    public static Set<String> ofFactCategory(String category) {
        return switch (category == null ? "" : category) {
            case "train" -> Set.of("training");
            case "fuel" -> Set.of("nutrition");
            case "health" -> Set.of("body");
            default -> Set.of("memory");
        };
    }

    /**
     * The domains a pattern was derived from: the series of its test plan or the two halves of its pair key
     * ({@code sleep-quality~next-day-training-rpe}). A series that is no metric ({@code people:Anna}) counts as people;
     * a token that names nothing known adds nothing (never guessed).
     */
    public static Set<String> ofSeries(String... tokens) {
        Set<String> out = new LinkedHashSet<>();
        for (String raw : tokens) {
            if (raw == null) {
                continue;
            }
            for (String token : raw.split("[~|]")) {
                String t = token.strip().toLowerCase(Locale.ROOT);
                if (t.startsWith("people:")) {
                    out.add("people");
                    continue;
                }
                t = t.startsWith("next-day-") ? t.substring("next-day-".length()) : t;
                for (MetricKey key : MetricKey.values()) {
                    if (key.wireKey().equals(t)) {
                        out.addAll(ofMetric(key));
                    }
                }
            }
        }
        return out;
    }
}
