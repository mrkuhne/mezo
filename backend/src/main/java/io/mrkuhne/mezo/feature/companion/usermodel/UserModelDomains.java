package io.mrkuhne.mezo.feature.companion.usermodel;

import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Atlas 3.1: which of the four fact domains a question is about — decided in code from word starts (HU + EN), so the
 * same question always gets the same detail. No domain = no detail; a tie names every tied domain.
 */
public final class UserModelDomains {

    private static final Map<String, List<String>> STARTS = new LinkedHashMap<>();

    static {
        STARTS.put("train", List.of("edz", "gyakorlat", "súlyz", "futás", "futok", "futni", "futó", "guggol", "fekvenyom",
                "izom", "konditer", "sportol", "úsz", "bicikl", "workout", "train", "gym", "running", "lift", "exercis",
                "squat", "muscle", "cardio"));
        STARTS.put("fuel", List.of("eszem$", "eszek$", "eszel$", "eszik$", "egyek$", "enni$", "ettem$", "evés", "étkez", "étel", "kaja", "ebéd", "vacsor",
                "reggeli", "fehérj", "kalóri", "szénhidr", "diét", "főz", "recept", "iszom", "inni", "ital", "kávé",
                "eat$", "eating$", "ate$", "food", "meal", "protein", "calor", "carb", "diet", "cook", "drink", "breakfast", "lunch",
                "dinner", "coffee"));
        STARTS.put("health", List.of("alv", "alsz", "alud", "fáj", "beteg", "sérül", "gyógy", "stressz", "pulzus",
                "fárad", "regener", "egészs", "orvos", "allergi", "gyomr", "térd", "sleep", "pain", "hurt", "sick",
                "injur", "health", "tired", "stress", "recover", "allerg", "stomach", "knee"));
        STARTS.put("life", List.of("munk", "dolgoz", "család", "utaz", "hobbi", "szabadidő", "barát", "napirend",
                "reggel", "este", "hétvég", "work$", "working$", "worked$", "job", "family", "travel", "hobby", "friend", "routine", "morning",
                "evening", "weekend"));
    }

    private UserModelDomains() {
    }

    /** A word start, or — ending in {@code $} — a whole word („eszem” must not catch „eszembe”). */
    private static boolean matches(String word, String start) {
        return start.endsWith("$") ? word.equals(start.substring(0, start.length() - 1)) : word.startsWith(start);
    }

    /** The domains whose words occur most often in {@code question}; empty when none occurs. */
    public static Set<String> of(String question) {
        if (question == null || question.isBlank()) {
            return Set.of();
        }
        String[] words = question.toLowerCase(Locale.ROOT).split("[^\\p{L}\\p{N}]+");
        Map<String, Integer> score = new LinkedHashMap<>();
        for (var domain : STARTS.entrySet()) {
            int hits = 0;
            for (String word : words) {
                if (domain.getValue().stream().anyMatch(start -> matches(word, start))) {
                    hits++;
                }
            }
            score.put(domain.getKey(), hits);
        }
        int best = score.values().stream().mapToInt(Integer::intValue).max().orElse(0);
        Set<String> found = new LinkedHashSet<>();
        if (best > 0) {
            score.forEach((domain, hits) -> {
                if (hits == best) {
                    found.add(domain);
                }
            });
        }
        return found;
    }
}
