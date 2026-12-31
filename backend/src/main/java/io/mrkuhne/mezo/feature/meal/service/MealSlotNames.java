package io.mrkuhne.mezo.feature.meal.service;

import java.util.Map;

/** The Hungarian name of a meal slot, for the texts the AI features read. */
public final class MealSlotNames {

    private static final Map<String, String> NAMES =
        Map.of("breakfast", "Reggeli", "lunch", "Ebéd", "dinner", "Vacsora", "snack", "Snack",
            "drink", "Ital");

    private MealSlotNames() {
    }

    public static String of(String slot) {
        return slot == null ? "Étkezés" : NAMES.getOrDefault(slot, "Étkezés");
    }
}
