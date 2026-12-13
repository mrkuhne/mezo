package io.mrkuhne.mezo.feature.atlas.dashboard.service;

import java.util.Map;

/** Owner-visible strings of the dashboard decision, in the owner's language ({@code hu} or {@code en}). */
final class DashboardTexts {

    private record Pair(String hu, String en) {
    }

    private static final Map<String, Pair> RATIONALE = Map.ofEntries(
        Map.entry("workout_soon", new Pair("Hamarosan kezdődik egy tervezett edzés.", "A planned workout starts soon.")),
        Map.entry("checkin_due", new Pair("Esedékes a check-in.", "A check-in is due.")),
        Map.entry("data_missing", new Pair("Hiányzik néhány adat a mai naphoz.", "Some data for today is missing.")),
        Map.entry("routine_milestone", new Pair("Mérföldkő a napzárásban.", "A milestone in the day close.")),
        Map.entry("new_discovery", new Pair("Új felfedezés vár rád.", "A new discovery is waiting for you.")),
        Map.entry("experiment_closed", new Pair("Lezárult egy kísérlet.", "An experiment has closed.")),
        Map.entry("review_ready", new Pair("Elkészült egy összefoglaló.", "A review is ready.")),
        Map.entry("rest_day", new Pair("Pihenőnap: a regenerálódás kerül előre.", "Rest day: recovery comes first.")),
        Map.entry("wind_down", new Pair("Esti időszak: a nap lezárása kerül előre.", "Evening: winding down comes first.")),
        Map.entry("recovery_mode", new Pair("Kímélő mód: nyugodt sorrend, teljesítményre buzdítás nélkül.",
            "Recovery mode: a calm order with no performance prompts.")),
        Map.entry("problem", new Pair("Több jel is eltér a szokásostól, ma érdemes kímélőbben venni a napot.",
            "Several signals differ from your usual; it may help to take today easier.")),
        Map.entry("past_day", new Pair("Múltbeli nap: csak az ehhez a naphoz tartozó elemek látszanak.",
            "A past day: only what belongs to that day is shown.")),
        Map.entry("personalisation_off", new Pair("A személyre szabás ki van kapcsolva, az alapsorrend érvényes.",
            "Personalisation is off; the default order applies.")),
        Map.entry("default_order", new Pair("Nincs eltérés az alapsorrendtől.", "Nothing differs from the default order.")));

    private static final Map<String, Pair> CTA = Map.of(
        "start_workout", new Pair("Edzés indítása", "Start the workout"),
        "open_checkin", new Pair("Check-in kitöltése", "Fill in the check-in"),
        "log_missing", new Pair("Hiányzó adatok pótlása", "Log what is missing"),
        "open_discovery", new Pair("Felfedezés megnyitása", "Open the discovery"),
        "open_experiment", new Pair("Kísérlet megnyitása", "Open the experiment"),
        "open_review", new Pair("Összefoglaló megnyitása", "Open the review"),
        "open_recovery", new Pair("Regeneráció megtekintése", "See your recovery"));

    private DashboardTexts() {
    }

    static String rationale(String lang, String code) {
        return pick(lang, RATIONALE.get(code));
    }

    static String milestone(String lang, int streak) {
        return "en".equals(lang) ? "A milestone in the day close: " + streak + " days in a row."
            : "Mérföldkő a napzárásban: " + streak + " nap egymás után.";
    }

    static String cta(String lang, String kind) {
        return pick(lang, CTA.get(kind));
    }

    static String evidenceDayClose(String lang) {
        return "en".equals(lang) ? "Day close" : "Napzárás";
    }

    static String evidenceEvent(String lang, String type) {
        return switch (type) {
            case "discovery_new" -> "en".equals(lang) ? "New discovery" : "Új felfedezés";
            case "experiment_closed" -> "en".equals(lang) ? "Closed experiment" : "Lezárt kísérlet";
            default -> "en".equals(lang) ? "Review" : "Összefoglaló";
        };
    }

    private static String pick(String lang, Pair pair) {
        if (pair == null) {
            return "";
        }
        return "en".equals(lang) ? pair.en() : pair.hu();
    }
}
