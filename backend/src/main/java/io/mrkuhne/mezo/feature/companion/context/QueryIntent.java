package io.mrkuhne.mezo.feature.companion.context;

import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * Atlas 4.2 (mezo-r36n9.485.13, switch {@code query-intent}): what a question says about the memories it needs — the
 * period it names, whether it asks about the past, and its topics. Decided in code, no model call; a miss only means
 * the search works as it did before 4.2.
 *
 * @param window     the named period, if any
 * @param historical it asks how things were: a replaced value is what he wants, not an obsolete one
 * @param topics     the closed topic tags ({@code edzes · etkezes · alvas · egeszseg · kapcsolatok · munka ·
 *                   szabadido}) the question touches
 */
public record QueryIntent(Optional<DateWindow> window, boolean historical, Set<String> topics) {

    public static final QueryIntent NONE = new QueryIntent(Optional.empty(), false, Set.of());

    private static final Pattern HISTORICAL = Pattern.compile("\\b(korabban|regen|regebben|regebbi|annak idejen|azelott"
            + "|valaha|used to|previously|formerly|back then|in the past|in those days)\\b"
            + "|\\bmi(lyen|ket|kor)? volt\\b.*\\b(elotte|elott(?= valtoz))|\\b(than|like|it|that) before\\b");

    private static final Map<String, List<String>> TOPIC_STARTS = topicStarts();

    public QueryIntent {
        topics = Set.copyOf(topics);
    }

    public static QueryIntent of(String question, LocalDate today) {
        if (question == null || question.isBlank()) {
            return NONE;
        }
        Optional<DateWindow> window = RelativeDates.find(question, today);
        boolean historical = window.map(DateWindow::explicit).orElse(false)
                || HISTORICAL.matcher(ToolText.fold(question)).find();
        return new QueryIntent(window, historical, topicsOf(question));
    }

    /** The explicit period, a day wider on each side: the only one that may leave a memory out. */
    public Optional<DateWindow> hardWindow() {
        return window.filter(DateWindow::explicit).map(DateWindow::widened);
    }

    static Set<String> topicsOf(String text) {
        Set<String> found = new LinkedHashSet<>();
        for (String word : ToolText.fold(text).split("[^\\p{L}\\p{N}]+")) {
            TOPIC_STARTS.forEach((topic, starts) -> {
                if (starts.stream().anyMatch(start -> start.endsWith("$")
                        ? word.equals(start.substring(0, start.length() - 1)) : word.startsWith(start))) {
                    found.add(topic);
                }
            });
        }
        return found;
    }

    private static Map<String, List<String>> topicStarts() {
        Map<String, List<String>> starts = new LinkedHashMap<>();
        starts.put("edzes", List.of("edz", "eddz", "gyakorlat", "sulyz", "futas", "futok$", "futni$", "futott", "fuss", "guggol",
                "fekvenyom", "izom", "konditer", "sport", "uszas", "uszni", "usztam", "bicikl", "workout", "train",
                "gym$", "running$", "run$", "lift", "exercis", "squat", "muscle", "cardio"));
        starts.put("etkezes", List.of("eszem$", "eszek$", "eszel$", "eszunk$", "egyek$", "egyem$", "egyunk$", "enni$", "ettem$", "etkez", "etel",
                "kaja", "ebed", "vacsor", "reggeliz", "reggelire", "feherj", "kalori", "szenhidr", "diet", "foz",
                "recept", "iszom$", "igyak$", "inni$", "ittam$", "kave", "eat$", "eating$", "ate$", "food", "meal", "protein",
                "calor", "carb", "cook", "drink", "breakfast", "lunch", "dinner", "coffee"));
        starts.put("alvas", List.of("alv", "alsz", "alud", "ebred", "sleep", "slept$", "insomni"));
        starts.put("egeszseg", List.of("faj$", "fajt$", "fajdal", "beteg", "serul", "gyogy", "stressz", "pulzus",
                "farad", "regener", "egeszs", "orvos", "allergi", "pain", "hurt", "sick", "injur", "health", "tired",
                "stress", "recover", "allerg", "doctor", "medic"));
        starts.put("kapcsolatok", List.of("csalad", "barat", "parkapcsol", "kapcsolat", "felesege", "ferje",
                "gyerek", "szulo", "family", "friend", "relationship", "wife", "husband", "partner"));
        starts.put("munka", List.of("munk", "dolgoz", "kolleg", "fonok", "ceg$", "cegnel", "job$", "work$", "working$",
                "worked$", "office", "boss", "colleague", "career"));
        starts.put("szabadido", List.of("hobbi", "szabadido", "utaz", "nyaral", "film", "konyv", "kirand", "hobby",
                "hobbies", "travel", "holiday", "movie", "book$", "books$"));
        return starts;
    }
}
