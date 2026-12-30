package io.mrkuhne.mezo.feature.goal.service;

/** What a goal's direction is called wherever a model reads it. */
public final class GoalWords {

    private GoalWords() {
    }

    /** An unknown value is said as it is stored: an untranslated word beats a missing one. */
    public static String trajectory(String trajectory) {
        return switch (trajectory) {
            case "cut" -> "fogyás";
            case "bulk" -> "tömegelés";
            case "maintain" -> "súlytartás (recomp: testsúly tartása mellett erő- és "
                + "izomgyarapodás, hízás nélkül)";
            default -> trajectory;
        };
    }
}
