package io.mrkuhne.mezo.feature.atlas.living.service;

/** The few owner-visible strings of the living state, in the owner's language ({@code hu} or {@code en}). */
public final class LivingTexts {

    private LivingTexts() {
    }

    static boolean hu(String lang) {
        return !"en".equals(lang);
    }

    static String workoutTitle(String lang, String kind, String label) {
        if (label != null && !label.isBlank()) {
            return label.strip();
        }
        return switch (kind == null ? "" : kind) {
            case "sport" -> "Sport";
            case "run" -> hu(lang) ? "Futás" : "Run";
            default -> hu(lang) ? "Edzés" : "Workout";
        };
    }

    static String checkinTitle(String lang) {
        return "Check-in";
    }

    static String sleepLabel(String lang) {
        return hu(lang) ? "Alvás hossza, az elmúlt 7 nap" : "Sleep duration, last 7 days";
    }

    static String restingHrLabel(String lang) {
        return hu(lang) ? "Nyugalmi pulzus, az elmúlt 7 nap" : "Resting heart rate, last 7 days";
    }

    static String checkinEnergyLabel(String lang) {
        return hu(lang) ? "Check-in energia" : "Check-in energy";
    }
}
