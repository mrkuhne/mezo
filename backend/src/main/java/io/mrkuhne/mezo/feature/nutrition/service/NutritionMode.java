package io.mrkuhne.mezo.feature.nutrition.service;

/**
 * How the Rutin spreads the week's food over its days (mezo-r36n9.317, spec §5a step 12). The week's planned total
 * is the same in all three; see {@link DayTargetProjector}.
 */
public enum NutritionMode {
    EVEN("even"),
    BY_DAY("by_day"),
    STRONG_CYCLE("strong_cycle");

    /** Share of a rest day's carb grams that the strong cycle moves to fat (same kcal). Boop's starting rule. */
    public static final double REST_DAY_CARB_SHIFT = 0.25;

    private final String wire;

    NutritionMode(String wire) {
        this.wire = wire;
    }

    public String wire() {
        return wire;
    }

    /** The wire value's mode; {@link #BY_DAY} for null / unknown (every season before the Rutin). */
    public static NutritionMode of(String wire) {
        for (NutritionMode m : values()) {
            if (m.wire.equals(wire)) {
                return m;
            }
        }
        return BY_DAY;
    }
}
