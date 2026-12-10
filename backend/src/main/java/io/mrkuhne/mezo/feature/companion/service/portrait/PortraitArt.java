package io.mrkuhne.mezo.feature.companion.service.portrait;

import java.util.List;
import java.util.Set;

/** The drawn assets a portrait group may show — mirrors {@code PortraitArt.allowed} in the iOS kit. */
public final class PortraitArt {

    public static final String FALLBACK = "ikon-facts";

    public static final List<String> ALLOWED = List.of(
            "meal-breakfast", "meal-main", "meal-snack", "meal-drink", "edzes-dumbbell", "edzes-run", "ikon-hike",
            "ikon-sleep", "ikon-bed", "ikon-morning", "ikon-evening", "ikon-heart-rate", "ikon-hrv", "ikon-steps",
            "ikon-weight", "ikon-supplements", "ikon-caffeine", "ikon-target", "ikon-trend", "ikon-journal",
            "ikon-chat", "ikon-file", "ikon-yoga", "ikon-swim", "ikon-cycling", "ikon-ball", "ikon-recovery",
            "ikon-memory", "ikon-facts");

    private static final Set<String> ALLOWED_SET = Set.copyOf(ALLOWED);

    private PortraitArt() {}

    /** The art name when it is on the allow-list, otherwise {@value #FALLBACK}. */
    public static String normalize(String art) {
        String trimmed = art == null ? "" : art.trim();
        return ALLOWED_SET.contains(trimmed) ? trimmed : FALLBACK;
    }
}
