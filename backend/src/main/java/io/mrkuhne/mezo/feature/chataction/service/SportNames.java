package io.mrkuhne.mezo.feature.chataction.service;

import java.util.Map;

/** The fourteen sport kinds in the words the app uses. */
final class SportNames {

    private static final Map<String, String> NAMES = Map.ofEntries(Map.entry("volleyball", "röplabda"),
        Map.entry("cross", "cross edzés"), Map.entry("trx", "TRX"), Map.entry("bike", "kerékpár"), Map.entry("swim", "úszás"),
        Map.entry("football", "foci"), Map.entry("basketball", "kosárlabda"), Map.entry("tennis", "tenisz"),
        Map.entry("hike", "túra"), Map.entry("running", "futás"), Map.entry("yoga", "jóga"), Map.entry("walking", "séta"),
        Map.entry("skiing", "síelés"),
        Map.entry("other", "sport"));

    private SportNames() {
    }

    static String of(String wire) {
        return NAMES.getOrDefault(wire, "sport");
    }

    /** A kind the model named, checked: a wrong one would be logged with a wrong estimate. */
    static String require(ActionPayload in) {
        String sport = in.requireText("sport").toLowerCase(java.util.Locale.ROOT);
        if (!NAMES.containsKey(sport)) {
            throw ChatActionErrors.field("sport");
        }
        return sport;
    }
}
