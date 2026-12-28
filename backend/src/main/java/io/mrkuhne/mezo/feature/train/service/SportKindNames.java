package io.mrkuhne.mezo.feature.train.service;

import java.util.Locale;
import java.util.Map;

/** The fourteen sport kinds in the words the app uses — the one map every written text takes them from. */
public final class SportKindNames {

    private static final Map<String, String> NAMES = Map.ofEntries(Map.entry("volleyball", "röplabda"),
        Map.entry("cross", "cross edzés"), Map.entry("trx", "TRX"), Map.entry("bike", "kerékpár"), Map.entry("swim", "úszás"),
        Map.entry("football", "foci"), Map.entry("basketball", "kosárlabda"), Map.entry("tennis", "tenisz"),
        Map.entry("hike", "túra"), Map.entry("running", "futás"), Map.entry("yoga", "jóga"), Map.entry("walking", "séta"),
        Map.entry("skiing", "síelés"),
        Map.entry("other", "sport"));

    private SportKindNames() {
    }

    /** The word for a stored kind; an unknown or missing one is just "sport". */
    public static String of(String kind) {
        return kind == null ? "sport" : NAMES.getOrDefault(kind.toLowerCase(Locale.ROOT), "sport");
    }

    public static boolean isKnown(String kind) {
        return NAMES.containsKey(kind);
    }
}
